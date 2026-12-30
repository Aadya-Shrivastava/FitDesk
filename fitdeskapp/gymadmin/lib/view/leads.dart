import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/leadmodel.dart';
import 'package:gymadmin/controller/leadscontroller.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/controller/ownercontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/date_calc.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

Color leadColor(String status) => switch (status) {
      'converted' => AppPalette.success,
      'lost' => AppPalette.error,
      'trial' || 'contacted' => AppPalette.warning,
      _ => AppPalette.secondary,
    };

class LeadsView extends StatefulWidget {
  final String filter;
  const LeadsView({super.key, this.filter = ''});

  @override
  State<LeadsView> createState() => _LeadsViewState();
}

class _LeadsViewState extends State<LeadsView> {
  late final c = LeadsController(widget.filter)..list.reload();

  Future<void> _open(String route, [Object? argument]) async {
    await Get.toNamed(route, arguments: argument);
    if (mounted) c.list.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('Leads', actions: [
          IconButton(
              tooltip: 'Enquiry QR',
              icon: const Icon(Icons.qr_code_2_rounded),
              onPressed: () => Get.toNamed(RouteName.enquiryQr)),
        ]),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _open(RouteName.leadForm),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Add lead')),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: SearchField(hint: 'Search by name or phone', onSearch: c.search),
          ),
          Obx(() =>
              FilterChips(options: c.filters, selected: c.filter.value, onPick: c.setFilter)),
          Expanded(
            child: PagedBody<Lead>(
              loader: c.list,
              emptyIcon: Icons.person_search_outlined,
              emptyTitle: 'No leads here',
              emptyText: 'Show visitors your enquiry QR, or add a lead yourself.',
              row: (l) => LeadCard(l, onTap: () => _open(RouteName.lead, l.id)),
            ),
          ),
        ]),
      );
}

class LeadCard extends StatelessWidget {
  final Lead l;
  final VoidCallback onTap;
  const LeadCard(this.l, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.name, style: appText(15, weight: FontWeight.w600)),
                Text(
                    [
                      ?l.phone,
                      if (l.source != null) leadSources[l.source] ?? words(l.source),
                    ].join('  •  '),
                    style: appText(12.5, color: AppPalette.textSecondary)),
                if (l.interest != null)
                  Text(l.interest!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appText(12.5, color: AppPalette.textSecondary)),
              ]),
            ),
            StatusChip(label: leadStatuses[l.status] ?? words(l.status), color: leadColor(l.status)),
          ]),
          if (l.isOpen && l.followUpDate != null) ...[
            const SizedBox(height: 6),
            Text('Follow up: ${fmtDate(l.followUpDate)}',
                style: appText(12.5,
                    weight: FontWeight.w600,
                    color: l.isDue ? AppPalette.error : AppPalette.textSecondary)),
          ],
          const SizedBox(height: 12),
          ContactButtons(l.phone),
        ]),
      );
}

class LeadView extends StatefulWidget {
  final int id;
  const LeadView({super.key, required this.id});

  @override
  State<LeadView> createState() => _LeadViewState();
}

class _LeadViewState extends State<LeadView> with WidgetsBindingObserver {
  late final c = LeadController(widget.id)..lead.load();
  bool _called = false, _away = false, _deleting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _away = true;
    if (state != AppLifecycleState.resumed || !_called || !_away) return;
    _called = _away = false;
    if (ModalRoute.of(context)?.isCurrent ?? false) _note(afterCall: true);
  }

  void _note({bool afterCall = false}) =>
      showAppSheet<void>(context, _NoteSheet(c: c, afterCall: afterCall));

  Future<void> _status(Lead l, String status) async {
    if (status == l.status) return;
    if (status == 'converted') return _convert(l);
    DateTime? trial;
    if (status == 'trial') {
      trial = await showDatePicker(
          context: context,
          helpText: 'Day of the trial',
          initialDate: DateTime.now(),
          firstDate: DateTime.now().subtract(const Duration(days: 30)),
          lastDate: DateTime.now().add(const Duration(days: 365)));
      if (trial == null) return;
    }
    final problem = await c.change(
        {'status': status, if (trial != null) 'trial_date': apiDate(trial)});
    if (problem != null) say('Could not save', problem);
  }

  Future<void> _convert(Lead l) async {
    if (await Get.toNamed(RouteName.leadConvert, arguments: l) == true) c.lead.load();
  }

  Future<void> _delete(Lead l) async {
    final sure = await askConfirm(context,
        title: 'Delete this lead?',
        content: Text('${l.name} and all notes will be removed for good.'),
        yes: 'Delete',
        danger: true);
    if (!sure || !mounted) return;
    setState(() => _deleting = true);
    final problem = await c.delete();
    if (!mounted) return;
    setState(() => _deleting = false);
    if (problem != null) return say('Could not delete', problem);
    Get.back();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('Lead', actions: [
          Obx(() {
            final l = c.lead.data.value;
            if (l == null) return const SizedBox.shrink();
            return Row(children: [
              IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () async {
                    if (await Get.toNamed(RouteName.leadForm, arguments: l) == true) c.lead.load();
                  }),
              IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: _deleting ? null : () => _delete(l)),
            ]);
          }),
        ]),
        body: LoaderBody<Lead>(
          loader: c.lead,
          children: (l) => [
            Row(children: [
              UserAvatar(url: '', initials: initialsOf(l.name), size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.name, style: appText(20, weight: FontWeight.w700)),
                  Text(l.phone ?? 'No phone number',
                      style: appText(13.5, color: AppPalette.textSecondary)),
                ]),
              ),
              StatusChip(
                  label: leadStatuses[l.status] ?? words(l.status), color: leadColor(l.status)),
            ]),
            const SizedBox(height: 16),
            ContactButtons(l.phone, onCalled: () => _called = true),
            const SizedBox(height: 16),
            AppCard(
              child: Column(children: [
                InfoLine('Interested in', l.interest ?? '-'),
                InfoLine('Came from',
                    l.source == null ? '-' : leadSources[l.source] ?? words(l.source)),
                InfoLine('Follow up', fmtDate(l.followUpDate), color: l.isDue ? AppPalette.error : null),
                if (l.trialDate != null) InfoLine('Trial', fmtDate(l.trialDate)),
                if (l.email != null) InfoLine('Email', l.email!),
                InfoLine('Added', fmtDate(l.createdAt)),
              ]),
            ),
            if (l.status != 'converted') ...[
              const SizedBox(height: 20),
              const SectionHeader('Status'),
              Wrap(spacing: 8, runSpacing: 2, children: [
                for (final e in leadStatuses.entries)
                  if (e.key != 'converted')
                    PickChip(
                        label: e.value,
                        selected: e.key == l.status,
                        onTap: () => _status(l, e.key)),
              ]),
              const SizedBox(height: 12),
              BusyButton(
                  label: 'Make member',
                  icon: Icons.how_to_reg_rounded,
                  onPressed: () { _convert(l); }),
            ],
            const SizedBox(height: 24),
            SectionHeader('Follow-up notes', action: 'Add note', onAction: _note),
            if (l.notes.isEmpty)
              const NoteCard(
                  icon: Icons.sticky_note_2_outlined,
                  title: 'No notes yet',
                  text: 'Write down what you talked about and when to call again.')
            else
              for (final n in l.notes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.all(14),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n.text, style: appText(13.5)),
                        const SizedBox(height: 4),
                        Text(
                            [fmtDate(n.createdAt, pattern: 'dd MMM yyyy, hh:mm a'), ?n.by]
                                .join('  •  '),
                            style: appText(11.5, color: AppPalette.textFaint)),
                      ]),
                    ),
                  ),
                ),
          ],
        ),
      );
}

class _NoteSheet extends StatefulWidget {
  final LeadController c;
  final bool afterCall;
  const _NoteSheet({required this.c, required this.afterCall});

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _form = GlobalKey<FormState>();
  final _note = TextEditingController();
  DateTime? _next;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    final problem = await widget.c.addNote(_note.text.trim(), _next);
    if (!mounted) return;
    if (problem == null) {
      Navigator.pop(context);
    } else {
      setState(() => _error = problem);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.afterCall ? 'How did the call go?' : 'Follow-up note',
              style: appText(18, weight: FontWeight.w700)),
          const SizedBox(height: 14),
          FormBox('Note', _note, lines: 3, maxLength: 1000, check: mustFill),
          DateBox(
              label: 'Follow up again on',
              date: _next,
              first: DateUtils.dateOnly(DateTime.now()),
              onChanged: (d) => setState(() => _next = d),
              onClear: () => setState(() => _next = null)),
          ErrorLine(_error),
          BusyButton(label: 'Save', onPressed: _save),
        ]),
      );
}

final _phoneOnly = [
  FilteringTextInputFormatter.allow(RegExp(r'[\d+\s-]')),
  LengthLimitingTextInputFormatter(16),
];
String? _phone(String t) => tenDigits(t) == null ? 'Enter a 10-digit phone number' : null;
String? _email(String t) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t) ? null : 'Enter an email address';

/// Adds a lead, or edits [lead].
class LeadFormView extends StatefulWidget {
  final Lead? lead;
  const LeadFormView({super.key, this.lead});

  @override
  State<LeadFormView> createState() => _LeadFormViewState();
}

class _LeadFormViewState extends State<LeadFormView> {
  final _form = GlobalKey<FormState>();
  late final l = widget.lead;
  late final _name = TextEditingController(text: l?.name),
      _tel = TextEditingController(text: l?.phone),
      _mail = TextEditingController(text: l?.email),
      _interest = TextEditingController(text: l?.interest);
  late String? _source = l == null ? 'walk_in' : l!.source;
  late DateTime? _follow = DateCalc.parse(l?.followUpDate);
  String? _error;

  @override
  void dispose() {
    for (final t in [_name, _tel, _mail, _interest]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    String? text(TextEditingController t) => t.text.trim().isEmpty ? null : t.text.trim();
    final fields = {
      'name': _name.text.trim(),
      'phone': _tel.text.trim(),
      'source': _source,
      'interest': text(_interest),
      'follow_up_date': _follow == null ? null : apiDate(_follow!),
    };
    final problem = l == null
        ? await LeadController.add({...fields}..removeWhere((_, v) => v == null))
        : await LeadController.save(l!, {...fields, 'email': text(_mail)});
    if (!mounted) return;
    if (problem == null) {
      Get.back(result: true);
    } else {
      setState(() => _error = problem);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar(l == null ? 'Add lead' : 'Edit lead'),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            FormBox('Name', _name, check: mustFill, maxLength: 100),
            FormBox('Phone', _tel,
                keyboard: TextInputType.phone, formatters: _phoneOnly, check: _phone),
            if (l != null)
              FormBox('Email', _mail,
                  keyboard: TextInputType.emailAddress,
                  check: (t) => t.isEmpty ? null : _email(t)),
            ChoiceBox<String>(
                label: 'Came from',
                options: {
                  ...leadSources,
                  if (_source != null && !leadSources.containsKey(_source)) _source!: words(_source),
                },
                value: _source,
                must: true,
                onChanged: (v) => setState(() => _source = v)),
            FormBox('Interested in', _interest,
                hint: 'Weight loss, yoga, personal training', maxLength: 190),
            DateBox(
                label: 'Follow up on',
                date: _follow,
                onChanged: (d) => setState(() => _follow = d),
                onClear: () => setState(() => _follow = null)),
            ErrorLine(_error),
            BusyButton(label: 'Save', onPressed: _save),
          ]),
        ),
      );
}

/// Turns a lead into a member.
class LeadConvertView extends StatefulWidget {
  final Lead lead;
  const LeadConvertView({super.key, required this.lead});

  @override
  State<LeadConvertView> createState() => _LeadConvertViewState();
}

class _LeadConvertViewState extends State<LeadConvertView> {
  final _form = GlobalKey<FormState>();
  final choices = Loader(() async {
    final r = await Future.wait([ownerChoices('memberships'), ownerChoices('categories')]);
    return (plans: r[0], categories: r[1]);
  })
    ..load();

  late final _mail = TextEditingController(text: widget.lead.email),
      _goal = TextEditingController(text: widget.lead.interest);
  final _password = TextEditingController();
  DateTime? _dob;
  DateTime _start = DateUtils.dateOnly(DateTime.now());
  String? _gender;
  int? _plan, _category;
  String? _error;

  @override
  void dispose() {
    for (final t in [_mail, _goal, _password]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    if (_dob == null) return setState(() => _error = 'Choose the date of birth.');
    final problem = await LeadController.convert(widget.lead.id, {
      'email': _mail.text.trim(),
      'password': _password.text,
      'dob': apiDate(_dob!),
      'age': DateCalc.ageFrom(_dob),
      'gender': _gender,
      'category': _category,
      'fitness_goal': _goal.text.trim(),
      'membership_plan': _plan,
      'membership_start_date': apiDate(_start),
    });
    if (!mounted) return;
    if (problem != null) return setState(() => _error = problem);
    Get.back(result: true);
    say('New member', '${widget.lead.name} is a member now.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('Make member'),
        body: Form(
          key: _form,
          child: LoaderBody(
            loader: choices,
            children: (data) => [
              Text(widget.lead.name, style: appText(20, weight: FontWeight.w700)),
              Text(widget.lead.phone ?? '', style: appText(13, color: AppPalette.textSecondary)),
              const SizedBox(height: 18),
              FormBox('Email', _mail,
                  helper: 'The member logs in with this',
                  keyboard: TextInputType.emailAddress,
                  check: _email),
              FormBox('Password', _password,
                  helper: 'For the first login; tell it to the member',
                  obscure: true,
                  check: (t) => t.length < 6 ? 'At least 6 characters' : null),
              DateBox(
                  label: 'Date of birth',
                  date: _dob,
                  first: DateTime(1930),
                  last: DateTime.now(),
                  onChanged: (d) => setState(() => _dob = d)),
              ChoiceBox<String>(
                  label: 'Gender',
                  options: const {'Male': 'Male', 'Female': 'Female', 'Other': 'Other'},
                  value: _gender,
                  must: true,
                  onChanged: (v) => setState(() => _gender = v)),
              ChoiceBox<int>(
                  label: 'Category',
                  options: data.categories,
                  value: _category,
                  must: true,
                  onChanged: (v) => setState(() => _category = v)),
              FormBox('Fitness goal', _goal, check: mustFill, maxLength: 190),
              ChoiceBox<int>(
                  label: 'Membership plan',
                  options: data.plans,
                  value: _plan,
                  must: true,
                  onChanged: (v) => setState(() => _plan = v)),
              DateBox(
                  label: 'Membership starts',
                  date: _start,
                  onChanged: (d) => setState(() => _start = d)),
              if (data.plans.isEmpty || data.categories.isEmpty)
                const ErrorLine('Add a membership plan and a category first, from the menu.'),
              ErrorLine(_error),
              BusyButton(label: 'Make member', onPressed: _save),
            ],
          ),
        ),
      );
}
