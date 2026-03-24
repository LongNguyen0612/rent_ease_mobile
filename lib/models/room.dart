class RoomTenant {
  final String id;
  final String phoneNumber;
  final String name;

  const RoomTenant({
    required this.id,
    required this.phoneNumber,
    required this.name,
  });

  factory RoomTenant.fromJson(Map<String, dynamic> json) {
    return RoomTenant(
      id: json['id'] as String,
      phoneNumber: json['phone_number'] as String,
      name: json['name'] as String,
    );
  }
}

class Room {
  final String id;
  final String roomNumber;
  final double roomPrice;
  final double electricPricePerUnit;
  final double waterPricePerUnit;
  final String? checkinDate;
  final List<RoomTenant> tenants;
  final String status; // 'available' or 'occupied'

  const Room({
    required this.id,
    required this.roomNumber,
    required this.roomPrice,
    this.electricPricePerUnit = 0,
    this.waterPricePerUnit = 0,
    this.checkinDate,
    this.tenants = const [],
    required this.status,
  });

  bool get isOccupied => status == 'occupied';

  static double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.parse(value.toString());
  }

  factory Room.fromJson(Map<String, dynamic> json) {
    final tenantsJson = json['tenants'] as List<dynamic>? ?? [];
    return Room(
      id: json['id'] as String,
      roomNumber: json['room_number'] as String,
      roomPrice: _toDouble(json['room_price']),
      electricPricePerUnit: _toDouble(json['electric_price_per_unit']),
      waterPricePerUnit: _toDouble(json['water_price_per_unit']),
      checkinDate: json['checkin_date'] as String?,
      tenants: tenantsJson
          .map((e) => RoomTenant.fromJson(e as Map<String, dynamic>))
          .toList(),
      status: json['status'] as String,
    );
  }
}
