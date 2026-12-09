class PaymentEntry {
  PaymentEntry({
    required this.amount,
    required this.status,
    required this.source,
    required this.createdAt,
    this.orderNumber = '',
  });

  final String orderNumber;
  final String amount;
  final String status;
  final String source;
  final DateTime createdAt;

  factory PaymentEntry.fromJson(Map<String, dynamic> j) => PaymentEntry(
        amount: j['amount'].toString(),
        status: j['status'].toString(),
        source: j['source'].toString(),
        createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
        orderNumber: (j['orderNumber'] ?? '').toString(),
      );
}

class Billing {
  Billing({
    required this.plan,
    this.quota,
    this.bonus = 0,
    this.used,
    this.remaining,
    this.resetsAt,
    this.proUntil,
    required this.price,
    required this.paymentsEnabled,
    required this.canBuy,
    this.payments = const [],
    this.lastOrder,
    this.lastStatus,
  });

  final String plan;
  final int? quota;

  /// Extra designs an admin gave, already included in [quota]; they end with
  /// this month or pass.
  final int bonus;
  final int? used;
  final int? remaining;
  final DateTime? resetsAt;
  final DateTime? proUntil;
  final String price;
  final bool paymentsEnabled;
  final bool canBuy;
  final List<PaymentEntry> payments;

  /// The latest FPX checkout: what the app waits on after sending the user to the bank.
  final String? lastOrder;
  final String? lastStatus;

  bool get isPro => plan == 'pro';
  bool get isAdmin => plan == 'admin';
  bool get isOut => remaining == 0;

  /// The plan's own quota, without an admin's extra designs: what the next
  /// month or pass brings.
  int? get planQuota => quota == null ? null : quota! - bonus;

  static DateTime? _date(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toLocal();

  factory Billing.fromJson(Map<String, dynamic> j) => Billing(
        plan: j['plan'] as String,
        quota: j['quota'] as int?,
        bonus: (j['bonus'] as int?) ?? 0,
        used: j['used'] as int?,
        remaining: j['remaining'] as int?,
        // The free month resets at midnight KL (UTC+8). Keep that wall-clock
        // date (as a UTC DateTime) so every time zone shows "1 Jan".
        resetsAt: j['resetsAt'] == null
            ? null
            : DateTime.parse(j['resetsAt'] as String).toUtc().add(const Duration(hours: 8)),
        proUntil: _date(j['proUntil']),
        price: j['price'].toString(),
        paymentsEnabled: j['paymentsEnabled'] == true,
        canBuy: j['canBuy'] == true,
        payments: ((j['payments'] as List?) ?? const [])
            .map((p) => PaymentEntry.fromJson(p as Map<String, dynamic>))
            .toList(),
        lastOrder: (j['lastPayment'] as Map?)?['orderNumber'] as String?,
        lastStatus: (j['lastPayment'] as Map?)?['status'] as String?,
      );
}

class QuotaExceeded implements Exception {
  QuotaExceeded(this.billing);
  final Billing billing;
  @override
  String toString() => 'Free designs used up.';
}
