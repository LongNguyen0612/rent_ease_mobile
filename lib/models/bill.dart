class Bill {
  final String id;
  final String roomId;
  final String? tenantId;
  final String billingMonth;
  final double roomPrice;
  final double electricOld;
  final double electricNew;
  final double electricUsed;
  final double electricUnitPrice;
  final double electricTotal;
  final double waterOld;
  final double waterNew;
  final double waterUsed;
  final double waterUnitPrice;
  final double waterTotal;
  final double totalAmount;
  final String status; // UNPAID, PENDING_PAYMENT, PAID
  final String? expiresAt;
  final String? paymentConfirmedAt;
  final String createdAt;
  final String updatedAt;
  final String? roomNumber;
  final String? tenantName;

  const Bill({
    required this.id,
    required this.roomId,
    this.tenantId,
    required this.billingMonth,
    required this.roomPrice,
    required this.electricOld,
    required this.electricNew,
    required this.electricUsed,
    required this.electricUnitPrice,
    required this.electricTotal,
    required this.waterOld,
    required this.waterNew,
    required this.waterUsed,
    required this.waterUnitPrice,
    required this.waterTotal,
    required this.totalAmount,
    required this.status,
    this.expiresAt,
    this.paymentConfirmedAt,
    required this.createdAt,
    required this.updatedAt,
    this.roomNumber,
    this.tenantName,
  });

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.parse(value.toString());
  }

  factory Bill.fromJson(Map<String, dynamic> json) {
    return Bill(
      id: json['id'] as String,
      roomId: json['room_id'] as String,
      tenantId: json['tenant_id'] as String?,
      billingMonth: json['billing_month'] as String,
      roomPrice: _toDouble(json['room_price']),
      electricOld: _toDouble(json['electric_old']),
      electricNew: _toDouble(json['electric_new']),
      electricUsed: _toDouble(json['electric_used']),
      electricUnitPrice: _toDouble(json['electric_unit_price']),
      electricTotal: _toDouble(json['electric_total']),
      waterOld: _toDouble(json['water_old']),
      waterNew: _toDouble(json['water_new']),
      waterUsed: _toDouble(json['water_used']),
      waterUnitPrice: _toDouble(json['water_unit_price']),
      waterTotal: _toDouble(json['water_total']),
      totalAmount: _toDouble(json['total_amount']),
      status: json['status'] as String,
      expiresAt: json['expires_at'] as String?,
      paymentConfirmedAt: json['payment_confirmed_at'] as String?,
      createdAt: json['created_at'] as String,
      updatedAt: json['updated_at'] as String,
      roomNumber: json['room_number'] as String?,
      tenantName: json['tenant_name'] as String?,
    );
  }
}
