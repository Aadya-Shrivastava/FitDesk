import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/memberplanmodel.dart';
import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/controller/ownercontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/view/broadcasts.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// A member's membership with freeze, plan change and transfer.
class MemberActionsView extends StatefulWidget {
  final Person person;
  const MemberActionsView({super.key, required this.person});

  @override
  State<MemberActionsView> createState() => _MemberActionsViewState();
}

class _MemberActionsViewState extends State<MemberActionsView> {
  late final c = MemberActionsController(widget.person.id!)..membership.load();
  String get _name => widget.person.name;

  Future<void> _sheet(Widget sheet, String done) async {
    if (await showAppSheet<bool>(context, sheet) == true) say('Done', done);
  }

  Future<void> _unfreeze() async {
    final sure = await askConfirm(context,
        title: 'Unfreeze membership?',
        content: Text('$_name can use the gym again from now.'),
        yes: 'Unfreeze');
    if (!sure) return;
    final problem = await c.unfreeze();
    say(problem == null ? 'Done' : 'Could not unfreeze',
        problem ?? 'The membership is active again.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('Membership'),
        body: LoaderBody<MembershipInfo>(
          loader: c.membership,
          children: (m) {
            final color = membershipColor(m), used = m.progress;
            return [
              Text(_name, style: appText(20, weight: FontWeight.w700)),
              const SizedBox(height: 12),
              ContactButtons(widget.person.phone),
              const SizedBox(height: 14),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                        child: Text(m.planTitle ?? 'No plan',
                            style: appText(17, weight: FontWeight.w600))),
                    StatusChip(label: m.summary, color: color),
                  ]),
                  if (used != null) ...[
                    const SizedBox(height: 14),
                    ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                            value: used,
                            minHeight: 6,
                            color: color,
                            backgroundColor: AppPalette.track)),
                  ],
                  const SizedBox(height: 8),
                  InfoLine('Started', fmtDate(m.startDate)),
                  InfoLine('Ends', m.isLifetime ? 'Lifetime' : fmtDate(m.expiryDate)),
                ]),
              ),
              const SizedBox(height: 20),
              const SectionHeader('Actions'),
              if (m.isFrozen)
                BusyButton(
                    label: 'Unfreeze', icon: Icons.play_arrow_rounded, onPressed: _unfreeze)
              else if (!m.isNone && !m.isExpired)
                LinkTile(
                    icon: Icons.ac_unit_rounded,
                    title: 'Freeze',
                    subtitle: 'Pause the membership for some days',
                    onTap: () => _sheet(
                        _FreezeSheet(c: c, name: _name), 'The membership is frozen.')),
              const SizedBox(height: 10),
              LinkTile(
                  icon: Icons.swap_vert_rounded,
                  title: 'Change plan',
                  subtitle: 'See what is left to pay first',
                  onTap: () => _sheet(_PlanSheet(c: c, name: _name), 'The plan was changed.')),
              const SizedBox(height: 10),
              if (!m.isNone && !m.isExpired)
                LinkTile(
                    icon: Icons.switch_account_outlined,
                    title: 'Transfer',
                    subtitle: 'Give the rest of it to another member',
                    onTap: () => _sheet(
                        _TransferSheet(c: c, from: widget.person), 'The membership was transferred.')),
              if (m.freezes.isNotEmpty) ..._periods('Freezes', m.freezes),
              if (m.history.isNotEmpty) ..._periods('History', m.history),
            ];
          },
        ),
      );

  static List<Widget> _periods(String title, List<MembershipPeriod> list) => [
        const SizedBox(height: 24),
        SectionHeader(title),
        for (final p in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                width: double.infinity,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (p.title != null)
                    Text(p.title!, style: appText(14, weight: FontWeight.w600)),
                  Text('${fmtDate(p.from)} – ${fmtDate(p.to)}',
                      style: appText(12.5, color: AppPalette.textSecondary)),
                  if (p.note != null)
                    Text(p.note!, style: appText(12.5, color: AppPalette.textSecondary)),
                ]),
              ),
            ),
          ),
      ];
}

class _FreezeSheet extends StatefulWidget {
  final MemberActionsController c;
  final String name;
  const _FreezeSheet({required this.c, required this.name});

  @override
  State<_FreezeSheet> createState() => _FreezeSheetState();
}

class _FreezeSheetState extends State<_FreezeSheet> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  DateTime _from = DateUtils.dateOnly(DateTime.now());
  late DateTime _to = DateUtils.addDaysToDate(_from, 7);
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    final sure = await askConfirm(context,
        title: 'Freeze membership?',
        content: Text('${widget.name} cannot check in from ${fmtDate(apiDate(_from))} '
            'to ${fmtDate(apiDate(_to))}.'),
        yes: 'Freeze');
    if (!sure) return;
    final problem = await widget.c.freeze(_from, _to, _reason.text.trim());
    if (!mounted) return;
    problem == null ? Navigator.pop(context, true) : setState(() => _error = problem);
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Freeze membership', style: appText(18, weight: FontWeight.w700)),
          const SizedBox(height: 14),
          DateBox(
              label: 'From',
              date: _from,
              onChanged: (d) => setState(() {
                    _from = d;
                    if (_to.isBefore(d)) _to = d;
                  })),
          DateBox(
              label: 'To', date: _to, first: _from, onChanged: (d) => setState(() => _to = d)),
          FormBox('Reason', _reason, hint: 'Travel, illness', maxLength: 190, check: mustFill),
          ErrorLine(_error),
          BusyButton(label: 'Freeze', onPressed: _save),
        ]),
      );
}

class _PlanSheet extends StatefulWidget {
  final MemberActionsController c;
  final String name;
  const _PlanSheet({required this.c, required this.name});

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  final plans = Loader(() => ownerChoices('memberships'))..load();
  int? _plan;
  String? _error;

  Future<void> _next() async {
    final plan = _plan;
    setState(() => _error = plan == null ? 'Choose a plan.' : null);
    if (plan == null) return;
    PlanChange? cost;
    final failed =
        await Api.attempt('Plan.preview', () async => cost = await widget.c.previewPlan(plan));
    if (!mounted) return;
    if (failed != null) return setState(() => _error = failed);
    final sure = await askConfirm(context,
        title: 'Change plan?',
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${widget.name} moves to ${plans.data.value?[plan]}.', style: appText(13.5)),
          const SizedBox(height: 8),
          InfoLine('Price', fmtMoney(cost!.price)),
          InfoLine('Credit from the old plan', '- ${fmtMoney(cost!.credit)}'),
          const Divider(),
          InfoLine('To pay', fmtMoney(cost!.payable), color: AppPalette.warning),
        ]),
        yes: 'Change plan');
    if (!sure) return;
    final problem = await widget.c.changePlan(plan);
    if (!mounted) return;
    problem == null ? Navigator.pop(context, true) : setState(() => _error = problem);
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final options = plans.data.value;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Change plan', style: appText(18, weight: FontWeight.w700)),
          const SizedBox(height: 14),
          if (plans.error.value.isNotEmpty)
            InlineError(message: plans.error.value, onRetry: plans.load)
          else if (options == null)
            const Padding(padding: EdgeInsets.all(20), child: LoadingView())
          else ...[
            ChoiceBox<int>(
                label: 'New plan',
                options: options,
                value: _plan,
                onChanged: (v) => setState(() => _plan = v)),
            ErrorLine(_error),
            BusyButton(label: 'See the price', onPressed: _next),
          ],
        ]);
      });
}

class _TransferSheet extends StatefulWidget {
  final MemberActionsController c;
  final Person from;
  const _TransferSheet({required this.c, required this.from});

  @override
  State<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<_TransferSheet> {
  final _charge = TextEditingController(text: '0');
  Person? _to;
  String? _error;

  @override
  void dispose() {
    _charge.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final found = await Get.to<List<Person>>(() => PeoplePicker(
        single: true,
        title: 'Transfer to',
        only: (p) => p.id != widget.from.id && (p.type == null || p.type == 'trainee')));
    if (found != null && mounted) setState(() => _to = found.first);
  }

  Future<void> _save() async {
    final to = _to;
    setState(() => _error = to == null ? 'Choose the member who gets it.' : null);
    if (to == null) return;
    final charge = num.tryParse(_charge.text.trim()) ?? 0;
    final sure = await askConfirm(context,
        title: 'Transfer membership?',
        content: Text('${widget.from.name} loses the membership and ${to.name} gets it. '
            'Charge: ${fmtMoney(charge)}.'),
        yes: 'Transfer',
        danger: true);
    if (!sure) return;
    final problem = await widget.c.transfer(to.id!, charge);
    if (!mounted) return;
    problem == null ? Navigator.pop(context, true) : setState(() => _error = problem);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Transfer membership', style: appText(18, weight: FontWeight.w700)),
          const SizedBox(height: 14),
          LinkTile(
              icon: Icons.person_search_outlined,
              title: _to?.name ?? 'Choose a member',
              subtitle: _to?.phone,
              onTap: _pick),
          const SizedBox(height: 14),
          FormBox('Charge', _charge,
              suffix: '₹',
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              formatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}\.?\d{0,2}'))]),
          ErrorLine(_error),
          BusyButton(label: 'Transfer', onPressed: _save),
        ],
      );
}
