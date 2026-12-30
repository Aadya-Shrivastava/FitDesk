import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/aiplanmodel.dart';
import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/controller/aiplancontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// Shows a plan. A draft can be edited, then approved or rejected.
class AiPlanReviewView extends StatefulWidget {
  final AiPlan p;
  const AiPlanReviewView({super.key, required this.p});

  @override
  State<AiPlanReviewView> createState() => _AiPlanReviewViewState();
}

class _AiPlanReviewViewState extends State<AiPlanReviewView> {
  late final Map<String, dynamic> _plan = widget.p.copyPlan();
  bool _rejecting = false;

  AiPlan get p => widget.p;
  bool get _changed => json.encode(_plan) != json.encode(p.plan);

  // Lists inside the raw JSON, changed in place so unknown fields survive.
  List<dynamic> _list(Map<dynamic, dynamic> of, String key) {
    if (of[key] is! List) of[key] = <dynamic>[];
    return of[key] as List<dynamic>;
  }

  Future<bool> _mayLeave() => !p.isDraft || !_changed
      ? Future.value(true)
      : askConfirm(context,
          title: 'Leave without saving?',
          content: const Text('Your changes are only sent when you approve the plan.'),
          yes: 'Leave',
          danger: true);

  Future<void> _reject() async {
    final sure = await askConfirm(context,
        title: 'Reject this plan?',
        content: Text('${p.memberName} will not get it.'),
        yes: 'Reject',
        danger: true);
    if (!sure || !mounted) return;
    setState(() => _rejecting = true);
    final problem = await AiPlansController.reject(p);
    if (!mounted) return;
    setState(() => _rejecting = false);
    if (problem != null) return say('Could not reject', problem);
    Get.back(result: true);
    say('Plan rejected', '${p.memberName} will not get it.');
  }

  Future<void> _approve() async {
    final done = await showAppSheet<bool>(
        context, _ApproveSheet(p: p, edited: _changed ? _plan : null));
    if (done != true || !mounted) return;
    Get.back(result: true);
    say('Plan approved', '${p.memberName} can see it now.');
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !p.isDraft || !_changed,
        onPopInvokedWithResult: (done, _) async {
          if (!done && await _mayLeave() && context.mounted) Navigator.of(context).pop();
        },
        child: Scaffold(
          backgroundColor: AppPalette.background,
          appBar: simpleAppBar(p.title),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (p.isDraft) const _DraftNote(),
              Text(p.memberName, style: appText(20, weight: FontWeight.w700)),
              const SizedBox(height: 10),
              _about(),
              const SizedBox(height: 20),
              if (p.isWorkout) ..._days() else ..._meals(),
            ],
          ),
          bottomNavigationBar: !p.isDraft
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Row(children: [
                      SizedBox(
                        height: 50,
                        child: OutlinedButton(
                          onPressed: _rejecting ? null : _reject,
                          style: OutlinedButton.styleFrom(
                              foregroundColor: AppPalette.error,
                              side: BorderSide(color: AppPalette.error),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14))),
                          child: Text(_rejecting ? 'Rejecting...' : 'Reject'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                          child: BusyButton(
                              label: _changed ? 'Approve with changes' : 'Approve',
                              onPressed: _rejecting ? null : () { _approve(); })),
                    ]),
                  ),
                ),
        ),
      );

  Widget _about() {
    final cautions = asList(_plan['precautions']).map(asText).nonNulls.toList();
    final kcal = asText(_plan['daily_calories']), protein = asText(_plan['protein_g']);
    return AppCard(
      onTap: p.isDraft ? _editAbout : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('About this plan', style: appText(14.5, weight: FontWeight.w600))),
          if (p.isDraft) Icon(Icons.edit_outlined, size: 18, color: AppPalette.secondary),
        ]),
        if (asText(_plan['summary']) != null) ...[
          const SizedBox(height: 6),
          Text(asText(_plan['summary'])!, style: appText(13, color: AppPalette.textSecondary)),
        ],
        if (kcal != null) InfoLine('Calories a day', '$kcal kcal'),
        if (protein != null) InfoLine('Protein a day', '$protein g'),
        if (cautions.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Take care', style: appText(13, weight: FontWeight.w600, color: AppPalette.warning)),
          for (final t in cautions)
            Text('• $t', style: appText(12.5, color: AppPalette.textSecondary)),
        ],
      ]),
    );
  }

  // Splits a box with one entry per line.
  static List<String> _lines(String text) =>
      text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

  Future<void> _editAbout() => _edit('About this plan', [
        _Box('Summary', asText(_plan['summary']) ?? '', lines: 3),
        _Box('Take care (one per line)', asList(_plan['precautions']).join('\n'), lines: 3),
        if (!p.isWorkout) ...[
          _Box('Calories a day', asText(_plan['daily_calories']) ?? '', number: true),
          _Box('Protein a day (g)', asText(_plan['protein_g']) ?? '', number: true),
        ],
      ], (v) {
        _plan['summary'] = v[0];
        _plan['precautions'] = _lines(v[1]);
        if (!p.isWorkout) {
          _plan['daily_calories'] = numberOrText(v[2]);
          _plan['protein_g'] = numberOrText(v[3]);
        }
      });

  Future<void> _edit(String title, List<_Box> boxes, void Function(List<String>) save,
      {VoidCallback? remove}) async {
    await showAppSheet<void>(
        context,
        _EditSheet(
            title: title,
            boxes: boxes,
            onSave: (v) => setState(() => save(v)),
            onRemove: remove == null ? null : () => setState(remove)));
  }

  // ---------------------------------------------------------------- workout

  List<Widget> _days() => [
        for (final day in _list(_plan, 'days').whereType<Map<dynamic, dynamic>>())
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(asText(day['day']) ?? 'Day', style: appText(15.5, weight: FontWeight.w700)),
                if (asText(day['focus']) != null)
                  Text(asText(day['focus'])!,
                      style: appText(12.5, color: AppPalette.textSecondary)),
                const SizedBox(height: 6),
                for (final e in _list(day, 'exercises').whereType<Map<dynamic, dynamic>>())
                  _EditRow(
                      title: asText(e['name']) ?? 'Exercise',
                      text: exerciseLine(asMap(e)!),
                      onTap: p.isDraft ? () => _editExercise(day, e) : null),
                if (p.isDraft) _addButton('Add exercise', () => _editExercise(day, null)),
              ]),
            ),
          ),
      ];

  Future<void> _editExercise(Map<dynamic, dynamic> day, Map<dynamic, dynamic>? e) {
    final list = _list(day, 'exercises');
    String old(String key) => asText(e?[key]) ?? '';
    return _edit(
        e == null ? 'Add exercise' : 'Edit exercise',
        [
          _Box('Name', old('name'), must: true),
          _Box('Sets', e == null ? '3' : old('sets'), number: true, must: true),
          _Box('Reps', e == null ? '12' : old('reps'), must: true),
          _Box('Rest (seconds)', e == null ? '60' : old('rest_seconds'), number: true),
          _Box('Weight (kg)', e == null ? '0' : old('weight_kg'), number: true),
        ], (v) {
      final target = e ?? <String, dynamic>{};
      target['name'] = v[0];
      target['sets'] = numberOrText(v[1]);
      target['reps'] = numberOrText(v[2]);
      target['rest_seconds'] = numberOrText(v[3].isEmpty ? '0' : v[3]);
      target['weight_kg'] = numberOrText(v[4].isEmpty ? '0' : v[4]);
      if (e == null) list.add(target);
    }, remove: e == null ? null : () => list.remove(e));
  }

  // ---------------------------------------------------------------- diet

  List<Widget> _meals() => [
        for (final m in _list(_plan, 'meals').whereType<Map<dynamic, dynamic>>())
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: _EditRow(
                  title: [
                    mealNames[m['meal']] ?? words(asText(m['meal'])),
                    ?asText(m['time']),
                  ].join('  •  '),
                  text: [
                    asList(m['items']).join(', '),
                    if (asText(m['calories']) != null) '${m['calories']} kcal',
                  ].where((t) => t.isNotEmpty).join('\n'),
                  onTap: p.isDraft ? () => _editMeal(m) : null),
            ),
          ),
      ];

  Future<void> _editMeal(Map<dynamic, dynamic> m) => _edit(
          mealNames[m['meal']] ?? words(asText(m['meal'])), [
        _Box('Time', asText(m['time']) ?? ''),
        _Box('Food (one per line)', asList(m['items']).join('\n'), lines: 4, must: true),
        _Box('Calories', asText(m['calories']) ?? '', number: true),
      ], (v) {
        m['time'] = v[0];
        m['items'] = _lines(v[1]);
        m['calories'] = numberOrText(v[2].isEmpty ? '0' : v[2]);
      }, remove: () => _list(_plan, 'meals').remove(m));

  static Widget _addButton(String label, VoidCallback onTap) => TextButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.add_rounded, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(foregroundColor: AppPalette.secondary, padding: EdgeInsets.zero));
}

class _DraftNote extends StatelessWidget {
  const _DraftNote();

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: AppPalette.warning.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppPalette.warning.withValues(alpha: 0.4))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.auto_awesome_outlined, size: 20, color: AppPalette.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('AI draft', style: appText(13.5, weight: FontWeight.w700, color: AppPalette.warning)),
              Text('Check every line before you approve it. Tap anything to change it.',
                  style: appText(12.5)),
            ]),
          ),
        ]),
      );
}

class _EditRow extends StatelessWidget {
  final String title, text;
  final VoidCallback? onTap;
  const _EditRow({required this.title, required this.text, this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: appText(13.5, weight: FontWeight.w600)),
                if (text.isNotEmpty) Text(text, style: appText(12, color: AppPalette.textSecondary)),
              ]),
            ),
            if (onTap != null) Icon(Icons.edit_outlined, size: 18, color: AppPalette.secondary),
          ]),
        ),
      );
}

class _Box {
  final String label, text;
  final int lines;
  final bool number, must;
  const _Box(this.label, this.text, {this.lines = 1, this.number = false, this.must = false});
}

class _EditSheet extends StatefulWidget {
  final String title;
  final List<_Box> boxes;
  final ValueChanged<List<String>> onSave;
  final VoidCallback? onRemove;
  const _EditSheet({required this.title, required this.boxes, required this.onSave, this.onRemove});

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  final _form = GlobalKey<FormState>();
  late final _text = [for (final b in widget.boxes) TextEditingController(text: b.text)];

  @override
  void dispose() {
    for (final t in _text) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(widget.title, style: appText(18, weight: FontWeight.w700))),
            if (widget.onRemove != null)
              IconButton(
                  tooltip: 'Remove',
                  color: AppPalette.error,
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () {
                    widget.onRemove!();
                    Navigator.pop(context);
                  }),
          ]),
          const SizedBox(height: 14),
          for (final (i, b) in widget.boxes.indexed)
            FormBox(b.label, _text[i],
                lines: b.lines,
                keyboard: b.number ? const TextInputType.numberWithOptions(decimal: true) : null,
                formatters: b.number
                    ? [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,5}\.?\d{0,2}'))]
                    : null,
                check: b.must ? mustFill : null),
          BusyButton(
              label: 'Save',
              onPressed: () {
                if (!_form.currentState!.validate()) return;
                widget.onSave([for (final t in _text) t.text.trim()]);
                Navigator.pop(context);
              }),
        ]),
      );
}

class _ApproveSheet extends StatefulWidget {
  final AiPlan p;
  final Map<String, dynamic>? edited;
  const _ApproveSheet({required this.p, this.edited});

  @override
  State<_ApproveSheet> createState() => _ApproveSheetState();
}

class _ApproveSheetState extends State<_ApproveSheet> {
  DateTime _start = DateUtils.dateOnly(DateTime.now());
  late DateTime _end = DateUtils.addDaysToDate(_start, 27);
  String? _error;

  Future<void> _approve() async {
    setState(() => _error = null);
    final problem =
        await AiPlansController.approve(widget.p, _start, _end, edited: widget.edited);
    if (!mounted) return;
    if (problem == null) {
      Navigator.pop(context, true);
    } else {
      setState(() => _error = problem);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Approve for ${widget.p.memberName}', style: appText(18, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
              'The member sees the plan as soon as you approve it.'
              '${widget.edited == null ? '' : ' Your changes are included.'}',
              style: appText(12.5, color: AppPalette.textSecondary)),
          const SizedBox(height: 16),
          DateBox(
              label: 'Starts',
              date: _start,
              onChanged: (d) => setState(() {
                    _start = d;
                    if (_end.isBefore(d)) _end = DateUtils.addDaysToDate(d, 27);
                  })),
          DateBox(
              label: 'Ends',
              date: _end,
              first: _start,
              onChanged: (d) => setState(() => _end = d)),
          ErrorLine(_error),
          BusyButton(label: 'Approve', onPressed: _approve),
        ],
      );
}
