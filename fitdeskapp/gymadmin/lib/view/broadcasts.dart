import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/broadcastmodel.dart';
import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/controller/broadcastcontroller.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// Sent notifications, for the gym owner and the super admin.
class BroadcastsView extends StatefulWidget {
  const BroadcastsView({super.key});

  @override
  State<BroadcastsView> createState() => _BroadcastsViewState();
}

class _BroadcastsViewState extends State<BroadcastsView> {
  final c = BroadcastsController()..list.reload();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('Send notifications'),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            if (await Get.toNamed(RouteName.broadcastForm) == true) c.list.reload();
          },
          icon: const Icon(Icons.edit_notifications_outlined),
          label: const Text('New notification'),
        ),
        body: PagedBody<Broadcast>(
          loader: c.list,
          emptyIcon: Icons.campaign_outlined,
          emptyTitle: 'Nothing sent yet',
          emptyText: 'Tell your members about offers, holidays or fees.',
          row: (b) => AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(b.title, style: appText(14.5, weight: FontWeight.w600))),
                const SizedBox(width: 8),
                StatusChip(
                    label: words(b.status),
                    color: switch (b.status) {
                      'sent' => AppPalette.success,
                      'failed' => AppPalette.error,
                      _ => AppPalette.warning,
                    }),
              ]),
              const SizedBox(height: 4),
              Text(b.message, style: appText(13, color: AppPalette.textSecondary)),
              const SizedBox(height: 8),
              Text(
                  [
                    if (b.audience != null) words(b.audience),
                    if (b.recipients != null) '${b.recipients} people',
                    if (b.createdAt != null) timeAgo(b.createdAt),
                  ].join('  •  '),
                  style: appText(11.5, color: AppPalette.textFaint)),
            ]),
          ),
        ),
      );
}

class BroadcastFormView extends StatefulWidget {
  const BroadcastFormView({super.key});

  @override
  State<BroadcastFormView> createState() => _BroadcastFormViewState();
}

class _BroadcastFormViewState extends State<BroadcastFormView> {
  final c = BroadcastFormController()..options.load();
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController(), _message = TextEditingController();
  final _days = TextEditingController(text: '7');
  String? _error;

  @override
  void dispose() {
    for (final t in [_title, _message, _days]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _next() async {
    setState(() => _error = c.missing);
    if (!_form.currentState!.validate() || _error != null) return;
    BroadcastPreview? seen;
    final problem = await Api.attempt('Broadcast.preview', () async => seen = await c.preview());
    if (!mounted) return;
    if (problem != null) return setState(() => _error = problem);
    if (seen!.recipients == 0) {
      return setState(() => _error = 'Nobody matches this choice, so there is nobody to send to.');
    }
    final sure = await askConfirm(context,
        title: 'Send to ${seen!.recipients} ${seen!.recipients == 1 ? 'person' : 'people'}?',
        content: BroadcastSummary(preview: seen!, audience: c.audience.value!.label),
        yes: 'Send to ${seen!.recipients}');
    if (!sure || !mounted) return;
    final failed = await c.send(_title.text.trim(), _message.text.trim());
    if (!mounted) return;
    if (failed != null) {
      return setState(() => _error = '$failed You can send it again; nobody gets it twice.');
    }
    Get.back(result: true);
    say('On its way', 'Your notification is being sent.');
  }

  Future<void> _addPeople() async {
    final picked = await Get.to<List<Person>>(() => PeoplePicker(start: c.people.toList()));
    if (picked != null) c.people.assignAll(picked);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('New notification'),
        body: Form(
          key: _form,
          child: LoaderBody<BroadcastOptions>(
            loader: c.options,
            children: (o) => [
              Obx(() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ChoiceBox<String>(
                        label: 'Who gets it',
                        options: {for (final a in o.audiences) a.key: a.label},
                        value: c.audience.value?.key,
                        must: true,
                        onChanged: (k) =>
                            c.choose(o.audiences.firstWhereOrNull((a) => a.key == k))),
                    ..._need(o, c.audience.value?.needs),
                  ])),
              FormBox('Title', _title, maxLength: 80, check: mustFill),
              FormBox('Message', _message, lines: 4, maxLength: 500, check: mustFill),
              ErrorLine(_error),
              BusyButton(label: 'Check and send', icon: Icons.send_rounded, onPressed: _next),
            ],
          ),
        ),
      );

  List<Widget> _need(BroadcastOptions o, String? needs) => switch (needs) {
        null => const [],
        'days' => [
            FormBox('Number of days', _days,
                keyboard: TextInputType.number,
                formatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3)
                ],
                check: (t) {
                  c.days.value = int.tryParse(t) ?? 0;
                  return c.days.value < 1 ? 'Enter the number of days' : null;
                }),
          ],
        'user_ids' => [
            Wrap(spacing: 8, children: [
              for (final p in c.people)
                InputChip(
                    label: Text(p.name, style: appText(12.5)),
                    backgroundColor: AppPalette.surface,
                    side: BorderSide(color: AppPalette.border),
                    onDeleted: () => c.people.remove(p)),
            ]),
            TextButton.icon(
                onPressed: _addPeople,
                style: TextButton.styleFrom(foregroundColor: AppPalette.secondary),
                icon: const Icon(Icons.person_add_alt_rounded),
                label: const Text('Choose people')),
            const SizedBox(height: 10),
          ],
        _ => [
            ChoiceBox<int>(
                label: switch (needs) {
                  'plan_id' => 'Plan',
                  'branch_id' => 'Branch',
                  'trainer_id' => 'Trainer',
                  'gym_id' => 'Gym',
                  _ => 'Choose one',
                },
                options: o.choices[needs] ?? const {},
                value: c.picked.value,
                must: true,
                onChanged: (v) => c.picked.value = v),
          ],
      };
}

/// The number of people, large, before anything is sent.
class BroadcastSummary extends StatelessWidget {
  final BroadcastPreview preview;
  final String audience;
  const BroadcastSummary({super.key, required this.preview, required this.audience});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${preview.recipients}',
              style: appText(40, weight: FontWeight.w700, color: AppPalette.warning)),
          Text('$audience will get this notification.', style: appText(13.5)),
          if (preview.withPush != null) ...[
            const SizedBox(height: 8),
            Text('${preview.withPush} of them get it on their phone at once. '
                'The others see it in the app.',
                style: appText(12.5, color: AppPalette.textSecondary)),
          ],
          if (preview.names.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
                preview.names.take(8).join(', ') +
                    (preview.recipients > preview.names.take(8).length
                        ? ' and ${preview.recipients - preview.names.take(8).length} more'
                        : ''),
                style: appText(12.5, color: AppPalette.textSecondary)),
          ],
        ],
      );
}

/// Search for people and tick them. With [single] the first tap is the answer.
class PeoplePicker extends StatefulWidget {
  final List<Person> start;
  final bool single;
  final String title;
  final bool Function(Person)? only;
  const PeoplePicker(
      {super.key, this.start = const [], this.single = false, this.title = 'Choose people', this.only});

  @override
  State<PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<PeoplePicker> {
  String _search = '';
  late final found = Loader(() => searchPeople(_search))..load();
  late final _picked = {for (final p in widget.start) p.id!: p};

  void _tap(Person p) {
    if (widget.single) return Get.back(result: [p]);
    setState(() => _picked.containsKey(p.id) ? _picked.remove(p.id) : _picked[p.id!] = p);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar(widget.title),
        bottomNavigationBar: widget.single
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: BusyButton(
                      label: 'Done (${_picked.length})',
                      onPressed: () => Get.back(result: _picked.values.toList())),
                ),
              ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: SearchField(
                hint: 'Search by name',
                onSearch: (q) {
                  _search = q;
                  found.load();
                }),
          ),
          Expanded(
            child: LoaderBody<List<Person>>(
              loader: found,
              isEmpty: (list) => list.where(widget.only ?? (_) => true).isEmpty,
              empty: () => EmptyView(
                  icon: Icons.person_search_outlined,
                  title: 'Nobody found',
                  subtitle: 'Type part of the name.',
                  onRefresh: found.load),
              children: (list) => [
                for (final p in list.where(widget.only ?? (_) => true))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      onTap: () => _tap(p),
                      child: Row(children: [
                        UserAvatar(url: '', initials: initialsOf(p.name), size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.name, style: appText(14, weight: FontWeight.w600)),
                            if (p.phone != null || p.type != null)
                              Text([?p.phone, if (p.type != null) words(p.type)].join('  •  '),
                                  style: appText(12, color: AppPalette.textSecondary)),
                          ]),
                        ),
                        if (!widget.single)
                          Icon(
                              _picked.containsKey(p.id)
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              color: _picked.containsKey(p.id)
                                  ? AppPalette.success
                                  : AppPalette.textSecondary),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      );
}
