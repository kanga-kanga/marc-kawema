import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:logger/logger.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/driver_location_model.dart';

class LocationService {
  final supabase = Supabase.instance.client;
  final logger = Logger();

  StreamSubscription<Position>? _positionStream;
  Timer? _updateTimer;
  bool _locationUpdateInProgress = false;

  Future<bool> requestLocationPermission() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        final result = await Geolocator.requestPermission();
        return result == LocationPermission.whileInUse ||
            result == LocationPermission.always;
      }
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (e) {
      logger.e('Permission error: $e');
      return false;
    }
  }

  Future<Position?> getCurrentLocation() async {
    try {
      final hasPermission = await requestLocationPermission();
      if (!hasPermission) return null;

      final lastKnownPosition = await Geolocator.getLastKnownPosition();

      try {
        return await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 10),
        );
      } on TimeoutException {
        logger.w(
          'GPS indisponible, utilisation de la dernière position connue.',
        );
        return lastKnownPosition;
      }
    } catch (e) {
      logger.e('Get current location error: $e');
      return null;
    }
  }

  Future<void> startLocationTracking(String driverId) async {
    try {
      _updateTimer?.cancel();
      await _publishDriverLocation(driverId);

      _updateTimer = Timer.periodic(
        const Duration(seconds: AppConfig.locationUpdateIntervalSeconds),
        (_) {
          unawaited(_publishDriverLocation(driverId));
        },
      );
    } catch (e) {
      logger.e('Start location tracking error: $e');
    }
  }

  Future<void> _publishDriverLocation(String driverId) async {
    if (_locationUpdateInProgress) return;
    _locationUpdateInProgress = true;

    try {
      final position = await getCurrentLocation();
      if (position != null) {
        await _updateDriverLocation(driverId, position);
      }
    } finally {
      _locationUpdateInProgress = false;
    }
  }

  Future<void> stopLocationTracking() async {
    try {
      _updateTimer?.cancel();
      _updateTimer = null;
      await _positionStream?.cancel();
      _positionStream = null;
    } catch (e) {
      logger.e('Stop location tracking error: $e');
    }
  }

  Future<void> _updateDriverLocation(String driverId, Position position) async {
    try {
      await supabase.from('drivers_location').upsert({
        'driver_id': driverId,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'driver_id');
    } catch (e) {
      logger.e('Update driver location error: $e');
    }
  }

  Future<List<DriverLocationModel>> getAllDriverLocations() async {
    try {
      final data = await supabase
          .from('drivers_location')
          .select()
          .order('updated_at', ascending: false)
          .timeout(const Duration(seconds: 12));

      return (data as List)
          .map((item) => DriverLocationModel.fromJson(item))
          .toList();
    } catch (e) {
      logger.e('Get all driver locations error: $e');
      return [];
    }
  }

  Stream<List<DriverLocationModel>> watchDriverLocations() async* {
    // Emit immediately
    yield await getAllDriverLocations();
    // Then every 5 seconds
    yield* Stream.periodic(
      const Duration(seconds: 5),
      (_) => getAllDriverLocations(),
    ).asyncExpand((future) => Stream.fromFuture(future));
  }

  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const p = 0.017453292519943295;
    final a =
        0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) *
            math.cos(lat2 * p) *
            (1 - math.cos((lon2 - lon1) * p)) /
            2;
    return 12742 * math.asin(math.sqrt(a));
  }

  /// Calculates ETA in minutes using the free OSRM public API
  Future<int?> getEtaOSRM(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) async {
    try {
      final url = Uri.parse(
        'http://router.project-osrm.org/route/v1/driving/$lon1,$lat1;$lon2,$lat2?overview=false',
      );
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['routes'] != null && data['routes'].isNotEmpty) {
          final durationSeconds = data['routes'][0]['duration'] as num;
          return (durationSeconds / 60).round();
        }
      }
      return null;
    } catch (e) {
      logger.e('Error fetching OSRM ETA: $e');
      return null;
    }
  }
}
