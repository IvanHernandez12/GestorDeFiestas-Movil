/*
 * @empresa Bigbitbyte
 * @descripción Listado sincronizado de eventos del organizador clasificado por etapa y permisos.
 */

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/organizer_models.dart';
import '../../services/api_service.dart';
import '../../services/organizer_api_service.dart';
import '../../services/organizer_session_service.dart';
import 'organizer_event_album_screen.dart';
import 'organizer_event_day_screen.dart';
import 'organizer_login_screen.dart';

class OrganizerEventsScreen extends StatefulWidget {
  const OrganizerEventsScreen({required this.session, super.key});

  final OrganizerAuthSession session;

  @override
  State<OrganizerEventsScreen> createState() => _OrganizerEventsScreenState();
}

class _OrganizerEventsScreenState extends State<OrganizerEventsScreen> {
  List<OrganizerEvent> _events = const <OrganizerEvent>[];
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
      final events = await context.read<OrganizerApiService>().fetchEvents(
        widget.session.token,
      );
      if (!mounted) {
        return;
      }
      setState(() => _events = events);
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
          _errorMessage = 'No fue posible conectar con el servidor.';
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
      // Aunque falle la red al cerrar sesión, limpiamos el token local.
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
    final partition = OrganizerEventsPartition.fromEvents(_events);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis eventos'),
        actions: [
          IconButton(
            tooltip: 'Actualizar eventos',
            onPressed: _isLoading || _isLoggingOut ? null : _loadEvents,
            icon: _isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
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
      body: SafeArea(child: _buildBody(partition)),
    );
  }

  Widget _buildBody(OrganizerEventsPartition partition) {
    if (_isLoading && _events.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _events.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: Color(0xFFB91C1C),
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _loadEvents,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadEvents,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.admin_panel_settings_outlined,
                  color: Color(0xFF2563EB),
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hola, ${widget.session.user.name}',
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (widget.session.user.email.isNotEmpty)
                        Text(
                          widget.session.user.email,
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Color(0xFFB91C1C)),
            ),
          ],
          if (partition.isEmpty) ...[
            const SizedBox(height: 36),
            const Card(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.event_note_outlined,
                      color: Color(0xFF64748B),
                      size: 48,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No tienes eventos disponibles por mostrar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (partition.todayActive.isNotEmpty) ...[
            const SizedBox(height: 22),
            const _SectionTitle(
              title: 'Evento de Hoy',
              subtitle: 'Control de asistencia y escaneo QR',
            ),
            const SizedBox(height: 10),
            for (final event in partition.todayActive) ...[
              _TodayEventCard(
                event: event,
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => OrganizerEventDayScreen(
                      session: widget.session,
                      event: event,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
          if (partition.upcomingPlanning.isNotEmpty) ...[
            const SizedBox(height: 22),
            const _SectionTitle(
              title: 'Eventos Próximos',
              subtitle: 'El escaneo QR se habilitará el día del evento',
            ),
            const SizedBox(height: 10),
            for (final event in partition.upcomingPlanning) ...[
              _LockedPlanningEventCard(event: event),
              const SizedBox(height: 10),
            ],
          ],
          if (partition.pastWithAlbum.isNotEmpty) ...[
            const SizedBox(height: 22),
            const _SectionTitle(
              title: 'Eventos Pasados con Álbum',
              subtitle: 'Acceso directo a las fotografías del evento',
            ),
            const SizedBox(height: 10),
            for (final event in partition.pastWithAlbum) ...[
              _PastAlbumEventCard(
                event: event,
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => OrganizerEventAlbumScreen(
                      session: widget.session,
                      event: event,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
        ),
      ],
    );
  }
}

class _TodayEventCard extends StatelessWidget {
  const _TodayEventCard({required this.event, required this.onTap});

  final OrganizerEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF3B82F6), width: 1.5),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  color: Color(0xFF15803D),
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.name,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_formatOrganizerDate(event.eventDate)} · ${event.guestCount} invitados',
                      style: const TextStyle(color: Color(0xFF475569)),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Tocar para abrir lista y escáner QR',
                      style: TextStyle(
                        color: Color(0xFF2563EB),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFF2563EB)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LockedPlanningEventCard extends StatelessWidget {
  const _LockedPlanningEventCard({required this.event});

  final OrganizerEvent event;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFF8FAFC),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.lock_outline,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.name,
                    style: const TextStyle(
                      color: Color(0xFF334155),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatOrganizerDate(event.eventDate),
                    style: const TextStyle(color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    event.countdownLabel(),
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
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

class _PastAlbumEventCard extends StatelessWidget {
  const _PastAlbumEventCard({required this.event, required this.onTap});

  final OrganizerEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.photo_library_outlined,
                  color: Color(0xFF2563EB),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.name,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatOrganizerDate(event.eventDate),
                      style: const TextStyle(color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFF64748B)),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatOrganizerDate(String rawDate) {
  final parsed = DateTime.tryParse(rawDate.trim());
  if (parsed == null) {
    return rawDate.isEmpty ? 'Fecha por confirmar' : rawDate;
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

  return '${parsed.day} de ${months[parsed.month - 1]} de ${parsed.year}';
}
