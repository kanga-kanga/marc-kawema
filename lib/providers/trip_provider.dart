import 'package:flutter/material.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';

class TripProvider extends ChangeNotifier {
  final TripService _tripService = TripService();

  List<TripModel> _trips = [];
  List<TripModel> _driverTrips = [];
  bool _isLoading = false;
  String? _error;

  List<TripModel> get trips => _trips;
  List<TripModel> get driverTrips => _driverTrips;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> fetchActiveTrips() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _trips = await _tripService.getActiveTrips();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchDriverTrips(String driverId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _driverTrips = await _tripService.getDriverTrips(driverId);
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> createTrip({
    required String driverId,
    required String destination,
    required String startLocation,
    required int totalSeats,
    required double price,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final trip = await _tripService.createTrip(
        driverId: driverId,
        destination: destination,
        startLocation: startLocation,
        totalSeats: totalSeats,
        price: price,
      );

      _driverTrips.insert(0, trip);
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateTripStatus(String tripId, String status) async {
    try {
      _isLoading = true;
      notifyListeners();

      await _tripService.updateTripStatus(tripId, status);
      
      // Update local state
      final index = _driverTrips.indexWhere((t) => t.id == tripId);
      if (index != -1) {
        DateTime? startedAt = status == 'active' ? DateTime.now() : _driverTrips[index].startedAt;
        DateTime? completedAt = status == 'completed' ? DateTime.now() : _driverTrips[index].completedAt;
        
        _driverTrips[index] = _driverTrips[index].copyWith(
          status: status,
          startedAt: startedAt,
          completedAt: completedAt,
        );
      }
      
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
