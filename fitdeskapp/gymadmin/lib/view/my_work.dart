import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:gymadmin/Model/staffmodel.dart';
import 'package:gymadmin/controller/staffcontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/date_calc.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// The trainer's own attendance as a month calendar.
class MyAttendanceView extends StatefulWidget {
  const MyAttendanceView({super.key});

  @override
  State<MyAttendanceView> createState() => _MyAttendanceViewState();
}

class _MyAttendanceViewState extends State<MyAttendanceView> {
  final c = workMonths()..loader.load();
  DateTime? _picked;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('My attendance', actions: [
          IconButton(
              tooltip: 'Scan to check in',
              icon: const Icon(Icons.qr_code_scanner_rounded),
              onPressed: () => Get.toNamed(RouteName.checkin)),
        ]),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Obx(() => MonthBar(
                month: c.month.value,
                onChanged: (m) {
                  _picked = null;
                  c.show(m);
                })),
          ),
          Expanded(
            child: LoaderBody<WorkMonth>(
              loader: c.loader,
              children: (d) => [
                AppCard(
                  padding: const EdgeInsets.all(10),
                  child: Column(children: [
                    _calendar(d),
                    const SizedBox(height: 8),
                    Text('${d.daysPresent} day${d.daysPresent == 1 ? '' : 's'} present',
                        style: appText(14, weight: FontWeight.w600, color: AppPalette.success)),
                    const SizedBox(height: 6),
                  ]),
                ),
                const SizedBox(height: 14),
                if (_picked != null) _day(d.days[_picked], _picked!),
                if (_picked == null && d.days.isEmpty)
                  const NoteCard(
                      icon: Icons.event_busy_rounded,
                      title: 'No attendance this month',
                      text: 'Scan the check-in QR at the gym to mark a day.')
                else if (_picked == null)
                  for (final e in d.days.entries.toList()..sort((a, b) => b.key.compareTo(a.key)))
                    Padding(
                        padding: const EdgeInsets.only(bottom: 10), child: _day(e.value, e.key)),
              ],
            ),
          ),
        ]),
      );

  Widget _calendar(WorkMonth d) => TableCalendar<WorkDay>(
        firstDay: DateTime(2020),
        lastDay: DateTime.now().add(const Duration(days: 366)),
        focusedDay: c.month.value,
        headerVisible: false,
        startingDayOfWeek: StartingDayOfWeek.monday,
        availableGestures: AvailableGestures.none,
        daysOfWeekHeight: 24,
        eventLoader: (day) {
          final w = d.days[DateTime(day.year, day.month, day.day)];
          return w == null ? const [] : [w];
        },
        selectedDayPredicate: (day) => isSameDay(day, _picked),
        onDaySelected: (day, _) => setState(() {
          final key = DateTime(day.year, day.month, day.day);
          _picked = _picked == key ? null : key;
        }),
        daysOfWeekStyle: DaysOfWeekStyle(
          weekdayStyle: appText(12, color: AppPalette.textSecondary),
          weekendStyle: appText(12, color: AppPalette.textSecondary),
        ),
        calendarStyle: CalendarStyle(outsideDaysVisible: false, defaultTextStyle: appText(13)),
        calendarBuilders: CalendarBuilders(
          markerBuilder: (_, _, _) => const SizedBox.shrink(),
          defaultBuilder: (_, day, _) => _cell(d, day),
          todayBuilder: (_, day, _) => _cell(d, day, ring: AppPalette.secondary),
          selectedBuilder: (_, day, _) => _cell(d, day, ring: AppPalette.textPrimary),
        ),
      );

  Widget _cell(WorkMonth d, DateTime day, {Color? ring}) {
    final present = d.days.containsKey(DateTime(day.year, day.month, day.day));
    return Center(
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: present ? AppPalette.success.withValues(alpha: 0.22) : null,
          border: ring == null ? null : Border.all(color: ring, width: 1.5),
        ),
        child: Text('${day.day}',
            style: appText(13,
                weight: present ? FontWeight.w700 : FontWeight.w400,
                color: present ? AppPalette.success : AppPalette.textPrimary)),
      ),
    );
  }

  Widget _day(WorkDay? w, DateTime day) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(fmtDate(apiDate(day), pattern: 'EEE, dd MMM yyyy'),
              style: appText(14.5, weight: FontWeight.w600)),
          const SizedBox(height: 4),
          if (w == null)
            Text('No check-in on this day', style: appText(12.5, color: AppPalette.textSecondary))
          else ...[
            InfoLine('In', fmtTime(w.inTime)),
            InfoLine('Out', fmtTime(w.outTime)),
            if (w.duration != null) InfoLine('Time at the gym', w.duration!),
          ],
        ]),
      );
}

/// The trainer's own pay. Read only.
class MyPayView extends StatefulWidget {
  const MyPayView({super.key});

  @override
  State<MyPayView> createState() => _MyPayViewState();
}

class _MyPayViewState extends State<MyPayView> {
  final c = payMonths()..loader.load();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('My pay'),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Obx(() => MonthBar(month: c.month.value, onChanged: c.show))),
          Expanded(
            child: LoaderBody<List<PayRow>>(
              loader: c.loader,
              isEmpty: (rows) => rows.isEmpty,
              empty: () => EmptyView(
                  icon: Icons.payments_outlined,
                  title: 'No pay for this month yet',
                  subtitle: 'Your gym adds it here once it is worked out.',
                  onRefresh: c.loader.load),
              children: (rows) => [for (final p in rows) _card(p), const SizedBox(height: 6)],
            ),
          ),
        ]),
      );

  Widget _card(PayRow p) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Total', style: appText(12.5, color: AppPalette.textSecondary)),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(fmtMoney(p.total), style: appText(28, weight: FontWeight.w700))),
                ]),
              ),
              if (p.status != null)
                StatusChip(
                    label: words(p.status),
                    color: p.isPaid ? AppPalette.success : AppPalette.warning),
            ]),
            const Divider(height: 26),
            InfoLine('Salary', fmtMoney(p.salary)),
            InfoLine('Collection', fmtMoney(p.collection)),
            InfoLine('Commission', fmtMoney(p.commission)),
            InfoLine('Bonus', fmtMoney(p.bonus)),
            InfoLine('Deduction', p.deduction == 0 ? fmtMoney(0) : '- ${fmtMoney(p.deduction)}'),
            if (DateCalc.parse(p.paidDate) != null) InfoLine('Paid on', fmtDate(p.paidDate)),
          ]),
        ),
      );
}
