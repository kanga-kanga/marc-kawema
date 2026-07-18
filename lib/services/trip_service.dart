import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:logger/logger.dart';
import '../models/trip_model.dart';

class TripService {
  final supabase = Supabase.instance.client;
  final logger = Logger();

  Future<TripModel> createTrip({
    required String driverId,
    required String destination,
    required String startLocation,
    required int totalSeats,
    required double price,
  }) async {
    try {
      final response = await supabase
          .from('trips')
          .insert({
            'driver_id': driverId,
            'destination': destination,
            'start_location': startLocation,
            'total_seats': totalSeats,
            'available_seats': totalSeats,
            'price': price,
            'status': 'pending',
            'created_at': DateTime.now().toIso8601String(),
          })
          .select()
          .single();

      return TripModel.fromJson(response);
    } catch (e) {
      logger.e('Create trip error: $e');
      rethrow;
    }
  }

  Future<List<TripModel>> getActiveTrips() async {
    try {
      final data = await supabase
          .from('trips')
          .select()
          .inFilter('status', ['pending', 'active'])
          .order('created_at', ascending: false);

      return (data as List)
          .map((item) => TripModel.fromJson(item))
          .toList();
    } catch (e) {
      logger.e('Get active trips error: $e');
      return [];
    }
  }

  Future<List<TripModel>> getDriverTrips(String driverId) async {
    try {
      final data = await supabase
          .from('trips')
          .select()
          .eq('driver_id', driverId)
          .order('created_at', ascending: false);

      return (data as List)
          .map((item) => TripModel.fromJson(item))
          .toList();
    } catch (e) {
      logger.e('Get driver trips error: $e');
      return [];
    }
  }

  Future<void> updateTripStatus(String tripId, String status) async {
    try {
      final Map<String, dynamic> updates = {'status': status};
      
      if (status == 'active') {
        updates['started_at'] = DateTime.now().toIso8601String();
      } else if (status == 'completed') {
        updates['completed_at'] = DateTime.now().toIso8601String();
      }

      await supabase
          .from('trips')
          .update(updates)
          .eq('id', tripId);
    } catch (e) {
      logger.e('Update trip status error: $e');
      rethrow;
    }
  }

  Future<void> updateAvailableSeats(String tripId, int bookedSeats) async {
    try {
      // Note: In a real app, this should be a database RPC or transaction
      // to avoid race conditions. For now, we'll do it simply.
      final tripData = await supabase
          .from('trips')
          .select('available_seats')
          .eq('id', tripId)
          .single();
      
      int currentSeats = tripData['available_seats'] as int;
      int newSeats = currentSeats - bookedSeats;

      if (newSeats < 0) throw Exception('No seats available');

      await supabase
          .from('trips')
          .update({'available_seats': newSeats})
          .eq('id', tripId);
    } catch (e) {
      logger.e('Update seats error: $e');
      rethrow;
    }
  }

  Stream<List<TripModel>> watchActiveTrips() {
    return supabase
        .from('trips')
        .stream(primaryKey: ['id'])
        .eq('status', 'active')
        .order('created_at')
        .map((data) => data.map((item) => TripModel.fromJson(item)).toList());
  }
}
