import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../models/driver_location_model.dart';
import '../../models/trip_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/trip_provider.dart';
import '../../theme/app_theme.dart';
import '../profile/profile_screen.dart';
import '../trips/driver_dashboard_screen.dart';
import '../trips/explore_trips_screen.dart';

const String _mapTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const String _mapAttribution = '© OpenStreetMap contributors © CARTO';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return user.isDriver
        ? const DriverReservationsScreen()
        : const StudentHomeScreen();
  }
}

class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  static const Duration _tripClock = Duration(minutes: 18);

  late final MapController _mapController;
  Timer? _ticker;
  int _selectedTripIndex = 0;
  int _selectedSeats = 1;
  String? _trackingTripId;
  int _trackingSeats = 1;
  bool _isBooking = false;
  String? _selectedDriverId;
  int? _osrmEtaMinutes;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TripProvider>().fetchActiveTrips();
      _initializeLiveMap();
    });

    // Rebuilding FlutterMap every second is expensive on physical devices.
    // A 10-second refresh is sufficient for the displayed ETA.
    _ticker = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _initializeLiveMap() async {
    final locationProvider = context.read<LocationProvider>();

    if (locationProvider.isTracking) {
      await locationProvider.stopLocationTracking();
    }

    locationProvider.subscribeToDriverLocations();

    final hasPermission = await locationProvider.requestLocationPermission();
    if (!mounted || !hasPermission) return;

    await locationProvider.getCurrentLocation();
  }

  TripModel? _selectedTrip(List<TripModel> trips) {
    if (trips.isEmpty) return null;
    final safeIndex = _selectedTripIndex.clamp(0, trips.length - 1);
    return trips[safeIndex];
  }

  TripModel? _trackedTrip(List<TripModel> trips) {
    final trackedId = _trackingTripId;
    if (trackedId == null) return null;
    for (final trip in trips) {
      if (trip.id == trackedId) {
        return trip;
      }
    }
    return null;
  }

  void _selectTrip(
    TripModel trip, {
    DriverLocationModel? driver,
    Position? currentPos,
  }) {
    final trips = context.read<TripProvider>().trips;
    final index = trips.indexWhere((item) => item.id == trip.id);
    if (index == -1) return;

    setState(() {
      _selectedTripIndex = index;
      _selectedSeats = 1;
      _trackingTripId = null;
      _selectedDriverId = trip.driverId;
      _osrmEtaMinutes = null;
    });

    if (driver != null && currentPos != null) {
      _fetchEta(
        currentPos.latitude,
        currentPos.longitude,
        driver.latitude,
        driver.longitude,
      );
    }
  }

  Future<void> _fetchEta(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) async {
    final eta = await context.read<LocationProvider>().getEtaOSRM(
      lat1,
      lon1,
      lat2,
      lon2,
    );
    if (mounted && eta != null) {
      setState(() {
        _osrmEtaMinutes = eta;
      });
    }
  }

  TripModel? _tripForDriver(String driverId) {
    final trips = context.read<TripProvider>().trips;
    for (final trip in trips) {
      if (trip.driverId == driverId) {
        return trip;
      }
    }
    return null;
  }

  DriverLocationModel? _selectedDriver(List<DriverLocationModel> drivers) {
    final selectedId = _selectedDriverId;
    if (selectedId == null) return null;
    for (final driver in drivers) {
      if (driver.driverId == selectedId) {
        return driver;
      }
    }
    return null;
  }

  Duration _estimateRemaining(TripModel trip) {
    if (_osrmEtaMinutes != null) {
      return Duration(minutes: _osrmEtaMinutes!);
    }
    final reference = trip.startedAt ?? trip.createdAt;
    final elapsed = DateTime.now().difference(reference);
    final remaining = _tripClock - elapsed;
    if (remaining.isNegative) {
      return const Duration(minutes: 1);
    }
    return remaining;
  }

  double _tripProgress(TripModel trip) {
    final reference = trip.startedAt ?? trip.createdAt;
    final elapsed = DateTime.now().difference(reference);
    final value = elapsed.inSeconds / _tripClock.inSeconds;
    return value.clamp(0.0, 1.0);
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    if (minutes <= 0) {
      return '${seconds}s';
    }
    return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
  }

  Future<void> _bookTrip(TripModel trip) async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;

    setState(() => _isBooking = true);
    final success = await context.read<BookingProvider>().createBooking(
      studentId: user.id,
      driverId: trip.driverId,
      tripId: trip.id,
      seatsBooked: _selectedSeats,
    );

    if (!mounted) return;

    setState(() => _isBooking = false);
    if (success) {
      setState(() {
        _trackingTripId = trip.id;
        _trackingSeats = _selectedSeats;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reservation confirmee pour ${trip.destination}'),
          backgroundColor: AppTheme.secondaryColor,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.read<BookingProvider>().error ??
                'Erreur lors de la reservation',
          ),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripProvider = context.watch<TripProvider>();
    final locationProvider = context.watch<LocationProvider>();
    final trips = tripProvider.trips;
    final selectedTrip = _selectedTrip(trips);
    final trackedTrip = _trackedTrip(trips);
    final primaryTrip = trackedTrip ?? selectedTrip;
    final driverLocations = locationProvider.driverLocations;
    final selectedDriver = _selectedDriver(driverLocations);

    if (trips.isNotEmpty && _selectedTripIndex >= trips.length) {
      _selectedTripIndex = 0;
      _selectedSeats = 1;
    }

    return _buildMapFirstHome(
      context,
      loading: tripProvider.isLoading,
      trips: trips,
      primaryTrip: primaryTrip,
      currentPosition: locationProvider.currentPosition,
      driverLocations: driverLocations,
      selectedDriver: selectedDriver,
    );
  }

  Widget _buildMapFirstHome(
    BuildContext context, {
    required bool loading,
    required List<TripModel> trips,
    required TripModel? primaryTrip,
    required Position? currentPosition,
    required List<DriverLocationModel> driverLocations,
    required DriverLocationModel? selectedDriver,
  }) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: _buildMapViewport(
              currentPosition: currentPosition,
              driverLocations: driverLocations,
              selectedTrip: primaryTrip,
              selectedDriver: selectedDriver,
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(
                  children: [
                    _buildTopAvatar(context),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildLocationPill(
                        title: 'Your location',
                        subtitle: 'UNILU, Lubumbashi',
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildTopTripsButton(context),
                    const SizedBox(width: 8),
                    _buildTopProfileButton(context),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: _buildRideSheet(
                context,
                loading: loading,
                trips: trips,
                primaryTrip: primaryTrip,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Row(
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            gradient: AppTheme.primaryGradient,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Icon(Icons.directions_bus_rounded, color: Colors.white),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Salut ${user?.username ?? 'etudiant'}',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Le bus en temps reel, sans distraction.',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: AppTheme.mutedColor),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => context.read<TripProvider>().fetchActiveTrips(),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }

  Widget _buildHeroCard(
    BuildContext context,
    TripModel? selectedTrip,
    int totalTrips,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1D4ED8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: selectedTrip == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildStatusChip(
                  label: 'Aucun vehicule selectionne',
                  color: Colors.white.withOpacity(0.18),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Les vehicules actifs vont apparaite ici',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  totalTrips == 0
                      ? 'Reviens plus tard pour les departures en direct.'
                      : 'Choisis une voiture pour afficher la reservation et le suivi.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.78),
                    height: 1.45,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildStatusChip(
                      label: selectedTrip.isActive ? 'Live' : 'En attente',
                      color: Colors.white.withOpacity(0.18),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.radar_rounded,
                      color: Colors.white.withOpacity(0.9),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  selectedTrip.destination,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Depart: ${selectedTrip.startLocation}',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _buildHeroMetric(
                        context,
                        icon: Icons.event_seat_rounded,
                        value: '${selectedTrip.availableSeats}',
                        label: 'Places libres',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildHeroMetric(
                        context,
                        icon: Icons.timer_rounded,
                        value: _formatDuration(
                          _estimateRemaining(selectedTrip),
                        ),
                        label: 'Temps restant',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: 0,
                    end: _tripProgress(selectedTrip),
                  ),
                  duration: 300.ms,
                  builder: (context, value, child) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: value,
                            minHeight: 10,
                            backgroundColor: Colors.white.withOpacity(0.12),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF7DD3FC),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _trackingTripId == selectedTrip.id
                              ? 'Voyage reserve. Le suivi reste visible en bas.'
                              : 'Suivi en direct avec mise a jour visuelle.',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.82),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
    );
  }

  Widget _buildMapViewport({
    required Position? currentPosition,
    required List<DriverLocationModel> driverLocations,
    required TripModel? selectedTrip,
    required DriverLocationModel? selectedDriver,
  }) {
    final centerLat =
        selectedDriver?.latitude ??
        currentPosition?.latitude ??
        AppConfig.mapDefaultLatitude;
    final centerLng =
        selectedDriver?.longitude ??
        currentPosition?.longitude ??
        AppConfig.mapDefaultLongitude;

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: LatLng(centerLat, centerLng),
        initialZoom: AppConfig.mapDefaultZoom + 0.2,
      ),
      children: [
        TileLayer(
          urlTemplate: _mapTileUrl,
          userAgentPackageName: 'com.unilu.dumi',
          additionalOptions: const {'attribution': _mapAttribution},
        ),
        if (currentPosition != null)
          MarkerLayer(
            markers: [
              Marker(
                point: LatLng(
                  currentPosition.latitude,
                  currentPosition.longitude,
                ),
                width: 60,
                height: 60,
                child: _buildStudentMarker(),
              ),
            ],
          ),
        MarkerLayer(
          markers: driverLocations
              .map(
                (location) => Marker(
                  point: LatLng(location.latitude, location.longitude),
                  width: 72,
                  height: 72,
                  child: _buildDriverMarker(
                    location,
                    isSelected: selectedDriver?.driverId == location.driverId,
                    onTap: () {
                      final trip = _tripForDriver(location.driverId);
                      setState(() => _selectedDriverId = location.driverId);
                      _mapController.move(
                        LatLng(location.latitude, location.longitude),
                        15.5,
                      );
                      if (trip != null) {
                        _selectTrip(
                          trip,
                          driver: location,
                          currentPos: currentPosition,
                        );
                      }
                    },
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildTopAvatar(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final initials = user?.username.isNotEmpty == true
        ? user!.username[0].toUpperCase()
        : 'D';

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.16), blurRadius: 10),
        ],
      ),
      child: CircleAvatar(
        backgroundColor: AppTheme.primaryColor,
        child: Text(
          initials,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  Widget _buildTopProfileButton(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final initials = user?.username.isNotEmpty == true
        ? user!.username[0].toUpperCase()
        : 'P';

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ProfileScreen()),
      ),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppTheme.primaryColor,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(child: Icon(Icons.person)),
      ),
    );
  }

  Widget _buildTopTripsButton(BuildContext context) {
    return Tooltip(
      message: 'Voir les courses',
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 4,
        child: IconButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ExploreTripsScreen()),
          ),
          icon: const Icon(
            Icons.directions_bus_rounded,
            color: AppTheme.primaryColor,
          ),
        ),
      ),
    );
  }

  Widget _buildLocationPill({required String title, required String subtitle}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppTheme.secondaryColor.withOpacity(0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.navigation_rounded,
              color: AppTheme.secondaryColor,
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.mutedColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopActionButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 8,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: Colors.black87),
        ),
      ),
    );
  }

  Widget _buildSheetContainer(Widget child) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2F4),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildRideSheet(
    BuildContext context, {
    required bool loading,
    required List<TripModel> trips,
    required TripModel? primaryTrip,
  }) {
    if (loading && trips.isEmpty) {
      return _buildSheetContainer(_buildNoTripsSheet(context, isLoading: true));
    }

    Widget content;
    if (_trackingTripId != null && primaryTrip != null) {
      content = _buildSheetContainer(_buildTrackingSheet(context, primaryTrip));
    } else if (primaryTrip != null) {
      content = _buildSheetContainer(
        _buildSelectedRideSheet(context, primaryTrip),
      );
    } else {
      content = _buildSheetContainer(_buildNoTripsSheet(context));
    }

    return AnimatedSwitcher(
      duration: 280.ms,
      transitionBuilder: (child, animation) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
      child: content,
    );
  }

  Widget _buildNoTripsSheet(BuildContext context, {bool isLoading = false}) {
    return Column(
      key: const ValueKey('no-trips-sheet'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.14),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Icon(
              Icons.directions_bus_outlined,
              color: AppTheme.primaryColor,
              size: 30,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isLoading
                        ? 'Recherche des courses…'
                        : 'Aucune course disponible',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isLoading
                        ? 'Vous pouvez continuer à utiliser l’application pendant le chargement.'
                        : 'Une réservation sera possible dès qu’un chauffeur publiera une course.',
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: isLoading
                    ? null
                    : () => context.read<TripProvider>().fetchActiveTrips(),
                icon: isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
                label: Text(isLoading ? 'Chargement' : 'Actualiser'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ExploreTripsScreen()),
                ),
                icon: const Icon(Icons.search_rounded),
                label: const Text('Voir les courses'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTrackingSheet(BuildContext context, TripModel trip) {
    final remaining = _estimateRemaining(trip);
    final progress = _tripProgress(trip);

    return Column(
      key: ValueKey('tracking-sheet-${trip.id}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.14),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.secondaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.directions_car_filled_rounded,
                color: AppTheme.secondaryColor,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Votre chauffeur arrive',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Arrive dans ${_formatDuration(remaining)}',
                    style: const TextStyle(
                      color: AppTheme.primaryDark,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: Colors.black.withOpacity(0.08),
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppTheme.secondaryColor,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  // Cancel booking visually
                  setState(() {
                    _trackingTripId = null;
                    _selectedTripIndex = 0;
                  });
                },
                icon: const Icon(Icons.close_rounded, color: Colors.red),
                label: const Text(
                  'Annuler',
                  style: TextStyle(color: Colors.red),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  side: const BorderSide(color: Colors.red),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.phone_rounded),
                label: const Text('Contacter'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.secondaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSelectedRideSheet(BuildContext context, TripModel trip) {
    final remaining = _estimateRemaining(trip);
    final progress = _tripProgress(trip);

    return Column(
      key: ValueKey('selected-ride-${trip.id}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.14),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.id.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    trip.destination,
                    style: TextStyle(
                      color: Colors.black.withOpacity(0.6),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${trip.price.toStringAsFixed(0)} FC',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  '${trip.availableSeats} places',
                  style: TextStyle(
                    color: Colors.black.withOpacity(0.55),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: Colors.black.withOpacity(0.08),
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppTheme.primaryColor,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 4,
              child: IconButton(
                onPressed: () => _selectTrip(
                  trip,
                  driver: _selectedDriver(
                    context.read<LocationProvider>().driverLocations,
                  ),
                  currentPos: context.read<LocationProvider>().currentPosition,
                ),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.black12),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _selectedSeats > 1
                        ? () => setState(() => _selectedSeats--)
                        : null,
                    icon: const Icon(Icons.remove),
                  ),
                  Text(
                    '$_selectedSeats',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  IconButton(
                    onPressed: _selectedSeats < trip.availableSeats
                        ? () => setState(() => _selectedSeats++)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _isBooking ? null : () => _bookTrip(trip),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.secondaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isBooking
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      : const Text('Reserver maintenant'),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Temps restant: ${_formatDuration(remaining)}',
          style: TextStyle(color: Colors.black.withOpacity(0.55), fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildLiveMapCard(
    BuildContext context, {
    required Position? currentPosition,
    required List<DriverLocationModel> driverLocations,
    required TripModel? selectedTrip,
    required DriverLocationModel? selectedDriver,
  }) {
    final centerLat = currentPosition?.latitude ?? AppConfig.mapDefaultLatitude;
    final centerLng =
        currentPosition?.longitude ?? AppConfig.mapDefaultLongitude;

    return Container(
      height: 290,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: LatLng(centerLat, centerLng),
                initialZoom: AppConfig.mapDefaultZoom,
              ),
              children: [
                TileLayer(
                  urlTemplate: _mapTileUrl,
                  userAgentPackageName: 'com.unilu.dumi',
                  additionalOptions: const {'attribution': _mapAttribution},
                ),
                if (currentPosition != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(
                          currentPosition.latitude,
                          currentPosition.longitude,
                        ),
                        width: 60,
                        height: 60,
                        child: _buildStudentMarker(),
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: driverLocations
                      .map(
                        (location) => Marker(
                          point: LatLng(location.latitude, location.longitude),
                          width: 72,
                          height: 72,
                          child: _buildDriverMarker(
                            location,
                            isSelected:
                                selectedDriver?.driverId == location.driverId,
                            onTap: () {
                              final trip = _tripForDriver(location.driverId);
                              setState(
                                () => _selectedDriverId = location.driverId,
                              );
                              if (trip != null) {
                                _selectTrip(
                                  trip,
                                  driver: location,
                                  currentPos: currentPosition,
                                );
                              }
                            },
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
            Positioned(
              top: 14,
              left: 14,
              right: 14,
              child: _buildMapBadge(
                title: selectedTrip?.destination ?? 'Carte en direct',
                subtitle: selectedTrip == null
                    ? 'Selectionne un vehicule pour le suivre'
                    : 'Suivi actif sur la carte',
              ),
            ),
            Positioned(
              right: 14,
              bottom: 14,
              child: FloatingActionButton.small(
                heroTag: 'student_map_recenter',
                backgroundColor: AppTheme.primaryColor,
                onPressed: () {
                  _mapController.move(LatLng(centerLat, centerLng), 15);
                },
                child: const Icon(
                  Icons.my_location_rounded,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroMetric(
    BuildContext context, {
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.7),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildTripPreview(
    BuildContext context,
    TripModel trip,
    bool isSelected, {
    required VoidCallback onTap,
  }) {
    final progress = trip.occupancyRate.clamp(0.0, 1.0);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 240.ms,
        width: 228,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : Colors.transparent,
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isSelected ? 0.12 : 0.05),
              blurRadius: isSelected ? 24 : 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        transform: Matrix4.identity()..scale(isSelected ? 1.02 : 1.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildSmallChip(
                  label: trip.isActive ? 'Live' : 'Ready',
                  color: trip.isActive
                      ? AppTheme.secondaryColor
                      : AppTheme.accentColor,
                ),
                Text(
                  '${trip.price.toStringAsFixed(0)} FC',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              trip.destination,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              trip.startLocation,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppTheme.mutedColor, height: 1.3),
            ),
            const Spacer(),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: AppTheme.primaryColor.withOpacity(0.08),
                valueColor: AlwaysStoppedAnimation<Color>(
                  progress > 0.7
                      ? AppTheme.secondaryColor
                      : AppTheme.primaryColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${trip.availableSeats} places',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.mutedColor,
                  ),
                ),
                Icon(
                  isSelected ? Icons.arrow_forward_rounded : Icons.touch_app,
                  color: isSelected
                      ? AppTheme.primaryColor
                      : AppTheme.mutedColor,
                  size: 20,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSmallChip({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 10,
        ),
      ),
    );
  }

  Widget _buildMapBadge({required String title, required String subtitle}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.38),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.map_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentMarker() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
            )
            .animate(onPlay: (controller) => controller.repeat())
            .scale(
              begin: const Offset(1, 1),
              end: const Offset(3, 3),
              duration: 2.seconds,
            )
            .fadeOut(),
        Container(
          width: 14,
          height: 14,
          decoration: const BoxDecoration(
            color: AppTheme.primaryColor,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)],
          ),
        ),
      ],
    );
  }

  Widget _buildDriverMarker(
    DriverLocationModel location, {
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: 300.ms,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppTheme.secondaryColor
                  : AppTheme.primaryColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color:
                      (isSelected
                              ? AppTheme.secondaryColor
                              : AppTheme.primaryColor)
                          .withOpacity(0.4),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: const Icon(
              Icons.directions_bus,
              color: Colors.white,
              size: 24,
            ),
          ),
          if (isSelected)
            Container(
              margin: const EdgeInsets.all(4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'BUS DUMI',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ).animate().fadeIn(),
          if (!isSelected)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                location.driverId
                    .substring(
                      0,
                      location.driverId.length < 4
                          ? location.driverId.length
                          : 4,
                    )
                    .toUpperCase(),
                style: const TextStyle(
                  color: AppTheme.mutedColor,
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyTrips() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Theme.of(context).dividerColor.withOpacity(0.06),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.directions_bus_rounded,
              color: AppTheme.primaryColor,
              size: 34,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Aucun vehicule actif pour le moment',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            'La zone de suivi se remplira automatiquement des que les trajets seront disponibles.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.mutedColor, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomCard(BuildContext context, TripModel? trip) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomPadding * 0.2),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withOpacity(0.92),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: Theme.of(context).dividerColor.withOpacity(0.07),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: AnimatedSwitcher(
        duration: 280.ms,
        child: trip == null
            ? _buildNoSelectionCard()
            : _trackingTripId == trip.id
            ? _buildTrackingCard(trip)
            : _buildReservationCard(trip),
      ),
    );
  }

  Widget _buildNoSelectionCard() {
    return Column(
      key: const ValueKey('no-selection'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.swipe_up_rounded,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Choisis une voiture pour ouvrir la reservation.',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReservationCard(TripModel trip) {
    final maxSeats = trip.availableSeats > 0 ? trip.availableSeats : 1;

    if (_selectedSeats > maxSeats) {
      _selectedSeats = maxSeats;
    }

    return Column(
      key: ValueKey('reserve-${trip.id}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reserver ma place',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    trip.destination,
                    style: TextStyle(
                      color: AppTheme.mutedColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${trip.price.toStringAsFixed(0)} FC',
                style: const TextStyle(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _SeatPill(
              icon: Icons.remove_rounded,
              onTap: _selectedSeats > 1
                  ? () => setState(() => _selectedSeats -= 1)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                height: 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Theme.of(context).dividerColor.withOpacity(0.08),
                  ),
                ),
                child: Text(
                  '$_selectedSeats place${_selectedSeats > 1 ? 's' : ''}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            _SeatPill(
              icon: Icons.add_rounded,
              onTap: _selectedSeats < maxSeats
                  ? () => setState(() => _selectedSeats += 1)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                '${trip.availableSeats} places encore disponibles',
                style: TextStyle(
                  color: AppTheme.mutedColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              _formatDuration(_estimateRemaining(trip)),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppTheme.primaryColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: _isBooking ? null : () => _bookTrip(trip),
            child: _isBooking
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  )
                : const Text('Reserver maintenant'),
          ),
        ),
      ],
    );
  }

  Widget _buildTrackingCard(TripModel trip) {
    final progress = _tripProgress(trip);
    final remaining = _estimateRemaining(trip);

    return Column(
      key: ValueKey('tracking-${trip.id}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Suivre ma voiture',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    trip.destination,
                    style: TextStyle(
                      color: AppTheme.mutedColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            _buildSmallChip(label: 'Reserve', color: AppTheme.secondaryColor),
          ],
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 12,
            backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppTheme.primaryColor,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _trackingInfoCard(
                icon: Icons.timer_rounded,
                title: 'Temps restant',
                value: _formatDuration(remaining),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _trackingInfoCard(
                icon: Icons.event_seat_rounded,
                title: 'Places',
                value: '$_trackingSeats',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _trackingInfoCard(
          icon: Icons.route_rounded,
          title: 'Suivi actif',
          value: trip.isActive
              ? 'Vehicule en route'
              : 'Depart en attente de validation',
          fullWidth: true,
        ),
      ],
    );
  }

  Widget _trackingInfoCard({
    required IconData icon,
    required String title,
    required String value,
    bool fullWidth = false,
  }) {
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Theme.of(context).dividerColor.withOpacity(0.08),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppTheme.primaryColor, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: AppTheme.mutedColor, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SeatPill extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _SeatPill({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDisabled = onTap == null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          color: isDisabled
              ? Theme.of(context).dividerColor.withOpacity(0.05)
              : AppTheme.primaryColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Icon(
          icon,
          color: isDisabled ? AppTheme.mutedColor : AppTheme.primaryColor,
        ),
      ),
    );
  }
}
