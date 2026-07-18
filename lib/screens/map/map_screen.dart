import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../config/app_config.dart';
import '../../providers/auth_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/trip_provider.dart';
import '../../models/trip_model.dart';
import '../../models/driver_location_model.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_button.dart';
import '../../widgets/premium_card.dart';

const String _mapTileUrl =
    'https://basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png';

class MapScreen extends StatefulWidget {
  const MapScreen({Key? key}) : super(key: key);

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late MapController _mapController;
  DriverLocationModel? _selectedDriver;
  TripModel? _activeTripForSelectedDriver;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _initializeLocation();
  }

  void _initializeLocation() async {
    final locationProvider = context.read<LocationProvider>();
    final authProvider = context.read<AuthProvider>();

    final hasPermission = await locationProvider.requestLocationPermission();
    if (hasPermission) {
      await locationProvider.getCurrentLocation();

      if (authProvider.user?.isDriver ?? false) {
        await locationProvider.startLocationTracking(authProvider.user!.id);
      } else {
        locationProvider.subscribeToDriverLocations();
      }
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _onDriverMarkerTapped(DriverLocationModel location) async {
    setState(() => _selectedDriver = location);

    // Fetch trip info for this driver
    final tripProvider = context.read<TripProvider>();
    await tripProvider.fetchDriverTrips(location.driverId);

    TripModel? activeTrip;
    for (final trip in tripProvider.driverTrips) {
      if (trip.isActive || trip.isPending) {
        activeTrip = trip;
        break;
      }
    }

    setState(() {
      _activeTripForSelectedDriver = activeTrip;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          // Map
          Consumer3<AuthProvider, LocationProvider, BookingProvider>(
            builder:
                (context, authProvider, locationProvider, bookingProvider, _) {
                  final currentPosition = locationProvider.currentPosition;
                  final driverLocations = locationProvider.driverLocations;

                  return FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: LatLng(
                        currentPosition?.latitude ??
                            AppConfig.mapDefaultLatitude,
                        currentPosition?.longitude ??
                            AppConfig.mapDefaultLongitude,
                      ),
                      initialZoom: AppConfig.mapDefaultZoom,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: _mapTileUrl,
                        userAgentPackageName: 'com.unilu.dumi',
                      ),

                      // Current location marker (Student)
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

                      // Driver location markers
                      MarkerLayer(
                        markers: driverLocations
                            .map(
                              (location) => Marker(
                                point: LatLng(
                                  location.latitude,
                                  location.longitude,
                                ),
                                width: 70,
                                height: 70,
                                child: _buildDriverMarker(location),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  );
                },
          ),

          // Custom App Bar (Floating)
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: _buildFloatingAppBar(),
          ),

          // Driver Info Panel (if selected)
          if (_selectedDriver != null)
            Positioned(
              bottom: 24,
              left: 20,
              right: 20,
              child: _buildDriverInfoPanel(),
            ),

          // My Location Button
          if (_selectedDriver == null)
            Positioned(
              bottom: 100,
              right: 20,
              child: FloatingActionButton(
                mini: true,
                backgroundColor: AppTheme.primaryColor,
                onPressed: () {
                  final pos = context.read<LocationProvider>().currentPosition;
                  if (pos != null) {
                    _mapController.move(
                      LatLng(pos.latitude, pos.longitude),
                      15,
                    );
                  }
                },
                child: const Icon(Icons.my_location, color: Colors.white),
              ).animate().scale(),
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

  Widget _buildDriverMarker(DriverLocationModel location) {
    final isSelected = _selectedDriver?.driverId == location.driverId;
    return GestureDetector(
      onTap: () => _onDriverMarkerTapped(location),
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
        ],
      ),
    );
  }

  Widget _buildFloatingAppBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.search, color: AppTheme.mutedColor),
          const SizedBox(width: 12),
          const Text(
            'Où voulez-vous aller ?',
            style: TextStyle(color: AppTheme.mutedColor, fontSize: 16),
          ),
          const Spacer(),
          const CircleAvatar(
            radius: 18,
            backgroundColor: AppTheme.primaryColor,
            child: Icon(Icons.person, color: Colors.white, size: 20),
          ),
        ],
      ),
    ).animate().slideY(begin: -1, end: 0);
  }

  Widget _buildDriverInfoPanel() {
    final studentPos = context.watch<LocationProvider>().currentPosition;
    double? distance;
    String? eta;

    if (studentPos != null && _selectedDriver != null) {
      distance = context.read<LocationProvider>().calculateDistance(
        studentPos.latitude,
        studentPos.longitude,
        _selectedDriver!.latitude,
        _selectedDriver!.longitude,
      );
      // Estimation: 25 km/h -> 1 km = 2.4 min
      eta = (distance * 2.4).ceil().toString();
    }

    return PremiumCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.directions_bus_rounded,
                  color: AppTheme.primaryColor,
                  size: 30,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _activeTripForSelectedDriver?.destination ??
                          'En attente...',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Bus DUMI • ${_activeTripForSelectedDriver?.availableSeats ?? "?"} places',
                      style: const TextStyle(
                        color: AppTheme.mutedColor,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _selectedDriver = null),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const Divider(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem(
                Icons.timer_outlined,
                '${eta ?? "--"} min',
                'Arrivée prévue',
              ),
              _buildStatItem(
                Icons.straighten_outlined,
                '${distance?.toStringAsFixed(1) ?? "--"} km',
                'Distance',
              ),
              _buildStatItem(
                Icons.payments_outlined,
                '${_activeTripForSelectedDriver?.price.toStringAsFixed(0) ?? "1000"} FC',
                'Prix',
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (_activeTripForSelectedDriver != null)
            GlassButton(
              label: 'Réserver cette course',
              onTap: () {
                _showDriverBookingSheet(
                  context,
                  _selectedDriver!.driverId,
                  context.read<AuthProvider>().user!.id,
                );
              },
            ),
        ],
      ),
    ).animate().slideY(begin: 1, end: 0);
  }

  Widget _buildStatItem(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: AppTheme.primaryColor, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        Text(
          label,
          style: const TextStyle(color: AppTheme.mutedColor, fontSize: 10),
        ),
      ],
    );
  }
}

void _showDriverBookingSheet(
  BuildContext context,
  String driverId,
  String studentId,
) async {
  // Fetch active trip for this driver
  final tripProvider = context.read<TripProvider>();
  await tripProvider.fetchDriverTrips(driverId);

  TripModel? activeTrip;
  for (final trip in tripProvider.driverTrips) {
    if (trip.isActive || trip.isPending) {
      activeTrip = trip;
      break;
    }
  }

  if (activeTrip == null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucune course active pour ce chauffeur')),
      );
    }
    return;
  }

  if (!context.mounted) return;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) =>
        BookingBottomSheet(trip: activeTrip!, studentId: studentId),
  );
}

class BookingBottomSheet extends StatefulWidget {
  final TripModel trip;
  final String studentId;

  const BookingBottomSheet({
    Key? key,
    required this.trip,
    required this.studentId,
  }) : super(key: key);

  @override
  State<BookingBottomSheet> createState() => _BookingBottomSheetState();
}

class _BookingBottomSheetState extends State<BookingBottomSheet> {
  int _seatsBooked = 1;
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 30),
          Text(
            'Réserver une place',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Destination: ${widget.trip.destination}',
            style: TextStyle(
              color: AppTheme.mutedColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Nombre de places',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: _seatsBooked > 1
                        ? () => setState(() => _seatsBooked--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text(
                    '$_seatsBooked',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    onPressed: _seatsBooked < widget.trip.availableSeats
                        ? () => setState(() => _seatsBooked++)
                        : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 40),
          GlassButton(
            label: 'Confirmer la réservation',
            isLoading: _isLoading,
            onTap: () => _handleBooking(context),
          ),
          const SizedBox(height: 20),
        ],
      ),
    ).animate().slideY(
      begin: 1,
      end: 0,
      duration: 400.ms,
      curve: Curves.easeOutCubic,
    );
  }

  void _handleBooking(BuildContext context) async {
    setState(() => _isLoading = true);

    final bookingProvider = context.read<BookingProvider>();
    final success = await bookingProvider.createBooking(
      studentId: widget.studentId,
      driverId: widget.trip.driverId,
      tripId: widget.trip.id,
      seatsBooked: _seatsBooked,
    );

    if (mounted) {
      setState(() => _isLoading = false);

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Réservation confirmée !'),
            backgroundColor: AppTheme.secondaryColor,
          ),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(bookingProvider.error ?? 'Échec de la réservation'),
          ),
        );
      }
    }
  }
}
