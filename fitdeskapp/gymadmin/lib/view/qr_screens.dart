import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:open_filex/open_filex.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/controller/ownercontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

const _ink = Color(0xFF1C1528), _inkSoft = Color(0xFF625A75);

/// Full brightness and no sleep while this is on screen; both go back after.
class BrightScreen extends StatefulWidget {
  final Widget child;
  const BrightScreen({super.key, required this.child});

  @override
  State<BrightScreen> createState() => _BrightScreenState();
}

class _BrightScreenState extends State<BrightScreen> {
  static Future<void> _quiet(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {} // the QR still works on a phone that refuses this
  }

  @override
  void initState() {
    super.initState();
    _quiet(() => ScreenBrightness.instance.setApplicationScreenBrightness(1));
    _quiet(WakelockPlus.enable);
  }

  @override
  void dispose() {
    _quiet(ScreenBrightness.instance.resetApplicationScreenBrightness);
    _quiet(WakelockPlus.disable);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A QR that arrives as a base64 SVG.
class SvgQr extends StatelessWidget {
  final String base64Svg;
  const SvgQr(this.base64Svg, {super.key});

  static String? decode(String raw) {
    try {
      final text = utf8.decode(base64.decode(base64.normalize(
          raw.replaceFirst(RegExp(r'^data:[^,]*,'), '').replaceAll(RegExp(r'\s'), ''))));
      return text.contains('<svg') ? text : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final svg = decode(base64Svg);
    return AspectRatio(
      aspectRatio: 1,
      child: svg == null
          ? Center(
              child: Text('The QR could not be shown.\nPlease try again.',
                  textAlign: TextAlign.center, style: appText(14, color: _ink)))
          : SvgPicture.string(svg, semanticsLabel: 'QR code'),
    );
  }
}

class _WhitePage extends StatelessWidget {
  final String title;
  final Widget body;
  const _WhitePage({required this.title, required this.body});

  @override
  Widget build(BuildContext context) => BrightScreen(
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            foregroundColor: _ink,
            iconTheme: const IconThemeData(color: _ink),
            systemOverlayStyle: SystemUiOverlayStyle.dark,
            shape: const Border(),
            title: Text(title, style: appText(16, weight: FontWeight.w600, color: _ink)),
          ),
          body: SafeArea(child: body),
        ),
      );
}

/// Error on a white page, where the usual white text would not be readable.
class _WhiteError extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  const _WhiteError(this.message, this.onRetry);

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('The QR could not be loaded',
                textAlign: TextAlign.center,
                style: appText(17, weight: FontWeight.w700, color: _ink)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: appText(13, color: _inkSoft)),
            const SizedBox(height: 20),
            BusyButton(label: 'Try again', onPressed: onRetry),
          ]),
        ),
      );
}

const _whiteLoading = Center(child: CircularProgressIndicator(color: AppPalette.primary));

// ---------------------------------------------------------------- enquiry QR

/// Shown to a visitor, who scans it and fills in the enquiry form.
class EnquiryQrView extends StatefulWidget {
  const EnquiryQrView({super.key});

  @override
  State<EnquiryQrView> createState() => _EnquiryQrViewState();
}

class _EnquiryQrViewState extends State<EnquiryQrView> {
  final c = EnquiryQrController()..open();

  Future<void> _share(EnquiryQr q) => SharePlus.instance.share(ShareParams(
      text: 'Interested in ${q.gymName}? Fill in this short form: ${q.url}',
      sharePositionOrigin: _origin()));

  // iPad needs to know where the share window should point.
  Rect? _origin() {
    final box = context.findRenderObject() as RenderBox?;
    return box == null ? null : Rect.fromLTWH(0, box.size.height - 80, box.size.width, 80);
  }

  Future<void> _poster() async {
    final problem = await Api.attempt('Poster', () async {
      final file = await EnquiryQrController.poster();
      if (!mounted) return;
      final share = await showAppSheet<bool>(context, const _PosterSheet());
      if (share == null) return;
      if (share) {
        await SharePlus.instance.share(ShareParams(
            files: [XFile(file.path, mimeType: 'application/pdf')],
            sharePositionOrigin: _origin()));
      } else {
        final r = await OpenFilex.open(file.path, type: 'application/pdf');
        if (r.type != ResultType.done) {
          throw ApiException('No app on this phone can open a PDF. Use Share instead.');
        }
      }
    });
    if (problem != null) say('Poster', problem);
  }

  @override
  Widget build(BuildContext context) => _WhitePage(
        title: 'Enquiry QR',
        body: Obx(() {
          final q = c.qr.data.value, error = c.qr.error.value;
          if (q == null) return error.isEmpty ? _whiteLoading : _WhiteError(error, c.qr.load);
          return RefreshIndicator(
            onRefresh: c.qr.load,
            child: LayoutBuilder(
              builder: (_, box) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 16),
                  child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    Text(q.gymName,
                        textAlign: TextAlign.center,
                        style: appText(32, weight: FontWeight.w700, color: _ink)),
                    Column(children: [
                      Text('Scan to enquire', style: appText(15, color: _inkSoft)),
                      const SizedBox(height: 12),
                      ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: SvgQr(q.svg)),
                    ]),
                    Column(children: [
                      Text('by FitDesk', style: appText(17, weight: FontWeight.w600, color: _ink)),
                      Text('Powered by ${q.poweredBy}',
                          textAlign: TextAlign.center, style: appText(12.5, color: _inkSoft)),
                    ]),
                    Column(children: [
                      Text('${q.visits} scans  •  ${q.enquiries} enquiries',
                          style: appText(12.5, color: _inkSoft)),
                      if (error.isNotEmpty)
                        Text('Showing the saved QR. It still works.',
                            style: appText(12, color: _inkSoft)),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: BusyButton(
                                label: 'Share link',
                                icon: Icons.share_rounded,
                                onPressed: q.url.isEmpty ? null : () => _share(q))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: BusyButton(
                                label: 'Poster',
                                icon: Icons.picture_as_pdf_outlined,
                                onPressed: _poster)),
                      ]),
                    ]),
                  ]),
                ),
              ),
            ),
          );
        }),
      );
}

class _PosterSheet extends StatelessWidget {
  const _PosterSheet();

  @override
  Widget build(BuildContext context) => Column(children: [
        Text('Your poster is ready', style: appText(18, weight: FontWeight.w700)),
        const SizedBox(height: 16),
        BusyButton(
            label: 'Share',
            icon: Icons.share_rounded,
            onPressed: () => Navigator.pop(context, true)),
        const SizedBox(height: 10),
        BusyButton(
            label: 'Open to print',
            icon: Icons.print_outlined,
            onPressed: () => Navigator.pop(context, false)),
      ]);
}

// ---------------------------------------------------------------- check-in QR

class BranchesView extends StatefulWidget {
  const BranchesView({super.key});

  @override
  State<BranchesView> createState() => _BranchesViewState();
}

class _BranchesViewState extends State<BranchesView> {
  final branches = Loader(() async => Api.findList(
      await Api.get('/gym-owner/branches'), const ['branches']).map(Branch.fromJson).toList())
    ..load();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('Member check-in QR'),
        body: LoaderBody<List<Branch>>(
          loader: branches,
          isEmpty: (b) => b.isEmpty,
          empty: () => EmptyView(
              icon: Icons.store_outlined,
              title: 'No branches yet',
              subtitle: 'A check-in QR belongs to a branch of your gym.',
              onRefresh: branches.load),
          children: (list) => [
            Text('Choose a branch and keep the QR open at the reception. '
                'Members and trainers scan it to check in.',
                style: appText(13, color: AppPalette.textSecondary)),
            const SizedBox(height: 14),
            for (final b in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: LinkTile(
                    icon: Icons.qr_code_2_rounded,
                    title: b.name,
                    subtitle: b.address,
                    onTap: () => Get.toNamed(RouteName.branchQr, arguments: b)),
              ),
          ],
        ),
      );
}

class BranchQrView extends StatefulWidget {
  final Branch branch;
  const BranchQrView({super.key, required this.branch});

  @override
  State<BranchQrView> createState() => _BranchQrViewState();
}

class _BranchQrViewState extends State<BranchQrView> with WidgetsBindingObserver {
  late final c = BranchQrController(widget.branch.id)..refreshNow();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.close();
    super.dispose();
  }

  // Timers stand still while the app is in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) c.refreshNow();
  }

  @override
  Widget build(BuildContext context) => _WhitePage(
        title: 'Member check-in',
        body: Obx(() {
          final q = c.qr.data.value, error = c.qr.error.value;
          if (q == null) return error.isEmpty ? _whiteLoading : _WhiteError(error, c.refreshNow);
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                Text('Member check-in',
                    textAlign: TextAlign.center,
                    style: appText(30, weight: FontWeight.w700, color: _ink)),
                Text(q.branch.isEmpty ? widget.branch.name : q.branch,
                    textAlign: TextAlign.center, style: appText(17, color: _inkSoft)),
                const SizedBox(height: 28),
                ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380), child: SvgQr(q.svg)),
                const SizedBox(height: 28),
                Text('Open the FitDesk app and scan this code',
                    textAlign: TextAlign.center, style: appText(15, color: _ink)),
                Text('The code changes by itself',
                    textAlign: TextAlign.center, style: appText(12.5, color: _inkSoft)),
              ]),
            ),
          );
        }),
      );
}
