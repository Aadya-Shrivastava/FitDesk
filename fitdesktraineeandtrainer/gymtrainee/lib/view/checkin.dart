import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/controller/checkincontroller.dart';
import 'package:gymtrainee/theme/app_palette.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';
import 'package:gymtrainee/widgets/ui_kit.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Full-screen scanner for the check-in QR at the gym.
class CheckInView extends StatefulWidget {
  const CheckInView({super.key});

  @override
  State<CheckInView> createState() => _CheckInViewState();
}

class _CheckInViewState extends State<CheckInView> {
  final CheckInController c = Get.find<CheckInController>();
  final _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final text = capture.barcodes.map((b) => b.rawValue).nonNulls.firstOrNull;
    if (text == null || !c.isScanning) return;
    final sent = c.onScan(text);
    await _camera.stop(); // one scan, one request
    await sent;
  }

  void _scanAgain() {
    c.scanAgain();
    _camera.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: Text('Scan to check in',
            style: appText(18, weight: FontWeight.w600, color: Colors.white)),
        actions: [
          IconButton(
            tooltip: 'Attendance history',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => Get.toNamed(RouteName.viewattendance),
          ),
          ValueListenableBuilder(
            valueListenable: _camera,
            builder: (_, state, _) {
              final on = state.torchState == TorchState.on;
              final usable = state.isRunning && state.torchState != TorchState.unavailable;
              return IconButton(
                tooltip: on ? 'Turn torch off' : 'Turn torch on',
                icon: Icon(on ? Icons.flash_on_rounded : Icons.flash_off_rounded),
                onPressed: usable ? _camera.toggleTorch : null,
              );
            },
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _camera,
            onDetect: _onDetect,
            errorBuilder: (_, error) => _CameraError(
              denied: error.errorCode == MobileScannerErrorCode.permissionDenied,
              onRetry: _camera.start,
            ),
          ),
          Obx(() {
            final problem = c.problem.value;
            if (c.sending.value) return const _Busy();
            if (problem != null) {
              return CheckInProblemCard(problem: problem, c: c, onScanAgain: _scanAgain);
            }
            return const _Frame();
          }),
        ],
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame();

  @override
  Widget build(BuildContext context) {
    // Ignores touches so the camera error's buttons underneath stay usable.
    return IgnorePointer(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white, width: 3),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text('Point the camera at the check-in QR',
                style: appText(13, color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _Busy extends StatelessWidget {
  const _Busy();

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.black87,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: Colors.white),
            const SizedBox(height: 18),
            Text('Checking you in...', style: appText(14, color: Colors.white)),
          ],
        ),
      );
}

class CheckInProblemCard extends StatelessWidget {
  final CheckInProblem problem;
  final CheckInController c;
  final VoidCallback onScanAgain;
  const CheckInProblemCard(
      {super.key, required this.problem, required this.c, required this.onScanAgain});

  @override
  Widget build(BuildContext context) {
    final (label, action) = switch (problem.fix) {
      CheckInFix.scanAgain => ('Scan again', onScanAgain),
      CheckInFix.retry => ('Try again', c.retry),
      CheckInFix.allowLocation => ('Allow location', c.allowLocation),
      CheckInFix.renew => ('View fees', () => Get.toNamed(RouteName.viewfees)),
      CheckInFix.none => ('Close', () => Get.back()),
    };
    return ColoredBox(
      color: Colors.black87,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AppCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconBadge(Icons.error_outline_rounded, color: AppPalette.warning, size: 60),
                const SizedBox(height: 16),
                Text(problem.title,
                    textAlign: TextAlign.center, style: appText(18, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(problem.message,
                    textAlign: TextAlign.center,
                    style: appText(13.5, color: AppPalette.textSecondary)),
                if (problem.fix == CheckInFix.none) ...[
                  const SizedBox(height: 8),
                  Text('Contact your gym', style: appText(13, weight: FontWeight.w600)),
                ],
                const SizedBox(height: 20),
                BusyButton(label: label, onPressed: action),
                if (problem.fix != CheckInFix.scanAgain && problem.fix != CheckInFix.none)
                  TextButton(onPressed: onScanAgain, child: const Text('Scan again')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  final bool denied;
  final Future<void> Function() onRetry;
  const _CameraError({required this.denied, required this.onRetry});

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.black,
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(denied ? 'Camera access is off' : 'The camera could not start',
                  style: appText(17, weight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 8),
              Text(
                denied
                    ? 'Allow the camera for FitDesk in your phone settings to scan the QR.'
                    : 'Close other apps that use the camera and try again.',
                textAlign: TextAlign.center,
                style: appText(13, color: Colors.white70),
              ),
              const SizedBox(height: 18),
              if (denied) ...[
                const BusyButton(label: 'Open settings', onPressed: Geolocator.openAppSettings),
                const SizedBox(height: 8),
              ],
              TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: const Text('Try again')),
              const SizedBox(height: 40),
            ],
          ),
        ),
      );
}
