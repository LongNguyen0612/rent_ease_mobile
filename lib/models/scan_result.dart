class RoomScanReading {
  final String roomNumber;
  final double? electricReading;
  final double? waterReading;
  final double confidence;

  const RoomScanReading({
    required this.roomNumber,
    required this.electricReading,
    required this.waterReading,
    required this.confidence,
  });

  factory RoomScanReading.fromJson(Map<String, dynamic> json) {
    return RoomScanReading(
      roomNumber: json['room_number']?.toString() ?? '',
      electricReading: (json['electric_reading'] as num?)?.toDouble(),
      waterReading: (json['water_reading'] as num?)?.toDouble(),
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ScanExtractResult {
  final String mode;
  final String scanImageUrl;
  final List<RoomScanReading> readings;

  const ScanExtractResult({
    required this.mode,
    required this.scanImageUrl,
    required this.readings,
  });

  factory ScanExtractResult.fromJson(Map<String, dynamic> json, String mode) {
    final list = json['readings'] as List<dynamic>? ?? [];
    return ScanExtractResult(
      mode: mode,
      scanImageUrl: json['scan_image_url']?.toString() ?? '',
      readings: list
          .map((e) => RoomScanReading.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
