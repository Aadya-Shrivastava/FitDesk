import 'package:get/get.dart';
import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/Model/nutritionmodel.dart';
import 'package:gymtrainee/Model/workoutmodel.dart';
import 'package:gymtrainee/widgets/api_client.dart';

/// "Today's workout" on the dashboard, from GET /trainee/workouts/today.
class TodayWorkoutController extends GetxController {
  final loaded = false.obs;
  final error = ''.obs;
  final exercises = <Activities>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchToday();
  }

  Future<void> fetchToday() async {
    error.value = '';
    try {
      exercises.assignAll(parse(await Api.get('/trainee/workouts/today'), DateTime.now()));
      loaded.value = true;
    } catch (e) {
      Api.report('TodayWorkout.fetchToday', e);
      if (e is ApiException && e.statusCode == 404) {
        exercises.clear(); // nothing planned for today
        loaded.value = true;
      } else {
        error.value = Api.message(e);
      }
    }
  }

  /// The answer may hold a list of plans, one plan, or just the exercises.
  static List<Activities> parse(dynamic body, DateTime today) {
    final data = asMap(body)?['data'];
    final map = asMap(data);
    final one = asMap(map?['workout']);
    final plans = one != null
        ? [one]
        : map?['activities'] is List
            ? [map!]
            : Api.findList(body, ['workouts', 'workout', 'today', 'activities']);
    final all = [
      for (final p in plans)
        if (p['activities'] is List)
          ...asList(p['activities']).map(asMap).nonNulls.map(Activities.fromJson)
        else if (p['activity_name'] != null)
          Activities.fromJson(p),
    ];
    // Whole-week plans list every day; keep only today's exercises.
    return all.where((a) => dayIncludes(a.day, today)).toList();
  }
}
