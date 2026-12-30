import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/Model/progressmodel.dart';
import 'package:gymtrainee/controller/progresscontroller.dart';
import 'package:gymtrainee/theme/app_palette.dart';
import 'package:gymtrainee/widgets/photo_tools.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';
import 'package:gymtrainee/widgets/state_views.dart';
import 'package:gymtrainee/widgets/ui_kit.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

class ProgressView extends StatelessWidget {
  ProgressView({super.key});

  final ProgressController c = Get.put(ProgressController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: simpleAppBar('My progress'),
      body: Obx(() {
        final d = c.data.value;
        if (d == null) {
          return c.error.value.isEmpty
              ? const LoadingView()
              : ErrorView(message: c.error.value, onRetry: c.fetchProgress);
        }
        final type = c.selectedType.value;
        return RefreshIndicator(
          color: AppPalette.secondary,
          onRefresh: c.fetchProgress,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (c.error.value.isNotEmpty) ...[
                InlineError(message: c.error.value, onRetry: c.fetchProgress),
                const SizedBox(height: 12),
              ],
              if (d.series.isEmpty)
                const _Hint(
                    icon: Icons.show_chart_rounded,
                    title: 'No measurements yet',
                    text: 'Add your weight or waist to see how you change over time.')
              else ...[
                _TypePicker(types: d.types, selected: type, onPick: (t) => c.selectedType.value = t),
                const SizedBox(height: 12),
                MeasurementCard(data: d, type: type),
              ],
              const SizedBox(height: 12),
              BusyButton(
                label: 'Add values',
                icon: Icons.add_rounded,
                onPressed: () { _sheet(context, _AddValuesSheet(c: c)); },
              ),
              const SizedBox(height: 26),
              SectionHeader('Photos',
                  action: d.photos.length > 1 ? 'Compare' : null,
                  onAction: () => Get.toNamed(RouteName.progressCompare)),
              if (d.photos.isEmpty)
                const _Hint(
                    icon: Icons.photo_camera_outlined,
                    title: 'No photos yet',
                    text: 'Add one now and compare it later. Your photos are private.')
              else
                _PhotoGrid(c: c, photos: d.photos),
              const SizedBox(height: 12),
              BusyButton(
                label: 'Add photo',
                icon: Icons.add_a_photo_outlined,
                onPressed: () { _sheet(context, _AddPhotoSheet(c: c)); },
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      }),
    );
  }

  static void _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppPalette.surface,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (context) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
          child: SingleChildScrollView(child: child),
        ),
      );
}

class _Hint extends StatelessWidget {
  final IconData icon;
  final String title, text;
  const _Hint({required this.icon, required this.title, required this.text});

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
        child: Column(
          children: [
            Icon(icon, color: AppPalette.secondary, size: 36),
            const SizedBox(height: 10),
            Text(title, style: appText(15, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: Text(text,
                  textAlign: TextAlign.center,
                  style: appText(12.5, color: AppPalette.textSecondary)),
            ),
          ],
        ),
      );
}

class _TypePicker extends StatelessWidget {
  final List<String> types;
  final String selected;
  final ValueChanged<String> onPick;
  const _TypePicker({required this.types, required this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final t in types)
            ChoiceChip(
              label: Text(t, style: chipText(t == selected)),
              selected: t == selected,
              onSelected: (_) => onPick(t),
              showCheckmark: false,
              selectedColor: AppPalette.primary,
              backgroundColor: AppPalette.surface,
              side: BorderSide(color: AppPalette.border),
            ),
        ],
      );
}

/// Latest value, change since the start, BMI and the line chart.
class MeasurementCard extends StatelessWidget {
  final ProgressData data;
  final String type;
  const MeasurementCard({super.key, required this.data, required this.type});

  @override
  Widget build(BuildContext context) {
    final points = data.series[type] ?? const <ProgressPoint>[];
    if (points.isEmpty) return const SizedBox.shrink();
    final change = data.changeOf(type);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: _stat(type, withUnit(type, points.last.value),
                    DateFormat('dd MMM yyyy').format(points.last.date), big: true),
              ),
              if (change != null)
                Expanded(
                  flex: 2,
                  // Losing or gaining can both be the goal, so no red or green.
                  child: _stat('Since start',
                      '${change > 0 ? '+' : ''}${withUnit(type, change)}', null),
                ),
              if (data.bmi != null)
                Expanded(flex: 1, child: _stat('BMI', data.bmi!.toStringAsFixed(1), null)),
            ],
          ),
          if (points.length > 1) ...[
            const SizedBox(height: 20),
            SizedBox(height: 210, child: _Chart(type: type, points: points)),
          ] else ...[
            const SizedBox(height: 10),
            Text('Add another value to see a graph.',
                style: appText(12, color: AppPalette.textSecondary)),
          ],
        ],
      ),
    );
  }

  Widget _stat(String label, String value, String? sub, {bool big = false}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: appText(11.5, color: AppPalette.textSecondary)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: appText(big ? 26 : 16, weight: FontWeight.w700)),
          ),
          if (sub != null) Text(sub, style: appText(11, color: AppPalette.textSecondary)),
        ],
      );
}

class _Chart extends StatelessWidget {
  final String type;
  final List<ProgressPoint> points;
  const _Chart({required this.type, required this.points});

  @override
  Widget build(BuildContext context) {
    final start = points.first.date;
    double x(ProgressPoint p) => p.date.difference(start).inHours / 24;
    final values = points.map((p) => p.value);
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    final pad = high == low ? 1.0 : (high - low) * 0.15;
    final minY = low - pad, maxY = high + pad;
    final lastX = x(points.last);
    final sameYear = start.year == points.last.date.year;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: lastX,
        minY: minY,
        maxY: maxY,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: (maxY - minY) / 4,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: AppPalette.border, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 42,
              interval: (maxY - minY) / 4,
              minIncluded: false, // the edges would sit on top of the next label
              maxIncluded: false,
              getTitlesWidget: (v, _) =>
                  Text(v.toStringAsFixed(1), style: appText(10, color: AppPalette.textSecondary)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: lastX, // first and last date only
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                fitInside: SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
                child: Text(
                    DateFormat(sameYear ? 'dd MMM' : 'dd MMM yy')
                        .format(start.add(Duration(hours: (v * 24).round()))),
                    style: appText(10, color: AppPalette.textSecondary)),
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => AppPalette.accent,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${withUnit(type, s.y)}\n',
                  appText(13, weight: FontWeight.w700, color: AppPalette.onPrimary),
                  children: [
                    TextSpan(
                        text: DateFormat('dd MMM yyyy').format(points[s.spotIndex].date),
                        style: appText(11, color: AppPalette.onPrimary)),
                  ],
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [for (final p in points) FlSpot(x(p), p.value)],
            color: AppPalette.secondary,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: points.length <= 20,
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                  radius: 4,
                  color: AppPalette.secondary,
                  strokeWidth: 2,
                  strokeColor: AppPalette.surface),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 350),
    );
  }
}

// ---------------------------------------------------------------- adding values

class _DateTile extends StatelessWidget {
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  const _DateTile({required this.date, required this.onChanged});

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.event_rounded, color: AppPalette.secondary),
        title: Text(DateFormat('dd MMM yyyy').format(date), style: appText(14)),
        trailing: Text('Change', style: appText(12.5, color: AppPalette.secondary)),
        onTap: () async {
          final now = DateTime.now();
          final d = await showDatePicker(
              context: context,
              initialDate: date,
              firstDate: DateTime(now.year - 10),
              lastDate: now);
          if (d != null) onChanged(d);
        },
      );
}

class _AddValuesSheet extends StatefulWidget {
  final ProgressController c;
  const _AddValuesSheet({required this.c});

  @override
  State<_AddValuesSheet> createState() => _AddValuesSheetState();
}

class _AddValuesSheetState extends State<_AddValuesSheet> {
  final _form = GlobalKey<FormState>();
  final _fields = {for (final t in measurementTypes.keys) t: TextEditingController()};
  DateTime _date = DateTime.now();
  String? _error;

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    final values = {
      for (final e in _fields.entries)
        if (e.value.text.trim().isNotEmpty) e.key: double.parse(e.value.text.trim()),
    };
    if (values.isEmpty) {
      setState(() => _error = 'Enter at least one value.');
      return;
    }
    final problem = await widget.c.addValues(_date, values);
    if (!mounted) return;
    if (problem == null) {
      Navigator.pop(context);
    } else {
      setState(() => _error = problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Add values', style: appText(18, weight: FontWeight.w700)),
          Text('Fill in only what you measured.',
              style: appText(12.5, color: AppPalette.textSecondary)),
          _DateTile(date: _date, onChanged: (d) => setState(() => _date = d)),
          const SizedBox(height: 6),
          for (final e in measurementTypes.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextFormField(
                controller: _fields[e.key],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}\.?\d{0,2}'))],
                decoration: InputDecoration(
                    labelText: e.key,
                    suffixText: e.value.$1,
                    fillColor: AppPalette.background),
                validator: (raw) {
                  final text = (raw ?? '').trim();
                  if (text.isEmpty) return null;
                  final v = double.tryParse(text);
                  if (v == null || v <= 0 || v > e.value.$2) {
                    return 'Enter a value up to ${fmtValue(e.value.$2)}';
                  }
                  return null;
                },
              ),
            ),
          if (_error != null) _ErrorText(_error!),
          BusyButton(label: 'Save', onPressed: _save),
        ],
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  final String text;
  const _ErrorText(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(text, style: appText(12.5, color: AppPalette.error)),
      );
}

// ---------------------------------------------------------------- photos

class _AddPhotoSheet extends StatefulWidget {
  final ProgressController c;
  const _AddPhotoSheet({required this.c});

  @override
  State<_AddPhotoSheet> createState() => _AddPhotoSheetState();
}

class _AddPhotoSheetState extends State<_AddPhotoSheet> {
  DateTime _date = DateTime.now();
  String _pose = 'front';
  Uint8List? _photo;
  String? _error;

  Future<void> _pick(ImageSource source) async {
    setState(() => _error = null);
    try {
      // The phone scales it down first; preparePhoto() enforces the 6 MB limit.
      final file = await ImagePicker().pickImage(
          source: source, maxWidth: 2048, maxHeight: 2048, imageQuality: 85, requestFullMetadata: false);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => _photo = bytes);
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.code.contains('denied')
          ? 'Allow the ${source == ImageSource.camera ? 'camera' : 'photo library'} for FitDesk in your phone settings.'
          : 'The picture could not be opened. Please try again.');
    }
  }

  Future<void> _upload() async {
    setState(() => _error = null);
    final problem = await widget.c.addPhoto(_photo!, _date, _pose);
    if (!mounted) return;
    if (problem == null) {
      Navigator.pop(context);
    } else {
      setState(() => _error = problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Add photo', style: appText(18, weight: FontWeight.w700)),
        _DateTile(date: _date, onChanged: (d) => setState(() => _date = d)),
        Wrap(
          spacing: 8,
          children: [
            for (final p in const ['front', 'side', 'back'])
              ChoiceChip(
                label: Text(p.capitalizeFirst!, style: chipText(p == _pose)),
                selected: p == _pose,
                showCheckmark: false,
                selectedColor: AppPalette.primary,
                backgroundColor: AppPalette.background,
                side: BorderSide(color: AppPalette.border),
                onSelected: (_) => setState(() => _pose = p),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (photo != null) ...[
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(photo, height: 260, cacheHeight: 780, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pick(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Camera'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Gallery'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_error != null) _ErrorText(_error!),
        BusyButton(label: 'Upload', onPressed: photo == null ? null : _upload),
      ],
    );
  }
}

String photoLabel(ProgressPhoto p) =>
    '${p.pose.capitalizeFirst} • ${fmtDate(p.takenOn, pattern: 'dd MMM yy')}';

class _PhotoGrid extends StatelessWidget {
  final ProgressController c;
  final List<ProgressPhoto> photos;
  const _PhotoGrid({required this.c, required this.photos});

  @override
  Widget build(BuildContext context) => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 180, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.72),
        itemCount: photos.length,
        itemBuilder: (_, i) {
          final p = photos[i];
          return GestureDetector(
            onTap: () => Get.to(() => _PhotoPage(c: c, photo: p)),
            child: Column(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox.expand(child: PrivatePhoto(p.url, cacheWidth: 500)),
                  ),
                ),
                const SizedBox(height: 4),
                Text(photoLabel(p),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: appText(11, color: AppPalette.textSecondary)),
              ],
            ),
          );
        },
      );
}

class _PhotoPage extends StatefulWidget {
  final ProgressController c;
  final ProgressPhoto photo;
  const _PhotoPage({required this.c, required this.photo});

  @override
  State<_PhotoPage> createState() => _PhotoPageState();
}

class _PhotoPageState extends State<_PhotoPage> {
  bool _deleting = false;

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppPalette.surface,
        title: const Text('Delete this photo?'),
        content: const Text('It will be removed for good.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppPalette.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _deleting = true);
    final problem = await widget.c.deletePhoto(widget.photo);
    if (!mounted) return;
    if (problem == null) {
      Navigator.pop(context);
    } else {
      setState(() => _deleting = false);
      Get.snackbar('Could not delete', problem, snackPosition: SnackPosition.BOTTOM);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar(photoLabel(widget.photo), actions: [
          IconButton(
            tooltip: 'Delete photo',
            onPressed: _deleting ? null : _delete,
            icon: _deleting
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.textPrimary))
                : const Icon(Icons.delete_outline_rounded),
          ),
        ]),
        body: InteractiveViewer(
            child: SizedBox.expand(child: PrivatePhoto(widget.photo.url, fit: BoxFit.contain))),
      );
}
