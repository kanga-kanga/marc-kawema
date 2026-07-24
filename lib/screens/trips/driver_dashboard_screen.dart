import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../models/booking_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/location_provider.dart';
import '../../theme/app_theme.dart';
import '../profile/profile_screen.dart';
import 'create_trip_screen.dart';

class DriverReservationsScreen extends StatefulWidget {
  const DriverReservationsScreen({super.key});

  @override
  State<DriverReservationsScreen> createState() =>
      _DriverReservationsScreenState();
}

class _DriverReservationsScreenState extends State<DriverReservationsScreen> {
  bool _hasLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasLoaded) return;
    _hasLoaded = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = context.read<AuthProvider>().user;
      if (user == null) return;

      final bookingProvider = context.read<BookingProvider>();
      bookingProvider.fetchDriverBookings(user.id);
      bookingProvider.subscribeToDriverBookings(user.id);

      // Start broadcasting driver location
      final locationProvider = context.read<LocationProvider>();
      locationProvider.requestLocationPermission().then((hasPermission) {
        if (hasPermission && mounted) {
          locationProvider.startLocationTracking(user.id);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final bookingProvider = context.watch<BookingProvider>();
    final bookings = bookingProvider.bookings;
    final pending = bookings.where((booking) => booking.isPending).length;
    final confirmed = bookings.where((booking) => booking.isConfirmed).length;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateTrip,
        icon: const Icon(Icons.add_road_rounded),
        label: const Text('Créer une course'),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: Theme.of(context).brightness == Brightness.dark
                ? [AppTheme.darkBackgroundColor, const Color(0xFF111827)]
                : [const Color(0xFFF8FBFF), const Color(0xFFEFF3FF)],
          ),
        ),
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _refreshBookings,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  sliver: SliverToBoxAdapter(
                    child: _buildHeader(
                      context,
                      bookings.length,
                      pending,
                      confirmed,
                    ).animate().fadeIn().slideY(begin: -0.12, end: 0),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverToBoxAdapter(
                    child: _buildSummaryStrip(
                      context,
                      bookings.length,
                      pending,
                      confirmed,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  sliver: bookingProvider.isLoading && bookings.isEmpty
                      ? const SliverFillRemaining(
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : bookings.isEmpty
                      ? SliverFillRemaining(child: _buildEmptyState(context))
                      : SliverList(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final booking = bookings[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: _BookingCard(
                                booking: booking,
                                index: index,
                                onAccept: booking.isPending
                                    ? () => _validateBooking(
                                        context,
                                        booking,
                                        true,
                                      )
                                    : null,
                                onReject: booking.isPending
                                    ? () => _validateBooking(
                                        context,
                                        booking,
                                        false,
                                      )
                                    : null,
                              ),
                            );
                          }, childCount: bookings.length),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _refreshBookings() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;

    await context.read<BookingProvider>().fetchDriverBookings(user.id);
  }

  Future<void> _openCreateTrip() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CreateTripScreen()));
  }

  Future<void> _openProfile() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Voulez-vous vraiment quitter votre session ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await context.read<LocationProvider>().stopLocationTracking();
    if (!mounted) return;
    await context.read<AuthProvider>().signOut();
  }

  void _handleMenuAction(String action) {
    switch (action) {
      case 'create':
        _openCreateTrip();
        return;
      case 'profile':
        _openProfile();
        return;
      case 'logout':
        _logout();
        return;
    }
  }

  Future<void> _validateBooking(
    BuildContext context,
    BookingModel booking,
    bool accepted,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final bookingProvider = context.read<BookingProvider>();
    final success = accepted
        ? await bookingProvider.confirmBooking(booking.id)
        : await bookingProvider.cancelBooking(booking.id);

    if (!mounted) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          success
              ? (accepted ? 'Reservation validee' : 'Reservation refusee')
              : (bookingProvider.error ?? 'Action impossible'),
        ),
        backgroundColor: success
            ? (accepted ? AppTheme.secondaryColor : AppTheme.errorColor)
            : AppTheme.errorColor,
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    int total,
    int pending,
    int confirmed,
  ) {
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
          child: const Icon(
            Icons.airline_seat_recline_normal_rounded,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bonjour ${user?.username ?? 'chauffeur'}',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                'Valide les reservations sans voir la carte.',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: AppTheme.mutedColor),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _refreshBookings,
          tooltip: 'Actualiser',
          icon: const Icon(Icons.refresh_rounded),
        ),
        PopupMenuButton<String>(
          tooltip: 'Menu chauffeur',
          onSelected: _handleMenuAction,
          itemBuilder: (context) => const [
            PopupMenuItem(
              value: 'create',
              child: ListTile(
                leading: Icon(Icons.add_road_rounded),
                title: Text('Créer une course'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem(
              value: 'profile',
              child: ListTile(
                leading: Icon(Icons.person_rounded),
                title: Text('Mon profil'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuDivider(),
            PopupMenuItem(
              value: 'logout',
              child: ListTile(
                leading: Icon(Icons.logout_rounded),
                title: Text('Se déconnecter'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryStrip(
    BuildContext context,
    int total,
    int pending,
    int confirmed,
  ) {
    return Row(
      children: [
        Expanded(
          child: _MetricTile(
            label: 'Total',
            value: '$total',
            icon: Icons.dashboard_rounded,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MetricTile(
            label: 'En attente',
            value: '$pending',
            icon: Icons.schedule_rounded,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MetricTile(
            label: 'Validees',
            value: '$confirmed',
            icon: Icons.check_circle_rounded,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: Theme.of(context).dividerColor.withOpacity(0.06),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.inbox_outlined,
                color: AppTheme.primaryColor,
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Aucune reservation pour le moment',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              'Les demandes des etudiants apparaitront ici pour validation rapide.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.mutedColor, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final BookingModel booking;
  final int index;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  const _BookingCard({
    required this.booking,
    required this.index,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(booking.status);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: statusColor.withOpacity(0.16)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(_statusIcon(booking.status), color: statusColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reservation #${_shortId(booking.id)}',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Trajet ${_shortId(booking.tripId)}',
                      style: TextStyle(
                        color: AppTheme.mutedColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusChip(label: booking.status, color: statusColor),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _InfoPill(
                  icon: Icons.event_seat_rounded,
                  label:
                      '${booking.seatsBooked} place${booking.seatsBooked > 1 ? 's' : ''}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InfoPill(
                  icon: Icons.schedule_rounded,
                  label: _formatDate(booking.createdAt),
                ),
              ),
            ],
          ),
          if (booking.isPending) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: onAccept,
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Valider'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: onReject,
                      icon: const Icon(Icons.close_rounded),
                      label: const Text('Refuser'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ).animate().fadeIn(delay: (index * 90).ms).slideY(begin: 0.08, end: 0);
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'confirmed':
        return AppTheme.secondaryColor;
      case 'pending':
        return AppTheme.accentColor;
      case 'cancelled':
        return AppTheme.errorColor;
      default:
        return AppTheme.mutedColor;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'confirmed':
        return Icons.check_circle_rounded;
      case 'pending':
        return Icons.schedule_rounded;
      case 'cancelled':
        return Icons.cancel_rounded;
      default:
        return Icons.help_rounded;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _shortId(String value) {
    final end = value.length < 6 ? value.length : 6;
    return value.substring(0, end).toUpperCase();
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).dividerColor.withOpacity(0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.primaryColor, size: 20),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
          Text(
            label,
            style: TextStyle(color: AppTheme.mutedColor, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w900,
          fontSize: 10,
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Theme.of(context).dividerColor.withOpacity(0.06),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.primaryColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
