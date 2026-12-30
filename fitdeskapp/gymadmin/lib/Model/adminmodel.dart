import 'parse_utils.dart';

/// One gym in GET /admin/whatsapp/gyms
class GymWallet {
  final int id;
  final String name;
  final String? email, phone;
  final bool enabled, waiting;
  final double balance, recharged, used;

  GymWallet.fromJson(Map<String, dynamic> j)
      : id = asInt(j['gym_id'] ?? j['id']) ?? 0,
        name = asText(j['name']) ?? 'Gym',
        email = asText(j['email']),
        phone = asText(j['phone']),
        enabled = asBool(j['enabled']) ?? false,
        waiting = asBool(j['waiting']) ?? false,
        balance = asDouble(j['balance']) ?? 0,
        recharged = asDouble(j['recharged']) ?? 0,
        used = asDouble(j['used']) ?? 0;

  /// Gyms that paid but are still off come first.
  static List<GymWallet> sorted(Iterable<GymWallet> gyms) => [
        ...gyms.where((g) => g.waiting),
        ...gyms.where((g) => !g.waiting),
      ];
}

/// GET /admin/whatsapp/settings. The token itself is never returned.
class WhatsappSettings {
  final String phoneNumberId, language;
  final bool tokenSaved, ready;
  final double price, minRecharge;

  WhatsappSettings.fromJson(Map<String, dynamic> j)
      : phoneNumberId = asText(j['phone_number_id']) ?? '',
        language = asText(j['language']) ?? 'en',
        tokenSaved = asBool(j['token_saved']) ?? false,
        ready = asBool(j['ready']) ?? false,
        price = asDouble(j['price_per_message']) ?? 0,
        minRecharge = asDouble(j['min_recharge']) ?? 0;
}
