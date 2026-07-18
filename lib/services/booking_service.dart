import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:logger/logger.dart';
import '../models/booking_model.dart';
import 'trip_service.dart';

class BookingService {
  final supabase = Supabase.instance.client;
  final logger = Logger();
  final _tripService = TripService();

  Future<BookingModel> createBooking({
    required String studentId,
    required String driverId,
    required String tripId,
    required int seatsBooked,
  }) async {
    try {
      final response = await supabase
          .from('bookings')
          .insert({
            'student_id': studentId,
            'driver_id': driverId,
            'trip_id': tripId,
            'seats_booked': seatsBooked,
            'status': 'pending',
            'created_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .select()
          .single();

      // Update the available seats in the trip
      await _tripService.updateAvailableSeats(tripId, seatsBooked);
      
      return BookingModel.fromJson(response);

    } catch (e) {
      logger.e('Create booking error: $e');
      rethrow;
    }
  }


  Future<List<BookingModel>> getStudentBookings(String studentId) async {
    try {
      final data = await supabase
          .from('bookings')
          .select()
          .eq('student_id', studentId)
          .order('created_at', ascending: false);

      return (data as List)
          .map((item) => BookingModel.fromJson(item))
          .toList();
    } catch (e) {
      logger.e('Get student bookings error: $e');
      return [];
    }
  }

  Future<List<BookingModel>> getDriverBookings(String driverId) async {
    try {
      final data = await supabase
          .from('bookings')
          .select()
          .eq('driver_id', driverId)
          .order('created_at', ascending: false);

      return (data as List)
          .map((item) => BookingModel.fromJson(item))
          .toList();
    } catch (e) {
      logger.e('Get driver bookings error: $e');
      return [];
    }
  }

  Future<void> updateBookingStatus(String bookingId, String status) async {
    try {
      await supabase
          .from('bookings')
          .update({
            'status': status,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', bookingId);
    } catch (e) {
      logger.e('Update booking status error: $e');
      rethrow;
    }
  }

  Future<void> cancelBooking(String bookingId) async {
    await updateBookingStatus(bookingId, 'cancelled');
  }

  Future<void> confirmBooking(String bookingId) async {
    await updateBookingStatus(bookingId, 'confirmed');
  }

  Stream<List<BookingModel>> watchDriverBookings(String driverId) async* {
    yield await getDriverBookings(driverId);
    yield* Stream.periodic(
      const Duration(seconds: 5),
      (_) => getDriverBookings(driverId),
    ).asyncExpand((future) => Stream.fromFuture(future));
  }

  Stream<List<BookingModel>> watchStudentBookings(String studentId) async* {
    yield await getStudentBookings(studentId);
    yield* Stream.periodic(
      const Duration(seconds: 5),
      (_) => getStudentBookings(studentId),
    ).asyncExpand((future) => Stream.fromFuture(future));
  }
}
