import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/controller/walletcontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

class WalletView extends StatelessWidget {
  WalletView({super.key});

  final c = Get.find<WalletController>();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('WhatsApp wallet', actions: [
          IconButton(
              tooltip: 'Sent messages',
              icon: const Icon(Icons.chat_outlined),
              onPressed: () => Get.toNamed(RouteName.whatsappMessages)),
        ]),
        body: Obx(() {
          final w = c.wallet.data.value, error = c.wallet.error.value;
          if (w == null) {
            return error.isEmpty ? const LoadingView() : ErrorView(message: error, onRetry: c.load);
          }
          return NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.extentAfter < 300 && c.statement.moreError.value.isEmpty) {
                c.statement.loadMore();
              }
              return false;
            },
            child: RefreshIndicator(
              color: AppPalette.secondary,
              onRefresh: c.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (error.isNotEmpty) ...[
                    InlineError(message: error, onRetry: c.load),
                    const SizedBox(height: 12),
                  ],
                  _balance(w),
                  const SizedBox(height: 12),
                  if (c.pending.value != null) _pending() else _rechargeButton(context, w),
                  const SizedBox(height: 26),
                  const SectionHeader('Statement'),
                  ..._statement(),
                ],
              ),
            ),
          );
        }),
      );

  Widget _balance(Wallet w) => AppCard(
        gradient: AppPalette.headerGradient,
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text('Balance', style: appText(12.5, color: AppPalette.textSecondary))),
            StatusChip(
                label: w.enabled ? 'On' : 'Off',
                color: w.enabled ? AppPalette.success : AppPalette.warning),
          ]),
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(fmtMoney(w.balance), style: appText(34, weight: FontWeight.w700))),
          const SizedBox(height: 4),
          Text('${w.messagesLeft} messages left  •  ${fmtMoney(w.price)} each',
              style: appText(13, color: AppPalette.textSecondary)),
          if (!w.enabled && w.statusText.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(w.statusText, style: appText(13, color: AppPalette.warning)),
          ],
        ]),
      );

  Widget _rechargeButton(BuildContext context, Wallet w) => BusyButton(
      label: 'Recharge',
      icon: Icons.add_rounded,
      busy: c.paying.value,
      onPressed: () { showAppSheet<void>(context, _RechargeSheet(c: c, w: w)); });

  Widget _pending() {
    final p = c.pending.value!;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(c.refused ? 'Payment needs a check' : 'Payment received',
            style: appText(15, weight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(
            c.refused
                ? '${p['problem']} Do not pay again for this recharge. '
                    'Show the payment ID to FitDesk support.'
                : '${WalletController.safeText} You do not need to pay again.',
            style: appText(13, color: AppPalette.textSecondary)),
        InfoLine('Payment ID', '${p['razorpay_payment_id']}'),
        const SizedBox(height: 8),
        BusyButton(
            label: 'Check again',
            icon: Icons.refresh_rounded,
            busy: c.verifying.value,
            onPressed: c.verify),
        if (c.refused)
          TextButton(
              onPressed: c.clearPending,
              child: Text('Hide this', style: TextStyle(color: AppPalette.secondary))),
      ]),
    );
  }

  List<Widget> _statement() {
    final s = c.statement;
    if (s.items.isEmpty) {
      if (s.error.value.isNotEmpty) return [InlineError(message: s.error.value, onRetry: s.reload)];
      if (s.loading.value) return const [Padding(padding: EdgeInsets.all(20), child: LoadingView())];
      return const [
        NoteCard(
            icon: Icons.receipt_long_outlined,
            title: 'No entries yet',
            text: 'Recharges and sent messages will show up here.')
      ];
    }
    return [
      for (final e in s.items)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: WalletEntryCard(e)),
      if (s.moreError.value.isNotEmpty) InlineError(message: s.moreError.value, onRetry: s.loadMore),
      if (s.loadingMore.value) const LoadingView(),
    ];
  }
}

class WalletEntryCard extends StatelessWidget {
  final WalletEntry e;
  const WalletEntryCard(this.e, {super.key});

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.note ?? words(e.title), style: appText(13.5, weight: FontWeight.w600)),
              Text(fmtDate(e.createdAt, pattern: 'dd MMM yyyy, hh:mm a'),
                  style: appText(12, color: AppPalette.textSecondary)),
            ]),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${e.amount > 0 ? '+' : ''}${fmtMoney(e.amount)}',
                style: appText(14.5,
                    weight: FontWeight.w700,
                    color: e.amount > 0 ? AppPalette.success : AppPalette.textPrimary)),
            if (e.balance != null)
              Text('Balance ${fmtMoney(e.balance!)}',
                  style: appText(11.5, color: AppPalette.textSecondary)),
          ]),
        ]),
      );
}

class _RechargeSheet extends StatefulWidget {
  final WalletController c;
  final Wallet w;
  const _RechargeSheet({required this.c, required this.w});

  @override
  State<_RechargeSheet> createState() => _RechargeSheetState();
}

class _RechargeSheetState extends State<_RechargeSheet> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: '${_quick.firstOrNull ?? widget.w.minRecharge}');
  String? _error;

  int get _min => widget.w.minRecharge;
  int? get _max => widget.w.maxRecharge;
  late final _quick =
      [500, 1000, 2000, 5000].where((a) => a >= _min && (_max == null || a <= _max!)).toList();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String? _check(String t) {
    final a = int.tryParse(t) ?? 0;
    if (a < _min) return 'At least ${fmtMoney(_min)}';
    if (_max != null && a > _max!) return 'At most ${fmtMoney(_max!)}';
    return null;
  }

  Future<void> _pay() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    final problem = await widget.c.recharge(int.parse(_amount.text.trim()));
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
          Text('Recharge', style: appText(18, weight: FontWeight.w700)),
          if (!widget.w.enabled)
            Text('You can recharge now; messages start once WhatsApp is turned on.',
                style: appText(12.5, color: AppPalette.textSecondary)),
          const SizedBox(height: 14),
          FormBox('Amount', _amount,
              suffix: '₹',
              keyboard: TextInputType.number,
              formatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6)
              ],
              check: _check),
          Wrap(spacing: 8, children: [
            for (final a in _quick)
              PickChip(
                  label: fmtMoney(a),
                  selected: _amount.text == '$a',
                  onTap: () => setState(() => _amount.text = '$a')),
          ]),
          const SizedBox(height: 14),
          ErrorLine(_error),
          BusyButton(label: 'Pay', onPressed: _pay),
        ]),
      );
}

/// WhatsApp messages sent from this gym's wallet.
class WhatsappMessagesView extends StatefulWidget {
  const WhatsappMessagesView({super.key});

  @override
  State<WhatsappMessagesView> createState() => _WhatsappMessagesViewState();
}

class _WhatsappMessagesViewState extends State<WhatsappMessagesView> {
  final list = PagedLoader<WhatsappMessage>((page) async => PageOf.parse(
      await Api.get('/gym-owner/whatsapp/messages?page=$page'),
      const ['messages'],
      WhatsappMessage.fromJson))
    ..reload();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('WhatsApp messages'),
        body: PagedBody<WhatsappMessage>(
          loader: list,
          emptyIcon: Icons.chat_outlined,
          emptyTitle: 'No messages yet',
          emptyText: 'Reminders sent on WhatsApp will show up here.',
          row: (m) => AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.to, style: appText(14, weight: FontWeight.w600)),
                  if (m.text.isNotEmpty)
                    Text(m.text.contains(' ') ? m.text : words(m.text),
                        style: appText(12.5, color: AppPalette.textSecondary)),
                  const SizedBox(height: 4),
                  Text(timeAgo(m.createdAt), style: appText(11.5, color: AppPalette.textFaint)),
                ]),
              ),
              if (m.status.isNotEmpty) ...[
                const SizedBox(width: 8),
                StatusChip(
                    label: words(m.status),
                    color: switch (m.status) {
                      'failed' => AppPalette.error,
                      'sent' || 'delivered' || 'read' => AppPalette.success,
                      _ => AppPalette.warning,
                    }),
              ],
            ]),
          ),
        ),
      );
}
