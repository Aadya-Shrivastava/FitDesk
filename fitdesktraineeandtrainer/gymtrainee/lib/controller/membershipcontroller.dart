import 'package:get/get.dart';
import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/Model/membershipmodel.dart';
import 'package:gymtrainee/widgets/api_client.dart';

class MembershipController extends GetxController {
  final isLoading = false.obs;
  final error = ''.obs;
  final info = Rxn<MembershipInfo>();

  @override
  void onInit() {
    super.onInit();
    fetchMembership();
  }

  Future<void> fetchMembership() async {
    isLoading.value = true;
    error.value = '';
    try {
      final body = await Api.get('/trainee/membership');
      info.value = MembershipInfo.fromJson(asMap(asMap(body)?['data']) ?? {});
    } catch (e) {
      Api.report('Membership.fetch', e);
      error.value = Api.message(e);
    } finally {
      isLoading.value = false;
    }
  }
}
