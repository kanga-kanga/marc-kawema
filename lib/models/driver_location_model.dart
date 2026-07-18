class DriverLocationModel {
  final String driverId;
  final double latitude;
  final double longitude;
  final DateTime updatedAt;

  DriverLocationModel({
    required this.driverId,
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
  });

  factory DriverLocationModel.fromJson(Map<String, dynamic> json) {
    return DriverLocationModel(
      driverId: json['driver_id'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'driver_id': driverId,
      'latitude': latitude,
      'longitude': longitude,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  DriverLocationModel copyWith({
    String? driverId,
    double? latitude,
    double? longitude,
    DateTime? updatedAt,
  }) {
    return DriverLocationModel(
      driverId: driverId ?? this.driverId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
