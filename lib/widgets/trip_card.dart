import 'package:flutter/material.dart';
import '../models/trip_model.dart';
import '../theme/app_theme.dart';
import 'premium_card.dart';

class TripCard extends StatelessWidget {
  final TripModel trip;
  final VoidCallback onTap;

  const TripCard({
    super.key,
    required this.trip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _getStatusColor(trip.status).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  trip.status.toUpperCase(),
                  style: TextStyle(
                    color: _getStatusColor(trip.status),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '${trip.price.toStringAsFixed(0)} FC',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Column(
                children: [
                  const Icon(Icons.radio_button_checked, size: 16, color: AppTheme.primaryColor),
                  Container(width: 2, height: 20, color: Colors.grey.withOpacity(0.3)),
                  const Icon(Icons.location_on, size: 16, color: AppTheme.secondaryColor),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.startLocation,
                      style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      trip.destination,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.airline_seat_recline_normal, size: 18, color: AppTheme.mutedColor),
                  const SizedBox(width: 4),
                  Text(
                    '${trip.availableSeats} places libres',
                    style: const TextStyle(color: AppTheme.mutedColor, fontSize: 13),
                  ),
                ],
              ),
              LinearProgressIndicator(
                value: trip.occupancyRate,
                backgroundColor: Colors.grey.withOpacity(0.1),
                valueColor: AlwaysStoppedAnimation<Color>(
                  trip.availableSeats < 5 ? AppTheme.errorColor : AppTheme.secondaryColor,
                ),
                borderRadius: BorderRadius.circular(10),
              ).constraints(maxWidth: 100),
            ],
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending': return AppTheme.accentColor;
      case 'active': return AppTheme.secondaryColor;
      case 'completed': return AppTheme.primaryColor;
      default: return Colors.grey;
    }
  }
}

extension ConstraintsExtension on Widget {
  Widget constraints({double? maxWidth, double? maxHeight}) {
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity, maxHeight: maxHeight ?? double.infinity),
      child: this,
    );
  }
}
