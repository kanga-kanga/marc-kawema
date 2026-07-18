import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../providers/auth_provider.dart';
import '../../providers/trip_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_button.dart';

class CreateTripScreen extends StatefulWidget {
  const CreateTripScreen({super.key});

  @override
  State<CreateTripScreen> createState() => _CreateTripScreenState();
}

class _CreateTripScreenState extends State<CreateTripScreen> {
  final _destinationController = TextEditingController();
  final _startLocationController = TextEditingController(text: 'Campus UNILU');
  final _seatsController = TextEditingController(text: '18');
  final _priceController = TextEditingController(text: '1000');
  
  bool _isLoading = false;

  @override
  void dispose() {
    _destinationController.dispose();
    _startLocationController.dispose();
    _seatsController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _handleCreate() async {
    if (_destinationController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez indiquer une destination')),
      );
      return;
    }

    setState(() => _isLoading = true);

    final user = context.read<AuthProvider>().user;
    final success = await context.read<TripProvider>().createTrip(
      driverId: user!.id,
      destination: _destinationController.text,
      startLocation: _startLocationController.text,
      totalSeats: int.parse(_seatsController.text),
      price: double.parse(_priceController.text),
    );

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Course créée avec succès !'), backgroundColor: AppTheme.secondaryColor),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.read<TripProvider>().error ?? 'Erreur lors de la création')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nouvelle Course')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Où allez-vous ?',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24),
            ).animate().fadeIn().slideX(begin: -0.1, end: 0),
            const SizedBox(height: 8),
            Text(
              'Configurez votre trajet pour les étudiants',
              style: TextStyle(color: AppTheme.mutedColor),
            ).animate().fadeIn(delay: 100.ms),
            
            const SizedBox(height: 40),
            
            _buildField(
              label: 'Point de départ',
              controller: _startLocationController,
              icon: Icons.location_on_outlined,
            ).animate().fadeIn(delay: 200.ms),
            
            const SizedBox(height: 20),
            
            _buildField(
              label: 'Destination',
              controller: _destinationController,
              icon: Icons.flag_outlined,
              hint: 'Ex: Bel-Air, Ville, Gecamines...',
            ).animate().fadeIn(delay: 300.ms),
            
            const SizedBox(height: 20),
            
            Row(
              children: [
                Expanded(
                  child: _buildField(
                    label: 'Nombre de places',
                    controller: _seatsController,
                    icon: Icons.airline_seat_recline_normal,
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildField(
                    label: 'Prix (FC)',
                    controller: _priceController,
                    icon: Icons.payments_outlined,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ).animate().fadeIn(delay: 400.ms),
            
            const SizedBox(height: 60),
            
            GlassButton(
              label: 'Valider et Publier',
              isLoading: _isLoading,
              onTap: _handleCreate,
            ).animate().fadeIn(delay: 500.ms).scale(),
          ],
        ),
      ),
    );
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    String? hint,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: Icon(icon, color: AppTheme.primaryColor),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppTheme.primaryColor, width: 2),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            ),
          ),
        ),
      ],
    );
  }
}
