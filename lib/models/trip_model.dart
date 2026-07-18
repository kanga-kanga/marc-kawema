class TripModel {
  final String id;
  final String driverId;
  final String destination;
  final String startLocation;
  final int totalSeats;
  final int availableSeats;
  final double price;
  final String status; // 'pending', 'active', 'completed', 'cancelled'
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? completedAt;

  TripModel({
    required this.id,
    required this.driverId,
    required this.destination,
    required this.startLocation,
    required this.totalSeats,
    required this.availableSeats,
    required this.price,
    required this.status,
    required this.createdAt,
    this.startedAt,
    this.completedAt,
  });

  factory TripModel.fromJson(Map<String, dynamic> json) {
    return TripModel(
      id: json['id'] as String,
      driverId: json['driver_id'] as String,
      destination: json['destination'] as String,
      startLocation: json['start_location'] as String,
      totalSeats: json['total_seats'] as int,
      availableSeats: json['available_seats'] as int,
      price: (json['price'] as num).toDouble(),
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      startedAt: json['started_at'] != null ? DateTime.parse(json['started_at'] as String) : null,
      completedAt: json['completed_at'] != null ? DateTime.parse(json['completed_at'] as String) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'driver_id': driverId,
      'destination': destination,
      'start_location': startLocation,
      'total_seats': totalSeats,
      'available_seats': availableSeats,
      'price': price,
      'status': status,
      'created_at': createdAt.toIso8601String(),
      'started_at': startedAt?.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
    };
  }

  TripModel copyWith({
    String? id,
    String? driverId,
    String? destination,
    String? startLocation,
    int? totalSeats,
    int? availableSeats,
    double? price,
    String? status,
    DateTime? createdAt,
    DateTime? startedAt,
    DateTime? completedAt,
  }) {
    return TripModel(
      id: id ?? this.id,
      driverId: driverId ?? this.driverId,
      destination: destination ?? this.destination,
      startLocation: startLocation ?? this.startLocation,
      totalSeats: totalSeats ?? this.totalSeats,
      availableSeats: availableSeats ?? this.availableSeats,
      price: price ?? this.price,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  bool get isPending => status == 'pending';
  bool get isActive => status == 'active';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';
  
  double get occupancyRate => (totalSeats - availableSeats) / totalSeats;
}
