/*
 * @empresa Bigbitbyte
 * @autor Ivan Hernandez Hinojosa
 * @creado 24/noviembre/2026
 * @modificado 24/noviembre/2026
 * @descripción Muestra la invitación, el mapa del salón y el álbum del evento.
 */

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';

const _tolucaFallbackPosition = LatLng(19.2826, -99.6557);

class GuestInvitationScreen extends StatefulWidget {
  const GuestInvitationScreen({
    required this.data,
    required this.qrToken,
    super.key,
  });

  final Map<String, dynamic> data;
  final String qrToken;

  @override
  State<GuestInvitationScreen> createState() => _GuestInvitationScreenState();
}

class _GuestInvitationScreenState extends State<GuestInvitationScreen> {
  int _selectedTabIndex = 0;
  late String _invitationStatus;
  bool _isSubmittingResponse = false;
  String? _rsvpMessage;
  String? _rsvpError;

  Map<String, dynamic> get _guest => _asMap(widget.data['guest']);

  Map<String, dynamic> get _event => _asMap(widget.data['event']);

  Map<String, dynamic> get _venue => _asMap(widget.data['venue']);

  double? get _latitude => _asDouble(_venue['lat']);

  double? get _longitude => _asDouble(_venue['lng']);

  bool get _hasVenueCoordinates => _latitude != null && _longitude != null;

  @override
  void initState() {
    super.initState();
    _invitationStatus =
        (_guest['status'] ?? _guest['invitation_status'] ?? 'pending')
            .toString();
  }

  LatLng get _venuePosition => _hasVenueCoordinates
      ? LatLng(_latitude!, _longitude!)
      : _tolucaFallbackPosition;

  Future<void> _launchGoogleMaps() async {
    final destinationPosition = _venuePosition;
    final coordinates =
        '${destinationPosition.latitude},${destinationPosition.longitude}';
    final nativeUri = Uri.parse(
      'googlemaps://?api=1&destination=$coordinates&travelmode=driving&dir_action=navigate',
    );
    final fallbackUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$coordinates',
    );

    var launched = false;
    try {
      launched = await launchUrl(
        nativeUri,
        mode: LaunchMode.externalApplication,
      );
    } on Exception {
      launched = false;
    }

    if (!launched) {
      try {
        launched = await launchUrl(
          fallbackUri,
          mode: LaunchMode.externalApplication,
        );
      } on Exception {
        launched = false;
      }
    }

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir Google Maps.')),
      );
    }
  }

  Future<void> _respondToInvitation(String status) async {
    if (_isSubmittingResponse || _invitationStatus != 'pending') {
      return;
    }

    setState(() {
      _isSubmittingResponse = true;
      _rsvpError = null;
      _rsvpMessage = null;
    });

    try {
      final response = await context.read<ApiService>().updateGuestStatus(
        widget.qrToken,
        status,
      );
      final guest = _asMap(response['guest']);
      if (!mounted) {
        return;
      }

      setState(() {
        _invitationStatus = (guest['status'] ?? status).toString();
        _rsvpMessage = _invitationStatus == 'confirmed'
            ? 'Gracias por confirmar tu asistencia.'
            : 'Registramos que no podrás asistir.';
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_rsvpMessage!)));
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _rsvpError = error.message);
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _rsvpError = 'No se pudo enviar tu respuesta. Inténtalo de nuevo.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmittingResponse = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final venuePosition = _venuePosition;

    return Scaffold(
      appBar: AppBar(title: const Text('Mi invitación')),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedTabIndex,
          children: [
            _buildInvitationTab(),
            _buildDirectionsTab(venuePosition),
            _buildAlbumTab(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTabIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedTabIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.mail_outline),
            selectedIcon: Icon(Icons.mail),
            label: 'Invitación',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Cómo llegar',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library),
            label: 'Álbum',
          ),
        ],
      ),
    );
  }

  Widget _buildInvitationTab() {
    final eventName = _event['name']?.toString() ?? 'Evento';
    final venueName = _venue['name']?.toString() ?? 'Salón por confirmar';
    final venueAddress = _venue['address']?.toString() ?? '';
    final guestName = _guest['name']?.toString() ?? 'Invitado';
    final guestCategory = _guest['category']?.toString();
    final eventDate = _formatEventDate(_event['date']?.toString());
    final rules = _event['rules']?.toString().trim() ?? '';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ESTÁS INVITADO',
                style: TextStyle(
                  color: Color(0xFF1D4ED8),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                eventName,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: const Color(0xFF0F172A),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Hola, $guestName',
                style: const TextStyle(
                  color: Color(0xFF334155),
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (guestCategory != null && guestCategory.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  guestCategory,
                  style: const TextStyle(color: Color(0xFF64748B)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _DetailCard(
          icon: Icons.calendar_month_outlined,
          title: 'Fecha',
          value: eventDate,
        ),
        const SizedBox(height: 12),
        _DetailCard(
          icon: Icons.location_on_outlined,
          title: venueName,
          value: venueAddress.isEmpty
              ? 'Dirección no disponible'
              : venueAddress,
        ),
        const SizedBox(height: 16),
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reglamento del evento',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  rules.isEmpty ? 'No se especificó un reglamento.' : rules,
                  style: const TextStyle(color: Color(0xFF475569), height: 1.5),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        _buildRsvpControls(),
      ],
    );
  }

  Widget _buildRsvpControls() {
    if (_invitationStatus == 'confirmed') {
      return _RsvpBadge(
        label: 'Asistencia Confirmada',
        color: const Color(0xFF15803D),
        backgroundColor: const Color(0xFFDCFCE7),
        icon: Icons.check_circle,
      );
    }

    if (_invitationStatus == 'rejected') {
      return const _RsvpBadge(
        label: 'Marcaste que no podrás asistir',
        color: Color(0xFFB91C1C),
        backgroundColor: Color(0xFFFEE2E2),
        icon: Icons.cancel,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '¿Podrás acompañarnos?',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _isSubmittingResponse
              ? null
              : () => _respondToInvitation('confirmed'),
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('Confirmar Asistencia'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF15803D),
            disabledBackgroundColor: const Color(0xFF86EFAC),
            minimumSize: const Size.fromHeight(58),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _isSubmittingResponse
              ? null
              : () => _respondToInvitation('rejected'),
          icon: const Icon(Icons.close),
          label: const Text('No podré asistir'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB91C1C),
            disabledBackgroundColor: const Color(0xFFFCA5A5),
            minimumSize: const Size.fromHeight(58),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (_isSubmittingResponse) ...[
          const SizedBox(height: 12),
          const Center(child: CircularProgressIndicator()),
        ],
        if (_rsvpMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            _rsvpMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF15803D)),
          ),
        ],
        if (_rsvpError != null) ...[
          const SizedBox(height: 12),
          Text(
            _rsvpError!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFB91C1C)),
          ),
        ],
      ],
    );
  }

  Widget _buildDirectionsTab(LatLng venuePosition) {
    final venueName = _venue['name']?.toString() ?? 'Salón del evento';
    final venueAddress = _venue['address']?.toString() ?? '';
    final markers = _hasVenueCoordinates
        ? <Marker>{
            Marker(
              markerId: const MarkerId('event-venue'),
              position: venuePosition,
              infoWindow: InfoWindow(title: venueName, snippet: venueAddress),
            ),
          }
        : <Marker>{};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                venueName,
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (venueAddress.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  venueAddress,
                  style: const TextStyle(color: Color(0xFF64748B)),
                ),
              ],
              if (!_hasVenueCoordinates) ...[
                const SizedBox(height: 8),
                const Text(
                  'El salón no incluye coordenadas; se muestra Toluca como referencia.',
                  style: TextStyle(color: Color(0xFFB45309)),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: GoogleMap(
            mapId: '9cb338dac44e1caf2da4e3dd',
            initialCameraPosition: CameraPosition(
              target: venuePosition,
              zoom: _hasVenueCoordinates ? 16 : 12,
            ),
            markers: markers,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: true,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _launchGoogleMaps,
              icon: const Icon(Icons.directions),
              label: const Text('Iniciar viaje en Google Maps'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAlbumTab() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.photo_library_outlined,
              color: Color(0xFF64748B),
              size: 56,
            ),
            const SizedBox(height: 12),
            Text(
              _event['name']?.toString() ?? 'Álbum del evento',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Aún no hay fotos en el álbum.',
              style: TextStyle(color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }
}

class _RsvpBadge extends StatelessWidget {
  const _RsvpBadge({
    required this.label,
    required this.color,
    required this.backgroundColor,
    required this.icon,
  });

  final String label;
  final Color color;
  final Color backgroundColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: const Color(0xFF2563EB)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Map<String, dynamic> _asMap(Object? value) {
  return value is Map<String, dynamic> ? value : <String, dynamic>{};
}

double? _asDouble(Object? value) {
  if (value is num) {
    return value.toDouble();
  }

  if (value is String) {
    return double.tryParse(value);
  }

  return null;
}

String _formatEventDate(String? rawDate) {
  final parsedDate = DateTime.tryParse(rawDate ?? '');
  if (parsedDate == null) {
    return 'Fecha no disponible';
  }

  const months = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  return '${parsedDate.day} de ${months[parsedDate.month - 1]} de ${parsedDate.year}';
}
