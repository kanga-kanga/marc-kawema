import 'package:flutter/material.dart';
import '../models/booking_model.dart';
import '../services/booking_service.dart';

class BookingProvider extends ChangeNotifier {
  final BookingService _bookingService = BookingService();

  List<BookingModel> _bookings = [];
  bool _isLoading = false;
  String? _error;

  List<BookingModel> get bookings => _bookings;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<bool> createBooking({
    required String studentId,
    required String driverId,
    required String tripId,
    required int seatsBooked,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final booking = await _bookingService.createBooking(
        studentId: studentId,
        driverId: driverId,
        tripId: tripId,
        seatsBooked: seatsBooked,
      );


      _bookings.insert(0, booking);
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchStudentBookings(String studentId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _bookings = await _bookingService.getStudentBookings(studentId);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchDriverBookings(String driverId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _bookings = await _bookingService.getDriverBookings(driverId);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> cancelBooking(String bookingId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _bookingService.cancelBooking(bookingId);

      final index = _bookings.indexWhere((b) => b.id == bookingId);
      if (index != -1) {
        _bookings[index] = _bookings[index].copyWith(status: 'cancelled');
      }

      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> confirmBooking(String bookingId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _bookingService.confirmBooking(bookingId);

      final index = _bookings.indexWhere((b) => b.id == bookingId);
      if (index != -1) {
        _bookings[index] = _bookings[index].copyWith(status: 'confirmed');
      }

      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void subscribeToDriverBookings(String driverId) {
    _bookingService
        .watchDriverBookings(driverId)
        .listen(
          (bookings) {
            _bookings = bookings;
            notifyListeners();
          },
          onError: (e) {
            _error = e.toString();
            notifyListeners();
          },
        );
  }

  void subscribeToStudentBookings(String studentId) {
    _bookingService
        .watchStudentBookings(studentId)
        .listen(
          (bookings) {
            _bookings = bookings;
            notifyListeners();
          },
          onError: (e) {
            _error = e.toString();
            notifyListeners();
          },
        );
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
