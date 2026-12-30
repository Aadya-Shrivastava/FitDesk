import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/Model/nutritionmodel.dart';
import 'package:gymtrainee/controller/nutritioncontroller.dart';
import 'package:gymtrainee/theme/app_palette.dart';
import 'package:gymtrainee/widgets/state_views.dart';
import 'package:gymtrainee/widgets/ui_kit.dart';

class NutritionView extends StatelessWidget {
  NutritionView({super.key});

  final NutritionController c = Get.put(NutritionController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: simpleAppBar('Diet plan'),
      body: Obx(() {
        final p = c.selected.value;
        if (!c.loaded.value) {
          return c.error.value.isEmpty
              ? const LoadingView()
              : ErrorView(message: c.error.value, onRetry: c.fetchPlans);
        }
        if (p == null) {
          return EmptyView(
            icon: Icons.restaurant_rounded,
            title: 'No diet plan yet',
            subtitle: 'Your meals will show up here once your trainer approves a plan.',
            onRefresh: c.fetchPlans,
          );
        }
        final now = DateTime.now();
        final days = p.byDay;
        return RefreshIndicator(
          color: AppPalette.secondary,
          onRefresh: c.fetchPlans,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (c.error.value.isNotEmpty) ...[
                InlineError(message: c.error.value, onRetry: c.fetchPlans),
                const SizedBox(height: 12),
              ],
              if (c.plans.length > 1) ...[
                PlanPicker(
                  labels: [
                    for (final x in c.plans) x.title ?? 'From ${fmtDate(x.startDate, pattern: 'dd MMM')}'
                  ],
                  selected: c.plans.indexOf(p),
                  onPick: (i) => c.selected.value = c.plans[i],
                ),
                const SizedBox(height: 12),
              ],
              AppCard(
                gradient: AppPalette.headerGradient,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title ?? 'My diet plan', style: appText(18, weight: FontWeight.w700)),
                    if (p.startDate != null)
                      Text('${fmtDate(p.startDate)} – ${p.endDate == null ? 'open' : fmtDate(p.endDate)}',
                          style: appText(12.5, color: AppPalette.textSecondary)),
                    if (p.notes != null) ...[
                      const SizedBox(height: 10),
                      Text(p.notes!, style: appText(13)),
                    ],
                  ],
                ),
              ),
              for (final e in days.entries) ...[
                const SizedBox(height: 20),
                SectionHeader(e.key == 'Every day' || !dayIncludes(e.key, now)
                    ? e.key
                    : '${e.key} (today)'),
                for (final m in e.value)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: _MealCard(m)),
              ],
              if (days.isEmpty) ...[
                const SizedBox(height: 20),
                Text('This plan has no meals listed. Ask your trainer for details.',
                    style: appText(13, color: AppPalette.textSecondary)),
              ],
            ],
          ),
        );
      }),
    );
  }
}

class _MealCard extends StatelessWidget {
  final Meal m;
  const _MealCard(this.m);

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBadge(Icons.restaurant_rounded, color: AppPalette.secondary, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text([m.name, if (m.time != null) fmtTime(m.time)].join('  •  '),
                      style: appText(14, weight: FontWeight.w600)),
                  if (m.details.isNotEmpty)
                    Text(m.details, style: appText(13, color: AppPalette.textSecondary)),
                  if (m.calories != null)
                    Text('${m.calories!.replaceAll(RegExp(r'\s*k?cal.*$', caseSensitive: false), '')} kcal',
                        style: appText(12, color: AppPalette.secondary)),
                ],
              ),
            ),
          ],
        ),
      );
}
