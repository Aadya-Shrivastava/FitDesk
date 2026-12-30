import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// A page whose content comes from one [Loader]: loading, error with retry,
/// pull to refresh, and the old content with a slim error row when a refresh
/// fails.
class LoaderBody<T> extends StatelessWidget {
  final Loader<T> loader;
  final List<Widget> Function(T data) children;
  final Widget Function()? empty;
  final bool Function(T data)? isEmpty;
  const LoaderBody(
      {super.key, required this.loader, required this.children, this.isEmpty, this.empty});

  @override
  Widget build(BuildContext context) => Obx(() {
        final data = loader.data.value;
        final error = loader.error.value;
        if (data == null) {
          return error.isEmpty ? const LoadingView() : ErrorView(message: error, onRetry: loader.load);
        }
        if (error.isEmpty && (isEmpty?.call(data) ?? false)) return empty!();
        return RefreshIndicator(
          color: AppPalette.secondary,
          onRefresh: loader.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              if (error.isNotEmpty) ...[
                InlineError(message: error, onRetry: loader.load),
                const SizedBox(height: 12),
              ],
              ...children(data),
            ],
          ),
        );
      });
}

/// The rows of a [PagedLoader], loading more when scrolled near the end.
class PagedBody<T> extends StatelessWidget {
  final PagedLoader<T> loader;
  final Widget Function(T item) row;
  final IconData emptyIcon;
  final String emptyTitle, emptyText;

  /// Shown above the first row and scrolls with the list.
  final Widget? header;
  const PagedBody(
      {super.key,
      required this.loader,
      required this.row,
      required this.emptyIcon,
      required this.emptyTitle,
      required this.emptyText,
      this.header});

  @override
  Widget build(BuildContext context) => Obx(() {
        final items = loader.items.toList();
        final error = loader.error.value, loading = loader.loading.value;
        if (items.isEmpty && header == null) {
          if (error.isNotEmpty) return ErrorView(message: error, onRetry: loader.reload);
          if (loading || !loader.loaded) return const LoadingView();
          return EmptyView(
              icon: emptyIcon, title: emptyTitle, subtitle: emptyText, onRefresh: loader.reload);
        }
        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.axis == Axis.vertical &&
                n.metrics.extentAfter < 300 &&
                loader.moreError.value.isEmpty) {
              loader.loadMore();
            }
            return false;
          },
          child: RefreshIndicator(
            color: AppPalette.secondary,
            onRefresh: loader.reload,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
              itemCount: items.length + 2,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Column(children: [
                    ?header,
                    if (error.isNotEmpty) InlineError(message: error, onRetry: loader.reload),
                    if (error.isNotEmpty) const SizedBox(height: 12),
                  ]);
                }
                if (i <= items.length) {
                  return Padding(
                      padding: const EdgeInsets.only(bottom: 10), child: row(items[i - 1]));
                }
                if (items.isEmpty && error.isEmpty) {
                  return loading || !loader.loaded
                      ? const Padding(padding: EdgeInsets.all(24), child: LoadingView())
                      : NoteCard(icon: emptyIcon, title: emptyTitle, text: emptyText);
                }
                if (loader.moreError.value.isNotEmpty) {
                  return InlineError(message: loader.moreError.value, onRetry: loader.loadMore);
                }
                return loader.loadingMore.value
                    ? const Padding(padding: EdgeInsets.all(16), child: LoadingView())
                    : const SizedBox.shrink();
              },
            ),
          ),
        );
      });
}

/// Centered icon, title and text inside a card, for an empty part of a page.
class NoteCard extends StatelessWidget {
  final IconData icon;
  final String title, text;
  const NoteCard({super.key, required this.icon, required this.title, required this.text});

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              Icon(icon, color: AppPalette.secondary, size: 36),
              const SizedBox(height: 10),
              Text(title,
                  textAlign: TextAlign.center, style: appText(15, weight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(text,
                  textAlign: TextAlign.center,
                  style: appText(12.5, color: AppPalette.textSecondary)),
            ],
          ),
        ),
      );
}

/// Search box that waits until typing pauses.
class SearchField extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onSearch;
  const SearchField({super.key, required this.hint, required this.onSearch});

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final _text = TextEditingController();
  Timer? _timer;
  String _last = '';

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _changed(String _) {
    setState(() {});
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 450), _go);
  }

  void _go() {
    _timer?.cancel();
    final q = _text.text.trim();
    if (q == _last) return;
    _last = q;
    widget.onSearch(q);
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _text,
        onChanged: _changed,
        onSubmitted: (_) => _go(),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: widget.hint,
          isDense: true,
          prefixIcon: Icon(Icons.search_rounded, color: AppPalette.textSecondary),
          suffixIcon: _text.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () {
                    setState(_text.clear);
                    _go();
                  },
                ),
        ),
      );
}

/// One row of filter chips that scrolls sideways.
class FilterChips<K> extends StatelessWidget {
  final Map<K, String> options;
  final K selected;
  final ValueChanged<K> onPick;
  const FilterChips(
      {super.key, required this.options, required this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final e in options.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: PickChip(
                    label: e.value, selected: e.key == selected, onTap: () => onPick(e.key)),
              ),
          ],
        ),
      );
}

class PickChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const PickChip({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: Text(label, style: chipText(selected)),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppPalette.primary,
        backgroundColor: AppPalette.surface,
        side: BorderSide(color: AppPalette.border),
        onSelected: (_) => onTap(),
      );
}

/// Label on the left, value on the right.
class InfoLine extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final IconData? icon;
  const InfoLine(this.label, this.value, {super.key, this.color, this.icon});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: AppPalette.secondary),
              SizedBox(width: 10),
            ],
            Text(label, style: appText(13, color: AppPalette.textSecondary)),
            SizedBox(width: 14),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: appText(13.5, weight: FontWeight.w600, color: color)),
            ),
          ],
        ),
      );
}

/// A number with a label that opens something.
class CountTile extends StatelessWidget {
  final String value, label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const CountTile(
      {super.key,
      required this.value,
      required this.label,
      required this.icon,
      required this.color,
      this.onTap});

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            IconBadge(icon, color: color, size: 38),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(value, style: appText(20, weight: FontWeight.w700))),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appText(12, color: AppPalette.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      );
}

/// Lays tiles out in two columns that keep the same height per row.
class TwoColumns extends StatelessWidget {
  final List<Widget> children;
  const TwoColumns(this.children, {super.key});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var i = 0; i < children.length; i += 2)
            Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: children[i]),
                    SizedBox(width: 10),
                    Expanded(
                        child: i + 1 < children.length ? children[i + 1] : SizedBox.shrink()),
                  ],
                ),
              ),
            ),
        ],
      );
}

/// Icon, title and arrow: a link to another screen.
class LinkTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? color;
  final Widget? trailing;
  final VoidCallback onTap;
  const LinkTile(
      {super.key,
      required this.icon,
      required this.title,
      required this.onTap,
      this.subtitle,
      this.trailing,
      this.color});

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            IconBadge(icon, color: color ?? AppPalette.secondary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: appText(14.5, weight: FontWeight.w600)),
                  if (subtitle != null)
                    Text(subtitle!, style: appText(12, color: AppPalette.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ?? Icon(Icons.chevron_right_rounded, color: AppPalette.textSecondary),
          ],
        ),
      );
}

// ---------------------------------------------------------------- forms

Future<T?> showAppSheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPalette.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(child: child),
      ),
    );

/// True when the user agreed.
Future<bool> askConfirm(BuildContext context,
    {required String title, required Widget content, required String yes, bool danger = false}) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppPalette.surface,
      title: Text(title),
      content: SingleChildScrollView(child: content),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: TextStyle(color: AppPalette.secondary))),
        ElevatedButton(
          style: danger ? ElevatedButton.styleFrom(backgroundColor: AppPalette.error) : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return sure == true;
}

/// Text field with its label, used in every new form.
class FormBox extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint, helper, suffix;
  final TextInputType? keyboard;
  final List<TextInputFormatter>? formatters;
  final String? Function(String text)? check;
  final int lines;
  final int? maxLength;
  final bool obscure;
  const FormBox(this.label, this.controller,
      {super.key,
      this.hint,
      this.helper,
      this.suffix,
      this.keyboard,
      this.formatters,
      this.check,
      this.lines = 1,
      this.maxLength,
      this.obscure = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: controller,
          keyboardType: keyboard ?? (lines > 1 ? TextInputType.multiline : null),
          inputFormatters: formatters,
          minLines: lines,
          maxLines: obscure ? 1 : (lines > 1 ? lines + 4 : 1),
          maxLength: maxLength,
          obscureText: obscure,
          enableSuggestions: !obscure,
          autocorrect: !obscure,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: check == null ? null : (v) => check!((v ?? '').trim()),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            helperText: helper,
            helperMaxLines: 3,
            errorMaxLines: 3,
            suffixText: suffix,
            fillColor: AppPalette.background,
          ),
        ),
      );
}

String? mustFill(String text) => text.isEmpty ? 'Fill this in' : null;

class ChoiceBox<K> extends StatelessWidget {
  final String label;
  final Map<K, String> options;
  final K? value;
  final ValueChanged<K?> onChanged;
  final bool must;
  const ChoiceBox(
      {super.key,
      required this.label,
      required this.options,
      required this.value,
      required this.onChanged,
      this.must = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<K>(
          key: ValueKey((label, value, options.length)),
          initialValue: options.containsKey(value) ? value : null,
          isExpanded: true,
          dropdownColor: AppPalette.surface,
          decoration: InputDecoration(labelText: label, fillColor: AppPalette.background),
          validator: must ? (v) => v == null ? 'Choose one' : null : null,
          items: [
            for (final e in options.entries)
              DropdownMenuItem(
                  value: e.key,
                  child: Text(e.value, overflow: TextOverflow.ellipsis, style: appText(14))),
          ],
          onChanged: onChanged,
        ),
      );
}

/// Date row that opens the calendar; can be cleared when [onClear] is given.
class DateBox extends StatelessWidget {
  final String label;
  final DateTime? date;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onClear;
  final DateTime? first, last;
  const DateBox(
      {super.key,
      required this.label,
      required this.date,
      required this.onChanged,
      this.onClear,
      this.first,
      this.last});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final now = DateTime.now();
            final from = first ?? DateTime(now.year - 10);
            final to = last ?? DateTime(now.year + 5);
            var start = date ?? now;
            if (start.isBefore(from)) start = from;
            if (start.isAfter(to)) start = to;
            final d = await showDatePicker(
                context: context, initialDate: start, firstDate: from, lastDate: to);
            if (d != null) onChanged(d);
          },
          child: InputDecorator(
            isEmpty: date == null,
            decoration: InputDecoration(
              labelText: label,
              fillColor: AppPalette.background,
              suffixIcon: date != null && onClear != null
                  ? IconButton(
                      tooltip: 'Clear date',
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: onClear)
                  : Icon(Icons.event_rounded, color: AppPalette.secondary),
            ),
            child: date == null
                ? null
                : Text(DateFormat('dd MMM yyyy').format(date!), style: appText(14)),
          ),
        ),
      );
}

class ErrorLine extends StatelessWidget {
  final String? text;
  const ErrorLine(this.text, {super.key});

  @override
  Widget build(BuildContext context) => (text ?? '').isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(text!, style: appText(12.5, color: AppPalette.error)),
        );
}

void say(String title, String message) => Get.snackbar(title, message,
    snackPosition: SnackPosition.BOTTOM,
    duration: const Duration(seconds: 5),
    backgroundColor: AppPalette.accent,
    colorText: AppPalette.onPrimary,
    margin: const EdgeInsets.all(12));

/// yyyy-MM-dd, the way the API wants dates.
String apiDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

String monthName(DateTime m) => DateFormat('MMMM yyyy').format(m);

/// "break_fast" -> "Break fast"
String words(String? raw) {
  final t = (raw ?? '').replaceAll('_', ' ').trim();
  return t.isEmpty ? '-' : t[0].toUpperCase() + t.substring(1);
}

/// Previous / next month, never past the current one.
class MonthBar extends StatelessWidget {
  final DateTime month;
  final ValueChanged<DateTime> onChanged;
  const MonthBar({super.key, required this.month, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isNow = month.year == now.year && month.month == now.month;
    return Row(
      children: [
        IconButton(
            tooltip: 'Previous month',
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: () => onChanged(DateTime(month.year, month.month - 1))),
        Expanded(
            child: Text(monthName(month),
                textAlign: TextAlign.center, style: appText(16, weight: FontWeight.w600))),
        IconButton(
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed:
                isNow ? null : () => onChanged(DateTime(month.year, month.month + 1))),
      ],
    );
  }
}

// ---------------------------------------------------------------- contact

/// The last ten digits of an Indian number; null when there are fewer.
String? tenDigits(String? phone) {
  final digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  return digits.length < 10 ? null : digits.substring(digits.length - 10);
}

Uri? callUri(String? phone) {
  final clean = (phone ?? '').replaceAll(RegExp(r'[^\d+]'), '');
  return clean.isEmpty ? null : Uri(scheme: 'tel', path: clean);
}

Uri? whatsappUri(String? phone) {
  final ten = tenDigits(phone);
  return ten == null ? null : Uri.parse('https://wa.me/91$ten');
}

Future<bool> openOutside(Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return true;
  } catch (_) {}
  say('Could not open', 'No app on this phone can open this.');
  return false;
}

/// Call and WhatsApp. [small] shows icons only, for rows in a list.
class ContactButtons extends StatelessWidget {
  final String? phone;
  final bool small;
  final VoidCallback? onCalled;
  const ContactButtons(this.phone, {super.key, this.small = false, this.onCalled});

  @override
  Widget build(BuildContext context) {
    final call = callUri(phone), chat = whatsappUri(phone);
    Future<void> doCall() async {
      if (await openOutside(call!)) onCalled?.call();
    }

    void doChat() => openOutside(chat!);
    if (small) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            tooltip: 'Call',
            color: AppPalette.secondary,
            onPressed: call == null ? null : doCall,
            icon: const Icon(Icons.call_rounded)),
        IconButton(
            tooltip: 'WhatsApp',
            color: AppPalette.success,
            onPressed: chat == null ? null : doChat,
            icon: const Icon(Icons.chat_rounded)),
      ]);
    }
    Widget big(String label, IconData icon, Color color, VoidCallback? onTap) => Expanded(
          child: SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: onTap,
              icon: Icon(icon, size: 20),
              label: Text(label, style: appText(14.5, weight: FontWeight.w600, color: AppPalette.onPrimary)),
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: color,
                foregroundColor: AppPalette.onPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        );
    return Row(children: [
      big('Call', Icons.call_rounded, AppPalette.primary, call == null ? null : doCall),
      const SizedBox(width: 10),
      big('WhatsApp', Icons.chat_rounded, const Color(0xFF15803D), chat == null ? null : doChat),
    ]);
  }
}

/// "Khyati Sharma" -> "KS"
String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return (parts.length == 1 ? parts.first[0] : parts.first[0] + parts.last[0]).toUpperCase();
}
