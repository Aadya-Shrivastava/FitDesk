import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/aiplanmodel.dart';
import 'package:gymadmin/Model/staffmodel.dart';
import 'package:gymadmin/controller/aiplancontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// AI plans of all my members, or of one [member].
class AiPlansView extends StatefulWidget {
  final StaffMember? member;
  const AiPlansView({super.key, this.member});

  @override
  State<AiPlansView> createState() => _AiPlansViewState();
}

class _AiPlansViewState extends State<AiPlansView> {
  late final c = AiPlansController(memberId: widget.member?.id)..list.reload();

  Future<void> _create() async {
    final plan = await Get.toNamed(RouteName.aiPlanCreate, arguments: widget.member);
    if (plan is AiPlan) await Get.toNamed(RouteName.aiPlanReview, arguments: plan);
    await c.list.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar(
            widget.member == null ? 'AI plans' : '${widget.member!.name}: AI plans'),
        floatingActionButton: widget.member == null
            ? null
            : FloatingActionButton.extended(
                onPressed: _create,
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('New plan')),
        body: Column(children: [
          const SizedBox(height: 12),
          Obx(() => FilterChips(
              options: const {'draft': 'To check', 'approved': 'Approved', 'rejected': 'Rejected'},
              selected: c.status.value,
              onPick: c.setStatus)),
          Expanded(
            child: PagedBody<AiPlan>(
              loader: c.list,
              emptyIcon: Icons.auto_awesome_outlined,
              emptyTitle: 'No plans here',
              emptyText: widget.member == null
                  ? 'Open a member and choose AI plans to make one.'
                  : 'Tap New plan to make one.',
              row: (p) => AppCard(
                onTap: () async {
                  final done = await Get.toNamed(RouteName.aiPlanReview, arguments: p);
                  if (done == true) c.list.reload();
                },
                child: Row(children: [
                  IconBadge(
                      p.isWorkout ? Icons.fitness_center_rounded : Icons.restaurant_rounded,
                      color: AppPalette.secondary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.memberName, style: appText(14.5, weight: FontWeight.w600)),
                      Text(p.title, style: appText(12, color: AppPalette.textSecondary)),
                      if (p.summary.isNotEmpty)
                        Text(p.summary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: appText(12, color: AppPalette.textSecondary)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  _chip(p),
                ]),
              ),
            ),
          ),
        ]),
      );

  static Widget _chip(AiPlan p) => switch (p.status) {
        'approved' => StatusChip(label: 'Approved', color: AppPalette.success),
        'rejected' => StatusChip(label: 'Rejected', color: AppPalette.error),
        _ => StatusChip(label: 'AI draft', color: AppPalette.warning),
      };
}

class AiPlanCreateView extends StatefulWidget {
  final StaffMember member;
  const AiPlanCreateView({super.key, required this.member});

  @override
  State<AiPlanCreateView> createState() => _AiPlanCreateViewState();
}

class _AiPlanCreateViewState extends State<AiPlanCreateView> {
  late final c = AiPlanCreateController(widget.member.id);
  final _medical = TextEditingController(), _notes = TextEditingController();
  String _type = 'workout', _level = 'beginner', _food = 'vegetarian';
  int _days = 4;

  @override
  void dispose() {
    _medical.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _finish(Future<AiPlan?> job) async {
    final plan = await job;
    if (plan != null && mounted) Get.back(result: plan);
  }

  Future<void> _create() => _finish(c.create({
        'type': _type,
        'level': _level,
        'days_per_week': _days,
        'food_preference': _food,
        'medical_notes': _medical.text.trim(),
        'instructions': _notes.text.trim(),
      }));

  @override
  Widget build(BuildContext context) => Obx(() {
        final sending = c.sending.value;
        return PopScope(
          canPop: !sending,
          onPopInvokedWithResult: (done, _) {
            if (!done) say('Still working', 'The plan is being written. Please wait.');
          },
          child: Scaffold(
            backgroundColor: AppPalette.background,
            appBar: simpleAppBar('New AI plan'),
            body: sending ? const _Writing() : _form(),
          ),
        );
      });

  Widget _form() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('For ${widget.member.name}', style: appText(17, weight: FontWeight.w700)),
          Text('You check the plan first. The member sees nothing until you approve it.',
              style: appText(12.5, color: AppPalette.textSecondary)),
          const SizedBox(height: 18),
          _pick('Plan', const {'workout': 'Workout', 'diet': 'Diet'}, _type,
              (v) => setState(() => _type = v)),
          _pick(
              'Level',
              const {
                'beginner': 'Beginner',
                'intermediate': 'Intermediate',
                'advanced': 'Advanced'
              },
              _level,
              (v) => setState(() => _level = v)),
          _pick('Days a week', {for (var i = 1; i <= 6; i++) i: '$i'}, _days,
              (v) => setState(() => _days = v)),
          _pick(
              'Food',
              const {
                'vegetarian': 'Vegetarian',
                'eggetarian': 'Eggetarian',
                'non_vegetarian': 'Non-vegetarian',
                'vegan': 'Vegan',
                'jain': 'Jain'
              },
              _food,
              (v) => setState(() => _food = v)),
          FormBox('Medical notes', _medical,
              hint: 'Injuries, illness, allergies', lines: 2, maxLength: 500),
          FormBox('Instructions', _notes,
              hint: 'Anything the plan should follow', lines: 2, maxLength: 500),
          Obx(() => ErrorLine(c.error.value)),
          Obx(() => c.mustCheck.value
              ? BusyButton(
                  label: 'Check my list', icon: Icons.refresh_rounded, onPressed: () => _finish(c.checkList()))
              : BusyButton(
                  label: 'Create plan', icon: Icons.auto_awesome_outlined, onPressed: _create)),
        ],
      );

  Widget _pick<K>(String label, Map<K, String> options, K value, ValueChanged<K> onPick) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: appText(13, color: AppPalette.textSecondary)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 2, children: [
            for (final e in options.entries)
              PickChip(label: e.value, selected: e.key == value, onTap: () => onPick(e.key)),
          ]),
        ]),
      );
}

class _Writing extends StatelessWidget {
  const _Writing();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircularProgressIndicator(color: AppPalette.secondary),
            const SizedBox(height: 22),
            Text('Writing the plan', style: appText(18, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('This can take over a minute. Keep the app open.',
                textAlign: TextAlign.center, style: appText(13, color: AppPalette.textSecondary)),
          ]),
        ),
      );
}
