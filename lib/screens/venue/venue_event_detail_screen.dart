/*
 * @empresa Bigbitbyte
 * @descripción Detalle de evento para Dueño de Salón: entregas + escáner QR de proveedores y plano 2D.
 */

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/organizer_models.dart';
import '../../models/venue_owner_models.dart';
import '../../services/api_service.dart';
import '../../services/venue_owner_api_service.dart';
import '../../widgets/venue_floor_plan_viewer.dart';
import '../scanner_screen.dart';

typedef PickProviderQrFn = Future<String?> Function(BuildContext context);

class VenueEventDetailScreen extends StatefulWidget {
  const VenueEventDetailScreen({
    required this.session,
    required this.event,
    this.pickProviderQr,
    super.key,
  });

  final OrganizerAuthSession session;
  final VenueOwnerEvent event;
  final PickProviderQrFn? pickProviderQr;

  @override
  State<VenueEventDetailScreen> createState() => _VenueEventDetailScreenState();
}

class _VenueEventDetailScreenState extends State<VenueEventDetailScreen> {
  VenueEventDetail? _detail;
  bool _isLoading = true;
  bool _isScanning = false;
  String? _errorMessage;
  int _selectedSegment = 0;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final detail = await context
          .read<VenueOwnerApiService>()
          .fetchEventDetail(widget.session.token, widget.event.id);
      if (!mounted) {
        return;
      }
      setState(() => _detail = detail);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _errorMessage = 'No se pudo cargar el detalle del evento.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _scanProviderQr() async {
    if (_isScanning) {
      return;
    }

    final rawScanned = widget.pickProviderQr != null
        ? await widget.pickProviderQr!(context)
        : await Navigator.of(context).push<String>(
            MaterialPageRoute<String>(builder: (_) => const ScannerScreen()),
          );

    if (rawScanned == null || rawScanned.trim().isEmpty || !mounted) {
      return;
    }

    final qrToken = extractQrUuid(rawScanned) ?? rawScanned.trim();
    final api = context.read<VenueOwnerApiService>();
    setState(() => _isScanning = true);

    try {
      final result = await api.scanProviderQr(
        widget.session.token,
        widget.event.id,
        qrToken,
      );
      if (!mounted) {
        return;
      }
      setState(() => _isScanning = false);

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Color(0xFF15803D)),
                SizedBox(width: 8),
                Expanded(child: Text('Entrega validada')),
              ],
            ),
            content: Text(result.message),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF15803D),
                ),
                child: const Text('Aceptar'),
              ),
            ],
          );
        },
      );

      if (mounted) {
        await _loadDetail();
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _isScanning = false);
        await showDialog<void>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.error_outline, color: Color(0xFFB91C1C)),
                  SizedBox(width: 8),
                  Expanded(child: Text('No se pudo validar el QR')),
                ],
              ),
              content: Text(error.message),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Entendido'),
                ),
              ],
            );
          },
        );
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No fue posible conectar con el servidor.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final title = detail?.event.name ?? widget.event.name;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _isLoading ? null : _loadDetail,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(child: _buildBody(detail)),
    );
  }

  Widget _buildBody(VenueEventDetail? detail) {
    if (_isLoading && detail == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && detail == null) {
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
                onPressed: _loadDetail,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    if (detail == null) {
      return const SizedBox.shrink();
    }

    if (!detail.detailsAvailable) {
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
                    Icons.lock_outline,
                    color: Color(0xFFB45309),
                    size: 56,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Detalles aún no disponibles',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    detail.message ??
                        'Disponible únicamente a partir de 1 semana antes del evento (${detail.detailsAvailableFrom}).',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment<int>(
                value: 0,
                icon: Icon(Icons.local_shipping_outlined),
                label: Text('Proveedores y QR'),
              ),
              ButtonSegment<int>(
                value: 1,
                icon: Icon(Icons.table_restaurant_outlined),
                label: Text('Acomodo de mesas'),
              ),
            ],
            selected: <int>{_selectedSegment},
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) {
                setState(() => _selectedSegment = selection.first);
              }
            },
          ),
        ),
        Expanded(
          child: _selectedSegment == 0
              ? _buildProvidersDeliveriesView(detail.deliveries)
              : _buildLayoutView(detail.layout),
        ),
      ],
    );
  }

  Widget _buildProvidersDeliveriesView(List<VenueDeliveryItem> deliveries) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: deliveries.isEmpty
              ? RefreshIndicator(
                  onRefresh: _loadDetail,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    children: const [
                      SizedBox(height: 36),
                      Card(
                        color: Colors.white,
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No hay entregas de proveedores programadas para este evento.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadDetail,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: deliveries.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final delivery = deliveries[index];
                      return Card(
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      delivery.providerName,
                                      style: const TextStyle(
                                        color: Color(0xFF0F172A),
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: delivery.isDelivered
                                          ? const Color(0xFFDCFCE7)
                                          : const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      delivery.statusLabel,
                                      style: TextStyle(
                                        color: delivery.isDelivered
                                            ? const Color(0xFF15803D)
                                            : const Color(0xFF1D4ED8),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (delivery.category.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  delivery.category,
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              if (delivery.services.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  delivery.services.join(' · '),
                                  style: const TextStyle(
                                    color: Color(0xFF334155),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.schedule,
                                    size: 16,
                                    color: Color(0xFF2563EB),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Entrega: ${delivery.deliveryDate ?? 'Por definir'} ${delivery.deliveryTime ?? ''}',
                                    style: const TextStyle(
                                      color: Color(0xFF0F172A),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              if (delivery.deliveryNotes != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Notas: ${delivery.deliveryNotes}',
                                  style: const TextStyle(
                                    color: Color(0xFF475569),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              if (delivery.deliveredAt != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Validado: ${delivery.deliveredAt}',
                                  style: const TextStyle(
                                    color: Color(0xFF15803D),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: FilledButton.icon(
            onPressed: _isScanning ? null : _scanProviderQr,
            icon: _isScanning
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.qr_code_scanner_rounded),
            label: Text(
              _isScanning ? 'Validando QR...' : 'Escanear QR de proveedor',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLayoutView(VenueEventLayout? layout) {
    if (layout == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'El organizador aún no ha configurado el acomodo de mesas.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF64748B)),
          ),
        ),
      );
    }

    return VenueFloorPlanViewer(layout: layout);
  }
}
