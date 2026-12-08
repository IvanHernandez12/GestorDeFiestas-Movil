/*
 * @empresa Bigbitbyte
 * @descripción Pantalla principal del Dueño de Salón con tarjetas de eventos próximos/actuales.
 */

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/organizer_models.dart';
import '../../models/venue_owner_models.dart';
import '../../services/api_service.dart';
import '../../services/organizer_api_service.dart';
import '../../services/organizer_session_service.dart';
import '../../services/venue_owner_api_service.dart';
import '../organizer/organizer_login_screen.dart';
import 'venue_event_detail_screen.dart';

class VenueOwnerEventsScreen extends StatefulWidget {
  const VenueOwnerEventsScreen({required this.session, super.key});

  final OrganizerAuthSession session;

  @override
  State<VenueOwnerEventsScreen> createState() => _VenueOwnerEventsScreenState();
}

class _VenueOwnerEventsScreenState extends State<VenueOwnerEventsScreen> {
  VenueEventsResponse? _data;
  bool _isLoading = true;
  bool _isLoggingOut = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await context
          .read<VenueOwnerApiService>()
          .fetchEvents(widget.session.token);
      if (!mounted) {
        return;
      }
      setState(() => _data = response);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _redirectToLogin(message: error.message);
        return;
      }
      setState(() => _errorMessage = error.message);
    } on Exception {
      if (mounted) {
        setState(() {
          _errorMessage = 'No fue posible cargar los eventos de tu salón.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _logout() async {
    if (_isLoggingOut) {
      return;
    }

    setState(() => _isLoggingOut = true);
    try {
      await context.read<OrganizerApiService>().logout(widget.session.token);
    } on Exception {
      // Limpiamos sesión local aunque falle la petición.
    }

    if (!mounted) {
      return;
    }
    await _redirectToLogin();
  }

  Future<void> _redirectToLogin({String? message}) async {
    await context.read<OrganizerSessionService>().clearSession();
    if (!mounted) {
      return;
    }

    await Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => OrganizerLoginScreen(initialMessage: message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final venueName = _data?.venue.name ?? 'Mi Salón';

    return Scaffold(
      appBar: AppBar(
        title: Text(venueName),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _isLoading || _isLoggingOut ? null : _loadEvents,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: _isLoggingOut ? null : _logout,
            icon: _isLoggingOut
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _data == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _data == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFB91C1C)),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _loadEvents,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    final data = _data;
    if (data == null) {
      return const SizedBox.shrink();
    }

    return RefreshIndicator(
      onRefresh: _loadEvents,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.venue.name,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (data.venue.address.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    data.venue.address,
                    style: const TextStyle(color: Color(0xFF475569)),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  'Capacidad: ${data.venue.capacity} personas',
                  style: const TextStyle(
                    color: Color(0xFF1D4ED8),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (data.events.isEmpty)
            const Card(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No hay eventos próximos programados en tu salón.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            for (final event in data.events) ...[
              Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${event.eventDate} · ${event.eventTime}',
                              style: const TextStyle(
                                color: Color(0xFF1D4ED8),
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            event.category,
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        event.name,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Organizador: ${event.organizerName} · ${event.guestCount} invitados',
                        style: const TextStyle(color: Color(0xFF475569)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Entregas programadas: ${event.scheduledDeliveriesCount}',
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => VenueEventDetailScreen(
                                  session: widget.session,
                                  event: event,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.open_in_new),
                          label: const Text('Extender detalles del evento'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            minimumSize: const Size.fromHeight(48),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}
