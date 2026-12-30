import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/Model/extramodels.dart';
import 'package:gymtrainee/Model/paymentmodel.dart';
import 'package:gymtrainee/controller/feescontroller.dart';
import 'package:gymtrainee/controller/paymentcontroller.dart';
import 'package:gymtrainee/theme/app_palette.dart';
import 'package:gymtrainee/widgets/fee_receipt.dart';
import 'package:gymtrainee/widgets/state_views.dart';
import 'package:gymtrainee/widgets/ui_kit.dart';

class FeesView extends StatefulWidget {
  const FeesView({super.key});

  @override
  State<FeesView> createState() => _FeesViewState();
}

class _FeesViewState extends State<FeesView> {
  final FeesController c = Get.put(FeesController());
  final PaymentController pay = Get.isRegistered<PaymentController>()
      ? Get.find<PaymentController>()
      : Get.put(PaymentController());

  @override
  void initState() {
    super.initState();
    // The dashboard keeps this controller alive, so load fresh data here.
    // After this frame: an observable must not change while building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!c.isLoading.value) c.fetchFees();
    });
  }

  Future<void> _refresh() => Future.wait([c.fetchFees(), pay.retryPending()]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: simpleAppBar('My Fees'),
      body: Obx(() {
        if (c.isLoading.value && c.fees.isEmpty) return const LoadingView();
        if (c.error.value.isNotEmpty && c.fees.isEmpty) {
          return ErrorView(message: c.error.value, onRetry: c.fetchFees);
        }
        if (c.fees.isEmpty) {
          return EmptyView(
            icon: Icons.receipt_long_rounded,
            title: 'No fee records yet',
            subtitle: 'Your invoices and payments will show up here once the gym adds them.',
            onRefresh: c.fetchFees,
          );
        }
        return RefreshIndicator(
          color: AppPalette.secondary,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (c.error.value.isNotEmpty) ...[
                InlineError(message: c.error.value, onRetry: _refresh),
                const SizedBox(height: 12),
              ],
              _Summary(c: c),
              const SizedBox(height: 22),
              SectionHeader('Invoices (${c.fees.length})'),
              for (final f in c.fees)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _FeeCard(f: f, pay: pay),
                ),
            ],
          ),
        );
      }),
    );
  }
}

class _Summary extends StatelessWidget {
  final FeesController c;
  const _Summary({required this.c});

  @override
  Widget build(BuildContext context) {
    final total = c.total;
    final paidShare = total > 0 ? (c.paid / total).clamp(0.0, 1.0) : 0.0;
    return AppCard(
      gradient: AppPalette.headerGradient,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Outstanding balance', style: appText(12.5, color: AppPalette.textSecondary)),
          const SizedBox(height: 4),
          Text(fmtMoney(c.balance),
              style: appText(30,
                  weight: FontWeight.w700,
                  color: c.balance > 0 ? AppPalette.textPrimary : AppPalette.success)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: paidShare,
              minHeight: 8,
              backgroundColor: AppPalette.track,
              color: AppPalette.success,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _stat('Total', fmtMoney(total)),
              _stat('Paid', fmtMoney(c.paid), color: AppPalette.success),
              _stat('Pending', '${c.pendingCount}',
                  color: c.pendingCount > 0 ? AppPalette.warning : null),
              if (c.overdue > 0)
                _stat('Overdue', fmtMoney(c.overdue), color: AppPalette.error),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, {Color? color}) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: appText(11, color: AppPalette.textSecondary)),
            const SizedBox(height: 2),
            Text(value,
                style: appText(14, weight: FontWeight.w700, color: color ?? AppPalette.textPrimary)),
          ],
        ),
      );
}

class _FeeCard extends StatelessWidget {
  final FeeItem f;
  final PaymentController pay;
  const _FeeCard({required this.f, required this.pay});

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    if (f.isPaid) {
      color = AppPalette.success;
      label = 'PAID';
    } else if (f.isPartial) {
      color = AppPalette.warning;
      label = 'PARTIAL';
    } else {
      color = AppPalette.error;
      label = (f.status ?? 'DUE').toUpperCase();
    }

    final period = [
      if (f.durationType != null) f.durationType!,
      if (f.monthNumber != null) 'Month ${f.monthNumber}',
    ].join(' • ');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(Icons.receipt_long_rounded, color: color, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.title ?? (f.invoiceNumber != null ? 'Invoice ${f.invoiceNumber}' : 'Fee'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appText(14.5, weight: FontWeight.w600)),
                    if (period.isNotEmpty || (f.title != null && f.invoiceNumber != null))
                      Text(
                        [if (f.title != null && f.invoiceNumber != null) '#${f.invoiceNumber}', if (period.isNotEmpty) period].join('  •  '),
                        style: appText(11.5, color: AppPalette.textSecondary),
                      ),
                  ],
                ),
              ),
              StatusChip(label: label, color: color),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _kv('Amount', fmtMoney(f.amount)),
              _kv('Paid', fmtMoney(f.paidAmount)),
              _kv('Balance', fmtMoney(f.balanceAmount < 0 ? 0 : f.balanceAmount),
                  color: f.balanceAmount > 0 ? AppPalette.warning : null),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppPalette.border),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.event_rounded, size: 14, color: AppPalette.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  [
                    if (f.isPaid && f.paidDate != null) 'Paid on ${fmtDate(f.paidDate)}',
                    if (f.dueDate != null && (!f.isPaid || f.isRecurring))
                      '${f.dueLabel} ${fmtDate(f.dueDate)}',
                  ].join('  •  '),
                  style: appText(11.5, color: AppPalette.textSecondary),
                ),
              ),
              if (f.paymentMethod != null)
                Text(f.paymentMethod!.toUpperCase(),
                    style: appText(11, weight: FontWeight.w600, color: AppPalette.secondary)),
            ],
          ),
          if (f.notes != null) ...[
            const SizedBox(height: 8),
            Text(f.notes!, style: appText(11.5, color: AppPalette.textSecondary)),
          ],
          Obx(() => _PaySection(
                f: f,
                pay: pay,
                pending: pay.pending[f.id],
                upiReference: pay.upiSent[f.id],
                starting: pay.busyFee.value == f.id,
                blocked: pay.busyFee.value != null,
                verifying: pay.verifying.contains(f.id),
              )),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _action(Icons.picture_as_pdf_rounded,
                    f.isPaid || f.isPartial ? 'View receipt' : 'View invoice',
                    () => FeeReceipt.open(f)),
              ),
              const SizedBox(width: 10),
              Expanded(child: _action(Icons.share_rounded, 'Share', () => FeeReceipt.share(f))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String label, Future<void> Function() onTap) =>
      _FileButton(icon: icon, label: label, onTap: onTap);

  Widget _kv(String k, String v, {Color? color}) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(k, style: appText(11, color: AppPalette.textSecondary)),
            const SizedBox(height: 2),
            Text(v, style: appText(13.5, weight: FontWeight.w600, color: color ?? AppPalette.textPrimary)),
          ],
        ),
      );
}

/// Pay button, or what is happening with a payment already made.
class _PaySection extends StatelessWidget {
  final FeeItem f;
  final PaymentController pay;
  final PendingPayment? pending;
  final String? upiReference;
  final bool starting, blocked, verifying;
  const _PaySection({
    required this.f,
    required this.pay,
    required this.pending,
    required this.upiReference,
    required this.starting,
    required this.blocked,
    required this.verifying,
  });

  @override
  Widget build(BuildContext context) {
    final p = pending;
    if (p != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _note(p.problem.isEmpty
                ? 'Payment received, waiting to be confirmed. Do not pay again.'
                : '${p.problem} Do not pay again; contact your gym.'),
            SelectableText('Payment ID: ${p.paymentId}',
                style: appText(11.5, color: AppPalette.textSecondary)),
            const SizedBox(height: 10),
            BusyButton(
                label: 'Check payment', busy: verifying, onPressed: () => pay.verify(p.feeId)),
          ],
        ),
      );
    }
    if (!f.canPay) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (upiReference != null) ...[
            _note('UPI reference $upiReference sent. The gym will confirm your payment.'),
            const SizedBox(height: 4),
            TextButton(
              onPressed: blocked ? null : () => pay.pay(f),
              child: Text(starting ? 'Opening...' : 'Correct the reference'),
            ),
          ] else
            BusyButton(
              label: 'Pay ${fmtMoney(f.balanceAmount)}',
              busy: starting,
              onPressed: blocked ? null : () { pay.pay(f); },
            ),
        ],
      ),
    );
  }

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.hourglass_top_rounded, size: 16, color: AppPalette.warning),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: appText(12.5, color: AppPalette.warning))),
          ],
        ),
      );
}

/// Outlined button that shows progress while the PDF is fetched.
class _FileButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final Future<void> Function() onTap;
  const _FileButton({required this.icon, required this.label, required this.onTap});

  @override
  State<_FileButton> createState() => _FileButtonState();
}

class _FileButtonState extends State<_FileButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    await widget.onTap(); // reports its own errors
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: _busy ? null : _run,
        icon: _busy
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.secondary))
            : Icon(widget.icon, size: 17, color: AppPalette.secondary),
        label: Text(widget.label, style: appText(12, weight: FontWeight.w600)),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 10),
          side: BorderSide(color: AppPalette.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
}
