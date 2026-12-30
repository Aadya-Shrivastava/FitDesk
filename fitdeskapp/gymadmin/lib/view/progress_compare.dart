import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gymadmin/Model/progressmodel.dart';
import 'package:gymadmin/controller/progresscontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/photo_tools.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// Before / after of the same pose with a handle to slide between them.
class ProgressCompareView extends StatefulWidget {
  final ProgressController c;
  const ProgressCompareView({super.key, required this.c});

  @override
  State<ProgressCompareView> createState() => _ProgressCompareViewState();
}

class _ProgressCompareViewState extends State<ProgressCompareView> {
  ProgressController get c => widget.c;
  String? _pose;
  int? _beforeId, _afterId;
  double _split = 0.5;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('Before and after'),
        body: Obx(() {
          final d = c.data.value;
          if (d == null) {
            return c.error.value.isEmpty
                ? const LoadingView()
                : ErrorView(message: c.error.value, onRetry: c.fetchProgress);
          }
          // Only poses that were photographed at least twice.
          final byPose = <String, List<ProgressPhoto>>{};
          for (final p in d.photos.reversed) {
            byPose.putIfAbsent(p.pose, () => []).add(p); // oldest first
          }
          byPose.removeWhere((_, list) => list.length < 2);
          if (byPose.isEmpty) {
            return EmptyView(
              icon: Icons.compare_rounded,
              title: 'Nothing to compare yet',
              subtitle: 'Add two photos of the same pose on different days.',
              onRefresh: c.fetchProgress,
            );
          }
          final pose = byPose.containsKey(_pose) ? _pose! : byPose.keys.first;
          final photos = byPose[pose]!;
          final before = photos.firstWhereOrNull((p) => p.id == _beforeId) ?? photos.first;
          final after = photos.firstWhereOrNull((p) => p.id == _afterId) ?? photos.last;

          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    for (final p in byPose.keys)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(p.capitalizeFirst!, style: chipText(p == pose)),
                          selected: p == pose,
                          showCheckmark: false,
                          selectedColor: AppPalette.primary,
                          backgroundColor: AppPalette.surface,
                          side: BorderSide(color: AppPalette.border),
                          onSelected: (_) => setState(() => _pose = p),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(child: _slider(before, after)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: _picker('Before', photos, before,
                            (id) => setState(() => _beforeId = id))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _picker(
                            'After', photos, after, (id) => setState(() => _afterId = id))),
                  ],
                ),
              ],
            ),
          );
        }),
      );

  Widget _slider(ProgressPhoto before, ProgressPhoto after) => LayoutBuilder(
        builder: (_, box) {
          final x = box.maxWidth * _split;
          return Semantics(
            label: 'Before and after photo, drag to compare',
            child: GestureDetector(
              onHorizontalDragUpdate: (d) => setState(
                  () => _split = (_split + d.delta.dx / box.maxWidth).clamp(0.0, 1.0)),
              onTapDown: (d) =>
                  setState(() => _split = (d.localPosition.dx / box.maxWidth).clamp(0.0, 1.0)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PrivatePhoto(after.url, key: ValueKey('a${after.id}')),
                    ClipRect(
                      clipper: _LeftPart(x),
                      child: PrivatePhoto(before.url, key: ValueKey('b${before.id}')),
                    ),
                    Positioned(
                        left: x - 1.5, top: 0, bottom: 0, width: 3, child: Container(color: Colors.white)),
                    Positioned(
                      left: x - 20,
                      top: box.maxHeight / 2 - 20,
                      child: const CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.white,
                        child: Icon(Icons.compare_arrows_rounded, color: AppPalette.primary),
                      ),
                    ),
                    const Positioned(left: 10, top: 10, child: _Tag('Before')),
                    const Positioned(right: 10, top: 10, child: _Tag('After')),
                  ],
                ),
              ),
            ),
          );
        },
      );

  Widget _picker(String label, List<ProgressPhoto> photos, ProgressPhoto value,
          ValueChanged<int?> onChanged) =>
      InputDecorator(
        decoration: InputDecoration(
            labelText: label, contentPadding: const EdgeInsets.symmetric(horizontal: 12)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            isExpanded: true,
            value: value.id,
            dropdownColor: AppPalette.surface,
            onChanged: onChanged,
            items: [
              for (final p in photos)
                DropdownMenuItem(
                    value: p.id, child: Text(fmtDate(p.takenOn), style: appText(13))),
            ],
          ),
        ),
      );
}

class _LeftPart extends CustomClipper<Rect> {
  final double width;
  const _LeftPart(this.width);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, width, size.height);

  @override
  bool shouldReclip(_LeftPart old) => old.width != width;
}

class _Tag extends StatelessWidget {
  final String text;
  const _Tag(this.text);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: appText(11.5, weight: FontWeight.w600, color: Colors.white)),
      );
}
