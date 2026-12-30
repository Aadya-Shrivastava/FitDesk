import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:gymadmin/Model/memberplanmodel.dart';
import 'package:gymadmin/theme/app_palette.dart';

/// Small shared building blocks for the newer screens.

TextStyle appText(double size,
        {FontWeight weight = FontWeight.w400, Color? color}) =>
    GoogleFonts.poppins(
        fontSize: size, fontWeight: weight, color: color ?? AppPalette.textPrimary);

/// Text of a choice chip: the selected one is filled with purple.
TextStyle chipText(bool selected) => appText(12.5,
    weight: FontWeight.w500, color: selected ? AppPalette.onPrimary : AppPalette.textPrimary);

AppBar simpleAppBar(String title, {List<Widget>? actions}) => AppBar(
      title: Text(title, style: appText(18, weight: FontWeight.w600)),
      centerTitle: false,
      backgroundColor: AppPalette.isDark ? AppPalette.background : AppPalette.bar,
      foregroundColor: AppPalette.textPrimary,
      elevation: 0,
      flexibleSpace: AppPalette.isDark
          ? Container(decoration: BoxDecoration(gradient: AppPalette.headerGradient))
          : null,
      actions: actions,
    );

class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: gradient == null ? AppPalette.surface : null,
          gradient: gradient,
          borderRadius: radius,
          border: Border.all(color: AppPalette.border),
          boxShadow: AppPalette.cardShadow,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          splashColor: AppPalette.secondary.withValues(alpha: 0.12),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: appText(16, weight: FontWeight.w600))),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(action!,
                  style: appText(12.5,
                      weight: FontWeight.w600, color: AppPalette.secondary)),
            ),
        ],
      ),
    );
  }
}

class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconBadge(this.icon, {super.key, required this.color, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}

/// Full-width main button. Shows progress and ignores further taps while the
/// future returned by [onPressed] is running, or while [busy] is true.
class BusyButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final dynamic Function()? onPressed;
  final bool busy;
  const BusyButton(
      {super.key, required this.label, required this.onPressed, this.icon, this.busy = false});

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _running = false;

  Future<void> _run() async {
    final result = widget.onPressed!();
    if (result is! Future) return;
    setState(() => _running = true);
    try {
      await result;
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _running || widget.busy;
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: busy || widget.onPressed == null ? null : _run,
        style: ElevatedButton.styleFrom(
          elevation: 0,
          disabledBackgroundColor: AppPalette.primary.withValues(alpha: 0.45),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.onPrimary),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 19),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appText(14.5, weight: FontWeight.w600, color: AppPalette.onPrimary)),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Chips to switch between several plans.
class PlanPicker extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onPick;
  const PlanPicker(
      {super.key, required this.labels, required this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final (i, label) in labels.indexed)
            ChoiceChip(
              label: Text(label, style: chipText(i == selected)),
              selected: i == selected,
              showCheckmark: false,
              selectedColor: AppPalette.primary,
              backgroundColor: AppPalette.surface,
              side: BorderSide(color: AppPalette.border),
              onSelected: (_) => onPick(i),
            ),
        ],
      );
}

/// Slim error row for a part of a screen that still has other content.
class InlineError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const InlineError({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: AppPalette.error, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: appText(12, color: AppPalette.textSecondary))),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// Green = active, amber = ending soon or frozen, red = expired or none.
Color membershipColor(MembershipInfo m) => m.isExpired || m.isNone
    ? AppPalette.error
    : m.endsSoon || m.isFrozen
        ? AppPalette.warning
        : AppPalette.success;

/// Circle avatar from a network photo, falling back to initials.
class UserAvatar extends StatelessWidget {
  final String url;
  final String initials;
  final double size;
  const UserAvatar({super.key, required this.url, required this.initials, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: AppPalette.accent,
      alignment: Alignment.center,
      child: Text(initials,
          style: appText(size * 0.38, weight: FontWeight.w700, color: AppPalette.onPrimary)),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppPalette.secondary.withValues(alpha: 0.6), width: 1.5),
      ),
      child: ClipOval(
        child: url.isEmpty
            ? fallback
            : Image.network(url,
                fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

// ---------------- formatting ----------------

String fmtDate(String? raw, {String pattern = 'dd MMM yyyy'}) {
  final d = DateTime.tryParse(raw ?? '');
  if (d == null) return (raw == null || raw.trim().isEmpty) ? '-' : raw;
  return DateFormat(pattern).format(d.toLocal());
}

String fmtMoney(num v) {
  final f = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: v % 1 == 0 ? 0 : 2);
  return f.format(v);
}

String timeAgo(String? raw) {
  final d = DateTime.tryParse(raw ?? '')?.toLocal();
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return DateFormat('dd MMM').format(d);
}

/// "07:05:00" / "07:05" -> "07:05 AM"
String fmtTime(String? raw) {
  final v = (raw ?? '').trim();
  if (v.isEmpty) return '-';
  final parts = v.split(':');
  final h = int.tryParse(parts[0]);
  final m = parts.length > 1 ? int.tryParse(parts[1]) : 0;
  if (h == null || m == null) return v;
  return DateFormat('hh:mm a').format(DateTime(2000, 1, 1, h, m));
}
