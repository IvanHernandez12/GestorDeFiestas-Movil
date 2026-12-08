/*
 * @empresa Bigbitbyte
 * @descripción Panel principal del Proveedor con menú estricto de 2 opciones: Próximos eventos y Mis servicios.
 */

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/organizer_models.dart';
import '../../models/provider_models.dart';
import '../../services/api_service.dart';
import '../../services/organizer_api_service.dart';
import '../../services/organizer_session_service.dart';
import '../../services/provider_api_service.dart';
import '../organizer/organizer_login_screen.dart';
import 'provider_booking_detail_screen.dart';

class ProviderHomeScreen extends StatefulWidget {
  const ProviderHomeScreen({required this.session, super.key});

  final OrganizerAuthSession session;

  @override
  State<ProviderHomeScreen> createState() => _ProviderHomeScreenState();
}

class _ProviderHomeScreenState extends State<ProviderHomeScreen> {
  int _selectedIndex = 0;

  List<ProviderBooking> _bookings = const <ProviderBooking>[];
  bool _isLoadingBookings = true;
  String? _bookingsError;

  List<ProviderServiceItem> _services = const <ProviderServiceItem>[];
  ProviderProfile? _profile;
  bool _isLoadingServices = true;
  String? _servicesError;

  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    _loadBookings();
    _loadServices();
  }

  Future<void> _loadBookings() async {
    setState(() {
      _isLoadingBookings = true;
      _bookingsError = null;
    });

    try {
      final bookings = await context
          .read<ProviderApiService>()
          .fetchBookings(widget.session.token);
      if (!mounted) {
        return;
      }
      setState(() => _bookings = bookings);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _redirectToLogin(message: error.message);
        return;
      }
      setState(() => _bookingsError = error.message);
    } on Exception {
      if (mounted) {
        setState(() {
          _bookingsError = 'No fue posible cargar tus próximos eventos.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingBookings = false);
      }
    }
  }

  Future<void> _loadServices() async {
    setState(() {
      _isLoadingServices = true;
      _servicesError = null;
    });

    try {
      final api = context.read<ProviderApiService>();
      final services = await api.fetchServices(widget.session.token);
      ProviderProfile? profile;
      try {
        profile = await api.fetchProfile(widget.session.token);
      } on Exception {
        profile = null;
      }

      if (!mounted) {
        return;
      }
      setState(() {
        _services = services;
        _profile = profile;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _redirectToLogin(message: error.message);
        return;
      }
      setState(() => _servicesError = error.message);
    } on Exception {
      if (mounted) {
        setState(() {
          _servicesError = 'No fue posible cargar tus servicios y precios.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingServices = false);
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
      // Limpiamos sesión local incluso si la red falla.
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

  Future<void> _openServiceForm({ProviderServiceItem? existing}) async {
    final result = await showDialog<_ServiceFormResult>(
      context: context,
      builder: (_) => _ServiceFormDialog(
        existing: existing,
        defaultCategory: _profile?.category ?? '',
      ),
    );

    if (result == null || !mounted) {
      return;
    }

    try {
      final api = context.read<ProviderApiService>();
      if (existing == null) {
        await api.createService(
          widget.session.token,
          name: result.name,
          category: result.category,
          price: result.price,
          description: result.description,
          isActive: result.isActive,
        );
      } else {
        await api.updateService(
          widget.session.token,
          existing.id,
          name: result.name,
          category: result.category,
          price: result.price,
          description: result.description,
          isActive: result.isActive,
        );
      }
      if (!mounted) {
        return;
      }
      await _loadServices();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              existing == null
                  ? 'Servicio registrado correctamente.'
                  : 'Servicio actualizado correctamente.',
            ),
          ),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No fue posible guardar el servicio.'),
          ),
        );
      }
    }
  }

  Future<void> _toggleServiceActive(
    ProviderServiceItem service,
    bool value,
  ) async {
    try {
      await context.read<ProviderApiService>().updateService(
        widget.session.token,
        service.id,
        name: service.name,
        category: service.category,
        price: service.price,
        description: service.description,
        isActive: value,
      );
      if (mounted) {
        await _loadServices();
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _deleteService(ProviderServiceItem service) async {
    try {
      await context.read<ProviderApiService>().deleteService(
        widget.session.token,
        service.id,
      );
      if (mounted) {
        await _loadServices();
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _selectedIndex == 0
        ? 'Próximos eventos'
        : 'Mis servicios y precios';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _selectedIndex == 0 ? _loadBookings : _loadServices,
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
      body: SafeArea(
        child: _selectedIndex == 0 ? _buildBookingsTab() : _buildServicesTab(),
      ),
      floatingActionButton: _selectedIndex == 1
          ? FloatingActionButton.extended(
              onPressed: () => _openServiceForm(),
              icon: const Icon(Icons.add),
              label: const Text('Nuevo servicio'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note),
            label: 'Próximos eventos',
          ),
          NavigationDestination(
            icon: Icon(Icons.design_services_outlined),
            selectedIcon: Icon(Icons.design_services),
            label: 'Mis servicios y precios',
          ),
        ],
      ),
    );
  }

  Widget _buildBookingsTab() {
    if (_isLoadingBookings && _bookings.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_bookingsError != null && _bookings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _bookingsError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFB91C1C)),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _loadBookings,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    if (_bookings.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadBookings,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: const [
            SizedBox(height: 48),
            Card(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.event_available_outlined,
                      size: 48,
                      color: Color(0xFF64748B),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No tienes eventos contratados todavía.',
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
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadBookings,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _bookings.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final booking = _bookings[index];
          final event = booking.event;

          return Card(
            color: Colors.white,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => ProviderBookingDetailScreen(
                      session: widget.session,
                      bookingId: booking.id,
                    ),
                  ),
                );
                if (mounted) {
                  _loadBookings();
                }
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  event.name,
                                  style: const TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (booking.unreadCount > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDC2626),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${booking.unreadCount} nuevo${booking.unreadCount == 1 ? '' : 's'}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${event.category} · ${event.eventDate} ${event.eventTime}',
                            style: const TextStyle(color: Color(0xFF475569)),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Cliente: ${event.organizerName}${event.venueName != null ? ' · ${event.venueName}' : ''}',
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            booking.itemsSummary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF334155),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    booking.statusLabel,
                                    style: const TextStyle(
                                      color: Color(0xFF1D4ED8),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '\$${booking.totalAmount.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: Color(0xFF2563EB),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildServicesTab() {
    if (_isLoadingServices && _services.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_servicesError != null && _services.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _servicesError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFB91C1C)),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _loadServices,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadServices,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          if (_profile != null)
            Card(
              color: const Color(0xFFEFF6FF),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _profile!.name,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_profile!.category} · Precio base \$${_profile!.price.toStringAsFixed(2)}',
                      style: const TextStyle(color: Color(0xFF334155)),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          for (final service in _services) ...[
            Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            service.name,
                            style: const TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Text(
                          '\$${service.price.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Color(0xFF15803D),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    if (service.category.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        service.category,
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (service.description != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        service.description!,
                        style: const TextStyle(color: Color(0xFF475569)),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Switch(
                          value: service.isActive,
                          onChanged: (val) =>
                              _toggleServiceActive(service, val),
                        ),
                        Text(
                          service.isActive ? 'Activo' : 'Inactivo',
                          style: const TextStyle(color: Color(0xFF475569)),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Editar servicio',
                          onPressed: () => _openServiceForm(existing: service),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Eliminar servicio',
                          onPressed: () => _deleteService(service),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Color(0xFFB91C1C),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _ServiceFormResult {
  const _ServiceFormResult({
    required this.name,
    required this.category,
    required this.price,
    required this.description,
    required this.isActive,
  });

  final String name;
  final String category;
  final double price;
  final String description;
  final bool isActive;
}

class _ServiceFormDialog extends StatefulWidget {
  const _ServiceFormDialog({
    required this.defaultCategory,
    this.existing,
  });

  final ProviderServiceItem? existing;
  final String defaultCategory;

  @override
  State<_ServiceFormDialog> createState() => _ServiceFormDialogState();
}

class _ServiceFormDialogState extends State<_ServiceFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _priceCtrl;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _categoryCtrl = TextEditingController(
      text: existing?.category ?? widget.defaultCategory,
    );
    _descCtrl = TextEditingController(text: existing?.description ?? '');
    _priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(0) : '',
    );
    _isActive = existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Nuevo servicio' : 'Editar servicio',
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nombre del servicio o paquete',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Ingresa el nombre.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _categoryCtrl,
                decoration: const InputDecoration(
                  labelText: 'Categoría',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Precio (MXN)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final parsed = double.tryParse(value?.trim() ?? '');
                  if (parsed == null || parsed < 1) {
                    return 'Ingresa un precio válido.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Disponible para contratar'),
                value: _isActive,
                onChanged: (val) => setState(() => _isActive = val),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.of(context).pop(
                _ServiceFormResult(
                  name: _nameCtrl.text,
                  category: _categoryCtrl.text,
                  price: double.tryParse(_priceCtrl.text.trim()) ?? 0.0,
                  description: _descCtrl.text,
                  isActive: _isActive,
                ),
              );
            }
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
