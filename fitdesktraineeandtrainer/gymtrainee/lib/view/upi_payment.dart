import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/Model/extramodels.dart';
import 'package:gymtrainee/Model/paymentmodel.dart';
import 'package:gymtrainee/controller/paymentcontroller.dart';
import 'package:gymtrainee/theme/app_palette.dart';
import 'package:gymtrainee/widgets/ui_kit.dart';
import 'package:url_launcher/url_launcher.dart';

/// Pay by UPI, then send the reference. The gym confirms it by hand.
class UpiPaymentView extends StatefulWidget {
  final FeeItem fee;
  final PaymentIntent intent;
  const UpiPaymentView({super.key, required this.fee, required this.intent});

  @override
  State<UpiPaymentView> createState() => _UpiPaymentViewState();
}

class _UpiPaymentViewState extends State<UpiPaymentView> {
  final PaymentController c = Get.find<PaymentController>();
  final _reference = TextEditingController();
  String? _error;
  bool _sent = false;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<void> _openApp() async {
    final uri = Uri.tryParse(widget.intent.upiUrl);
    var opened = false;
    if (uri != null && uri.scheme == 'upi') {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } on PlatformException {
        opened = false;
      }
    }
    if (!opened && mounted) {
      Get.snackbar('No UPI app found', 'Scan the QR with a UPI app on another phone.',
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Future<void> _send() async {
    final ref = _reference.text.trim();
    if (ref.length < 6) {
      setState(() => _error = 'Enter the UPI reference from your payment app.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final problem = await c.confirmUpi(widget.fee.id!, ref);
    if (!mounted) return;
    setState(() {
      _error = problem;
      _sent = problem == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: simpleAppBar('Pay by UPI'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: _sent ? _done() : _form(),
        ),
      ),
    );
  }

  List<Widget> _done() => [
        const SizedBox(height: 40),
        Center(
            child: IconBadge(Icons.hourglass_top_rounded, color: AppPalette.warning, size: 84)),
        const SizedBox(height: 20),
        Text('Reference sent',
            textAlign: TextAlign.center, style: appText(22, weight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text('The gym will confirm your payment.',
            textAlign: TextAlign.center, style: appText(14, color: AppPalette.textSecondary)),
        const SizedBox(height: 28),
        BusyButton(label: 'Done', onPressed: () => Get.back()),
      ];

  List<Widget> _form() {
    final svg = widget.intent.qrSvg;
    return [
      AppCard(
        gradient: AppPalette.headerGradient,
        child: Column(
          children: [
            Text('Amount to pay', style: appText(12.5, color: AppPalette.textSecondary)),
            const SizedBox(height: 4),
            Text(fmtMoney(widget.fee.balanceAmount),
                style: appText(30, weight: FontWeight.w700)),
            if (widget.fee.invoiceNumber != null)
              Text('Invoice ${widget.fee.invoiceNumber}',
                  style: appText(12, color: AppPalette.textSecondary)),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (svg != null)
        Center(
          child: Container(
            width: 232,
            height: 232,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: SvgPicture.string(
              svg,
              semanticsLabel: 'UPI payment QR',
              errorBuilder: (_, _, _) => const Center(
                child: Text('QR could not be shown', style: TextStyle(color: Colors.black87)),
              ),
            ),
          ),
        ),
      const SizedBox(height: 16),
      if (widget.intent.upiUrl.isNotEmpty)
        BusyButton(
            label: 'Open UPI app', icon: Icons.open_in_new_rounded, onPressed: _openApp),
      const SizedBox(height: 26),
      const SectionHeader('After you have paid'),
      TextField(
        controller: _reference,
        textInputAction: TextInputAction.done,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
          LengthLimitingTextInputFormatter(40),
        ],
        decoration: InputDecoration(
          labelText: 'UPI reference (UTR)',
          helperText: 'The 12-digit number in your UPI app',
          errorText: _error,
          errorMaxLines: 3,
        ),
      ),
      const SizedBox(height: 14),
      BusyButton(label: 'Send reference', onPressed: _send),
      const SizedBox(height: 10),
      Text('The gym will confirm your payment.',
          textAlign: TextAlign.center, style: appText(12, color: AppPalette.textSecondary)),
    ];
  }
}
