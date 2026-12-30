import 'parse_utils.dart';

/// GET /gym-owner/enquiry-qr
class EnquiryQr {
  final Map<String, dynamic> raw; // kept on the phone for use without internet
  final String gymName, url, poweredBy, svg;
  final int visits, enquiries;

  EnquiryQr.fromJson(this.raw)
      : gymName = asText(raw['gym_name']) ?? 'Our gym',
        url = asText(raw['url']) ?? '',
        poweredBy = asText(raw['powered_by']) ?? 'Apex Innovation IT Solutions',
        svg = asText(raw['svg_base64']) ?? '',
        visits = asInt(raw['visits']) ?? 0,
        enquiries = asInt(raw['enquiries']) ?? 0;
}

/// A person in one of the lists of the Today screen, or in a search.
class Person {
  final int? id;
  final String name;
  final String? phone, expiryDate, lastVisit, type;

  Person.fromJson(Map<String, dynamic> j)
      : id = asInt(j['member_id'] ?? j['user_id'] ?? j['id']),
        name = asText(j['name']) ?? 'Member',
        phone = asText(j['phone'] ?? j['phone_number']),
        expiryDate = asText(j['expiry_date'] ?? j['membership_expiry_date']),
        lastVisit = asText(j['last_visit']),
        type = asText(j['type']);
}

class Due {
  final int? feeId, memberId;
  final String name;
  final String? phone, invoice, payableFrom;
  final double balance;
  final bool upiToVerify;

  Due.fromJson(Map<String, dynamic> j)
      : feeId = asInt(j['fee_id']),
        memberId = asInt(j['member_id']),
        name = asText(j['name']) ?? 'Member',
        phone = asText(j['phone'] ?? j['phone_number']),
        invoice = asText(j['invoice_number']),
        payableFrom = asText(j['payable_from']),
        balance = asDouble(j['balance']) ?? 0,
        // A flag, or the reference that is waiting to be checked.
        upiToVerify = j['upi_to_verify'] is List || j['upi_to_verify'] is Map
            ? j['upi_to_verify'].isNotEmpty
            : asBool(j['upi_to_verify']) ?? asText(j['upi_to_verify']) != null;
}

/// GET /gym-owner/overview
class Overview {
  final double collectedToday, collectedMonth, duesTotal;
  final Map<String, double> byMethod;
  final int duesCount, active, checkins, openLeads;
  final List<Due> dues;
  final List<Person> expiring, expired, withoutFee, notComing;
  final List<Map<String, dynamic>> followUps;

  factory Overview.fromJson(Map<String, dynamic> j) {
    Map<String, dynamic> part(String key) => asMap(j[key]) ?? {};
    final money = part('collection'), dues = part('dues'), m = part('members'), l = part('leads');
    return Overview._(money, dues, m, l, _count(j['checkins_today']));
  }

  Overview._(Map<String, dynamic> money, Map<String, dynamic> due, Map<String, dynamic> m,
      Map<String, dynamic> l, this.checkins)
      : collectedToday = asDouble(money['today']) ?? 0,
        collectedMonth = asDouble(money['this_month']) ?? 0,
        byMethod = {
          for (final e in (asMap(money['today_by_method']) ?? {}).entries)
            e.key: asDouble(e.value) ?? 0,
          for (final r in asMaps(money['today_by_method']))
            asText(r['method'] ?? r['payment_method']) ?? 'other':
                asDouble(r['total'] ?? r['amount']) ?? 0,
        },
        duesTotal = asDouble(due['total']) ?? 0,
        duesCount = asInt(due['count']) ?? asList(due['list']).length,
        dues = asMaps(due['list']).map(Due.fromJson).toList(),
        active = _count(m['active']),
        expiring = _people(m['expiring_7_days']),
        expired = _people(m['expired']),
        withoutFee = _people(m['without_fee']),
        notComing = _people(m['not_coming']),
        openLeads = _count(l['open']),
        followUps = asMaps(l['follow_up_due']);

  static int _count(dynamic v) => v is List ? v.length : asInt(v) ?? 0;
  static List<Person> _people(dynamic v) => asMaps(v).map(Person.fromJson).toList();
}

/// GET /gym-owner/wallet
class Wallet {
  final bool enabled;
  final String statusText;
  final double balance, price;
  final int messagesLeft, minRecharge;
  final int? maxRecharge;

  Wallet.fromJson(Map<String, dynamic> j)
      : enabled = asBool(j['enabled']) ?? false,
        statusText = asText(j['status_text']) ?? '',
        balance = asDouble(j['balance']) ?? 0,
        price = asDouble(j['price_per_message']) ?? 0,
        messagesLeft = asInt(j['messages_left']) ?? 0,
        minRecharge = asDouble(j['min_recharge'])?.ceil() ?? 1,
        maxRecharge = asDouble(j['max_recharge'])?.floor();
}

/// One line of a wallet statement.
class WalletEntry {
  final double amount;
  final double? balance;
  final String title;
  final String? note, createdAt;

  factory WalletEntry.fromJson(Map<String, dynamic> j) {
    final amount = asDouble(j['amount']) ?? 0;
    final type = (asText(j['type'] ?? j['direction']) ?? '').toLowerCase();
    const out = {'debit', 'used', 'usage', 'message', 'charge', 'deduct', 'deduction'};
    final note = asText(j['note'] ?? j['description'] ?? j['remarks']);
    return WalletEntry._(
        amount > 0 && out.contains(type) ? -amount : amount,
        asDouble(j['balance_after'] ?? j['closing_balance'] ?? j['balance']),
        type.isEmpty ? (amount < 0 ? 'used' : 'added') : type,
        note,
        asText(j['created_at'] ?? j['date']));
  }
  const WalletEntry._(this.amount, this.balance, this.title, this.note, this.createdAt);
}

class WhatsappMessage {
  final String to, text, status;
  final String? createdAt;

  WhatsappMessage.fromJson(Map<String, dynamic> j)
      : to = asText(j['name'] ?? j['member_name'] ?? j['to'] ?? j['phone']) ?? 'Member',
        text = asText(j['message'] ?? j['body'] ?? j['template'] ?? j['type']) ?? '',
        status = (asText(j['status']) ?? '').toLowerCase(),
        createdAt = asText(j['created_at'] ?? j['sent_at']);
}

class Branch {
  final int id;
  final String name;
  final String? address;
  Branch.fromJson(Map<String, dynamic> j)
      : id = asInt(j['id']) ?? 0,
        name = asText(j['name'] ?? j['title']) ?? 'Branch',
        address = asText(j['address']);
}

/// GET /gym-owner/branches/{id}/qr
class BranchQr {
  final String svg, branch;
  final int refreshIn;
  BranchQr.fromJson(Map<String, dynamic> j)
      : svg = asText(j['svg_base64']) ?? '',
        branch = asText(j['branch'] is Map
                ? j['branch']['name'] ?? j['branch']['title']
                : j['branch']) ??
            '',
        refreshIn = (asInt(j['refresh_in']) ?? 30).clamp(5, 3600);
}
