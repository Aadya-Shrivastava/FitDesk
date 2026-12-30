import 'package:get/get.dart';
import 'package:gymtrainee/Model/nutritionmodel.dart';
import 'package:gymtrainee/widgets/api_client.dart';

class NutritionController extends GetxController {
  final isLoading = false.obs;
  final loaded = false.obs;
  final error = ''.obs;
  final plans = <NutritionPlan>[].obs;
  final selected = Rxn<NutritionPlan>();

  @override
  void onInit() {
    super.onInit();
    fetchPlans();
  }

  /// Today's meals from every plan that is running now.
  List<Meal> get todaysMeals {
    final now = DateTime.now();
    return [for (final p in plans.where((p) => p.isCurrent(now))) ...p.mealsOn(now)];
  }

  Future<void> fetchPlans() async {
    isLoading.value = true;
    error.value = '';
    try {
      final body = await Api.get('/trainee/nutrition-schedules');
      final list = Api.findList(
              body, ['nutrition_schedules', 'nutritionSchedules', 'schedules', 'nutrition'])
          .map(NutritionPlan.fromJson)
          .toList();
      final now = DateTime.now();
      plans.assignAll(list);
      selected.value = list.firstWhereOrNull((p) => p.id == selected.value?.id) ??
          list.firstWhereOrNull((p) => p.isCurrent(now)) ??
          list.firstOrNull;
      loaded.value = true;
    } catch (e) {
      Api.report('Nutrition.fetch', e);
      error.value = Api.message(e);
    } finally {
      isLoading.value = false;
    }
  }
}
