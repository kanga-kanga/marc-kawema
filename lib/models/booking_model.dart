class BookingModel {
  final String id;
  final String studentId;
  final String tripId;
  final String driverId;
  final int seatsBooked;
  final String status; // 'pending', 'confirmed', 'cancelled', 'completed'
  final DateTime createdAt;
  final DateTime updatedAt;

  BookingModel({
    required this.id,
    required this.studentId,
    required this.tripId,
    required this.driverId,
    required this.seatsBooked,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    return BookingModel(
      id: json['id'] as String? ?? '',
      studentId: json['student_id'] as String? ?? '',
      tripId: json['trip_id'] as String? ?? '',
      driverId: json['driver_id'] as String? ?? '',
      seatsBooked: json['seats_booked'] as int? ?? 1,
      status: json['status'] as String? ?? 'pending',
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : DateTime.now(),
      updatedAt: json['updated_at'] != null ? DateTime.parse(json['updated_at'] as String) : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_id': studentId,
      'trip_id': tripId,
      'driver_id': driverId,
      'seats_booked': seatsBooked,
      'status': status,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  BookingModel copyWith({
    String? id,
    String? studentId,
    String? tripId,
    String? driverId,
    int? seatsBooked,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BookingModel(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      tripId: tripId ?? this.tripId,
      driverId: driverId ?? this.driverId,
      seatsBooked: seatsBooked ?? this.seatsBooked,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get isPending => status == 'pending';
  bool get isConfirmed => status == 'confirmed';
  bool get isCancelled => status == 'cancelled';
  bool get isCompleted => status == 'completed';
}

