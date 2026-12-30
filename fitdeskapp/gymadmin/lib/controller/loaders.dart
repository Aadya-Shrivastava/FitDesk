import 'package:get/get.dart';

import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/widgets/api_client.dart';

/// Loads one thing and keeps its loading and error state for a screen.
/// The last good data stays visible while it reloads.
class Loader<T> {
  Loader(this._fetch);
  final Future<T> Function() _fetch;

  final data = Rxn<T>();
  final loading = false.obs;
  final error = ''.obs;
  int _ticket = 0;

  Future<void> load() async {
    final ticket = ++_ticket;
    loading.value = true;
    error.value = '';
    try {
      final fresh = await _fetch();
      if (ticket == _ticket) data.value = fresh;
    } catch (e) {
      Api.report('Load $T', e);
      if (ticket == _ticket) error.value = Api.message(e);
    } finally {
      if (ticket == _ticket) loading.value = false;
    }
  }

  /// Forgets the data, so the next load shows the loading state.
  void reset() {
    _ticket++;
    data.value = null;
    loading.value = false;
    error.value = '';
  }
}

/// One page of a list, and whether there are more.
class PageOf<T> {
  final List<T> items;
  final int lastPage;
  final int total;
  final Map<String, dynamic> data;
  const PageOf(this.items, this.lastPage, this.total, this.data);

  /// Finds the rows under one of [keys] and the page count next to them, in
  /// `data`, `data.pagination` or a Laravel paginator.
  factory PageOf.parse(dynamic body, List<String> keys, T Function(Map<String, dynamic>) of) {
    final rows = Api.findList(body, keys);
    final data = dataOf(body);
    final places = [
      data,
      asMap(data['pagination']),
      asMap(data['meta']),
      for (final k in keys) asMap(data[k]),
      asMap(body),
      asMap(asMap(body)?['pagination']),
      asMap(asMap(body)?['meta']),
    ].nonNulls;
    int? find(String key) => places.map((p) => asInt(p[key])).nonNulls.firstOrNull;
    return PageOf(rows.map(of).toList(), find('last_page') ?? 1, find('total') ?? rows.length, data);
  }
}

/// A list that loads page by page.
class PagedLoader<T> {
  PagedLoader(this._fetch);
  final Future<PageOf<T>> Function(int page) _fetch;

  final items = <T>[].obs;
  final loading = false.obs;
  final loadingMore = false.obs;
  final error = ''.obs;

  /// Problem with a later page; the rows already loaded stay.
  final moreError = ''.obs;
  final total = 0.obs;

  /// Extra fields next to the rows, such as counts.
  final extra = <String, dynamic>{}.obs;
  bool loaded = false;
  int _page = 0, _lastPage = 1, _ticket = 0;

  bool get hasMore => _page < _lastPage;

  Future<void> reload({bool clear = false}) async {
    final ticket = ++_ticket;
    if (clear) {
      loaded = false;
      items.clear();
    }
    loadingMore.value = false;
    loading.value = true;
    error.value = '';
    moreError.value = '';
    try {
      final p = await _fetch(1);
      if (ticket != _ticket) return; // a newer filter or search is on its way
      _page = 1;
      _lastPage = p.lastPage;
      loaded = true;
      total.value = p.total;
      extra.assignAll(p.data);
      items.assignAll(p.items);
    } catch (e) {
      Api.report('Load list $T', e);
      if (ticket == _ticket) error.value = Api.message(e);
    } finally {
      if (ticket == _ticket) loading.value = false;
    }
  }

  Future<void> loadMore() async {
    if (loading.value || loadingMore.value || !loaded || !hasMore) return;
    final ticket = _ticket;
    loadingMore.value = true;
    moreError.value = '';
    try {
      final p = await _fetch(_page + 1);
      if (ticket != _ticket) return;
      _page++;
      _lastPage = p.lastPage;
      items.addAll(p.items);
    } catch (e) {
      if (ticket == _ticket) moreError.value = Api.message(e);
    } finally {
      if (ticket == _ticket) loadingMore.value = false;
    }
  }
}
