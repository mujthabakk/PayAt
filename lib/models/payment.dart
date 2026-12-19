import 'package:cloud_firestore/cloud_firestore.dart';

class Payment {
  final String id;
  final int sn;
  final String name;
  final String phone;
  final double amount;
  final String mode;
  final String note;
  final DateTime createdAt;
  final String createdBy;
  final String createdByEmail;

  const Payment({
    required this.id,
    required this.sn,
    required this.name,
    required this.phone,
    required this.amount,
    required this.mode,
    this.note = '',
    required this.createdAt,
    required this.createdBy,
    required this.createdByEmail,
  });

  Payment copyWith({
    String? id,
    int? sn,
    String? name,
    String? phone,
    double? amount,
    String? mode,
    String? note,
    DateTime? createdAt,
    String? createdBy,
    String? createdByEmail,
  }) => Payment(
    id: id ?? this.id,
    sn: sn ?? this.sn,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    amount: amount ?? this.amount,
    mode: mode ?? this.mode,
    note: note ?? this.note,
    createdAt: createdAt ?? this.createdAt,
    createdBy: createdBy ?? this.createdBy,
    createdByEmail: createdByEmail ?? this.createdByEmail,
  );

  /// Map for Firestore. createdAt is stored as a Timestamp.
  Map<String, dynamic> toFirestore() => {
    'sn': sn,
    'name': name,
    'phone': phone,
    'amount': amount,
    'mode': mode,
    'note': note,
    'createdAt': Timestamp.fromDate(createdAt),
    'createdBy': createdBy,
    'createdByEmail': createdByEmail,
  };

  factory Payment.fromFirestore(String id, Map<String, dynamic> d) => Payment(
    id: id,
    sn: (d['sn'] as num?)?.toInt() ?? 0,
    name: (d['name'] ?? '') as String,
    phone: (d['phone'] ?? '') as String,
    amount: (d['amount'] as num?)?.toDouble() ?? 0,
    mode: (d['mode'] ?? 'Cash') as String,
    note: (d['note'] ?? '') as String,
    createdAt: d['createdAt'] is Timestamp
        ? (d['createdAt'] as Timestamp).toDate()
        : DateTime.now(),
    createdBy: (d['createdBy'] ?? '') as String,
    createdByEmail: (d['createdByEmail'] ?? '') as String,
  );

  /// Plain JSON for the offline demo store.
  Map<String, dynamic> toJson() => {
    'id': id,
    'sn': sn,
    'name': name,
    'phone': phone,
    'amount': amount,
    'mode': mode,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
    'createdBy': createdBy,
    'createdByEmail': createdByEmail,
  };

  factory Payment.fromJson(Map<String, dynamic> d) => Payment(
    id: d['id'] as String,
    sn: (d['sn'] as num).toInt(),
    name: d['name'] as String,
    phone: d['phone'] as String,
    amount: (d['amount'] as num).toDouble(),
    mode: d['mode'] as String,
    note: (d['note'] ?? '') as String,
    createdAt: DateTime.parse(d['createdAt'] as String),
    createdBy: d['createdBy'] as String,
    createdByEmail: (d['createdByEmail'] ?? '') as String,
  );
}

/// Totals shown on the dashboard and in the report.
class PaymentStats {
  final double total;
  final int entries;
  final int persons;
  final double todayTotal;
  final int todayEntries;
  final double average;
  final double highest;
  final Map<String, double> byMode;
  final Map<String, int> countByMode;

  PaymentStats._({
    required this.total,
    required this.entries,
    required this.persons,
    required this.todayTotal,
    required this.todayEntries,
    required this.average,
    required this.highest,
    required this.byMode,
    required this.countByMode,
  });

  factory PaymentStats.from(List<Payment> list) {
    final now = DateTime.now();
    double total = 0, today = 0, highest = 0;
    int todayCount = 0;
    final byMode = <String, double>{};
    final countByMode = <String, int>{};
    final people = <String>{};
    for (final p in list) {
      total += p.amount;
      if (p.amount > highest) highest = p.amount;
      byMode[p.mode] = (byMode[p.mode] ?? 0) + p.amount;
      countByMode[p.mode] = (countByMode[p.mode] ?? 0) + 1;
      // A person is identified by phone number, or by name when phone is empty.
      final key = p.phone.trim().isNotEmpty
          ? p.phone.replaceAll(RegExp(r'\D'), '')
          : p.name.trim().toLowerCase();
      people.add(key);
      if (p.createdAt.year == now.year &&
          p.createdAt.month == now.month &&
          p.createdAt.day == now.day) {
        today += p.amount;
        todayCount++;
      }
    }
    return PaymentStats._(
      total: total,
      entries: list.length,
      persons: people.length,
      todayTotal: today,
      todayEntries: todayCount,
      average: list.isEmpty ? 0 : total / list.length,
      highest: highest,
      byMode: byMode,
      countByMode: countByMode,
    );
  }
}
