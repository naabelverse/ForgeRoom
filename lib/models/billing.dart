class PaymentEntry {
  PaymentEntry({
    required this.amount,
    required this.status,
    required this.source,
    required this.createdAt,
  });

  final String amount;
  final String status;
  final String source;
  final DateTime createdAt;

  factory PaymentEntry.fromJson(Map<String, dynamic> j) => PaymentEntry(
        amount: j['amount'].toString(),
        status: j['status'].toString(),
        source: j['source'].toString(),
        createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
      );
}

class Billing {
  Billing({
    required this.plan,
    this.quota,
    this.used,
    this.remaining,
    this.resetsAt,
    this.proUntil,
    required this.price,
    required this.paymentsEnabled,
    required this.canBuy,
    this.payments = const [],
  });

  final String plan;
  final int? quota;
  final int? used;
  final int? remaining;
  final DateTime? resetsAt;
  final DateTime? proUntil;
  final String price;
  final bool paymentsEnabled;
  final bool canBuy;
  final List<PaymentEntry> payments;

  bool get isPro => plan == 'pro';
  bool get isAdmin => plan == 'admin';
  bool get isOut => remaining == 0;

  static DateTime? _date(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toLocal();

  factory Billing.fromJson(Map<String, dynamic> j) => Billing(
        plan: j['plan'] as String,
        quota: j['quota'] as int?,
        used: j['used'] as int?,
        remaining: j['remaining'] as int?,
        resetsAt: _date(j['resetsAt']),
        proUntil: _date(j['proUntil']),
        price: j['price'].toString(),
        paymentsEnabled: j['paymentsEnabled'] == true,
        canBuy: j['canBuy'] == true,
        payments: ((j['payments'] as List?) ?? const [])
            .map((p) => PaymentEntry.fromJson(p as Map<String, dynamic>))
            .toList(),
      );
}

class QuotaExceeded implements Exception {
  QuotaExceeded(this.billing);
  final Billing billing;
  @override
  String toString() => 'Free designs used up.';
}
