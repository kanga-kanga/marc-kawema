import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../models/driver_location_model.dart';
import '../services/location_service.dart';

class LocationProvider extends ChangeNotifier {
  final LocationService _locationService = LocationService();

  Position? _currentPosition;
  List<DriverLocationModel> _driverLocations = [];
  bool _isLoading = false;
  String? _error;
  bool _isTracking = false;
  StreamSubscription<List<DriverLocationModel>>? _driverLocationsSubscription;

  Position? get currentPosition => _currentPosition;
  List<DriverLocationModel> get driverLocations => _driverLocations;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isTracking => _isTracking;

  Future<bool> requestLocationPermission() async {
    try {
      _isLoading = true;
      _error = null;
      // Pas de notifyListeners ici pour éviter l'erreur FlutterError
      final result = await _locationService.requestLocationPermission();
      notifyListeners(); // Notifier après l'opération
      return result;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> getCurrentLocation() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _currentPosition = await _locationService.getCurrentLocation();
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> startLocationTracking(String driverId) async {
    if (_isTracking) return;

    try {
      _isTracking = true;
      _error = null;
      notifyListeners();

      await _locationService.startLocationTracking(driverId);
    } catch (e) {
      _error = e.toString();
      _isTracking = false;
      notifyListeners();
    }
  }

  Future<void> stopLocationTracking() async {
    try {
      await _locationService.stopLocationTracking();
      _isTracking = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> fetchDriverLocations() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _driverLocations = await _locationService.getAllDriverLocations();
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void subscribeToDriverLocations() {
    if (_driverLocationsSubscription != null) return;

    _driverLocationsSubscription = _locationService
        .watchDriverLocations()
        .listen(
          (locations) {
            _driverLocations = locations;
            notifyListeners();
          },
          onError: (e) {
            _error = e.toString();
            notifyListeners();
          },
        );
  }

  @override
  void dispose() {
    _driverLocationsSubscription?.cancel();
    unawaited(_locationService.stopLocationTracking());
    super.dispose();
  }

  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    return _locationService.calculateDistance(lat1, lon1, lat2, lon2);
  }

  Future<int?> getEtaOSRM(double lat1, double lon1, double lat2, double lon2) {
    return _locationService.getEtaOSRM(lat1, lon1, lat2, lon2);
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
