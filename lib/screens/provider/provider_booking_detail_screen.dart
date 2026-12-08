/*
 * @empresa Bigbitbyte
 * @descripción Detalle de evento contratado para el Proveedor: chat en vivo, ítems/cotización, entrega y QR.
 */

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models/organizer_models.dart';
import '../../models/provider_models.dart';
import '../../services/api_service.dart';
import '../../services/provider_api_service.dart';

class ProviderBookingDetailScreen extends StatefulWidget {
  const ProviderBookingDetailScreen({
    required this.session,
    required this.bookingId,
    this.enablePolling = true,
    super.key,
  });

  final OrganizerAuthSession session;
  final int bookingId;
  final bool enablePolling;

  @override
  State<ProviderBookingDetailScreen> createState() =>
      _ProviderBookingDetailScreenState();
}

class _ProviderBookingDetailScreenState
    extends State<ProviderBookingDetailScreen> {
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  ProviderBookingDetail? _detail;
  bool _isLoading = true;
  bool _isSendingMessage = false;
  bool _isMutatingItems = false;
  bool _isConfirmingDelivery = false;
  String? _errorMessage;

  String? _selectedDeliveryDate;
  String? _selectedDeliveryTime;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _loadDetail();
    if (widget.enablePolling) {
      _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
        _pollMessages();
      });
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _messageController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final detail = await context
          .read<ProviderApiService>()
          .fetchBookingDetail(widget.session.token, widget.bookingId);
      if (!mounted) {
        return;
      }

      setState(() {
        _detail = detail;
        _selectedDeliveryDate ??=
            detail.booking.deliveryDate ??
            detail.booking.maxDeliveryDate ??
            detail.booking.event.eventDate;
        _selectedDeliveryTime ??= detail.booking.deliveryTime ?? '11:00';
        if (_notesController.text.isEmpty &&
            detail.booking.deliveryNotes != null) {
          _notesController.text = detail.booking.deliveryNotes!;
        }
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _errorMessage = 'No se pudo cargar el detalle de la contratación.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pollMessages() async {
    if (!mounted || _detail == null) {
      return;
    }

    try {
      final messages = await context.read<ProviderApiService>().fetchMessages(
        widget.session.token,
        widget.bookingId,
      );
      if (!mounted || _detail == null) {
        return;
      }

      if (messages.length != _detail!.messages.length) {
        setState(() {
          _detail = ProviderBookingDetail(
            booking: _detail!.booking,
            messages: messages,
          );
        });
      }
    } on Exception {
      // El polling silencioso no interrumpe la vista ante fallos transitorios.
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSendingMessage) {
      return;
    }

    setState(() => _isSendingMessage = true);
    try {
      final message = await context.read<ProviderApiService>().sendMessage(
        widget.session.token,
        widget.bookingId,
        text,
      );
      if (!mounted) {
        return;
      }

      _messageController.clear();
      setState(() {
        if (_detail != null) {
          _detail = ProviderBookingDetail(
            booking: _detail!.booking,
            messages: <ProviderBookingMessage>[..._detail!.messages, message],
          );
        }
      });
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo enviar el mensaje.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSendingMessage = false);
      }
    }
  }

  Future<void> _addCatalogItem(ProviderBooking booking) async {
    final services = booking.provider?.services ?? const <ProviderServiceItem>[];
    if (services.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay servicios en tu catálogo para agregar.'),
        ),
      );
      return;
    }

    var selectedService = services.first;
    var quantity = 1;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Agregar paquete del catálogo'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<ProviderServiceItem>(
                    initialValue: selectedService,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Servicio',
                      border: OutlineInputBorder(),
                    ),
                    items: services
                        .map(
                          (service) => DropdownMenuItem<ProviderServiceItem>(
                            value: service,
                            child: Text(
                              '${service.name} (\$${service.price.toStringAsFixed(2)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selectedService = value);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Cantidad:'),
                      Row(
                        children: [
                          IconButton(
                            onPressed: quantity > 1
                                ? () => setDialogState(() => quantity -= 1)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text(
                            '$quantity',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            onPressed: () => setDialogState(() => quantity += 1),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Agregar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isMutatingItems = true);
    try {
      final updated = await context
          .read<ProviderApiService>()
          .addCatalogBookingItem(
            widget.session.token,
            booking.id,
            providerServiceId: selectedService.id,
            quantity: quantity,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _detail = ProviderBookingDetail(
          booking: updated,
          messages: _detail?.messages ?? const <ProviderBookingMessage>[],
        );
      });
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _isMutatingItems = false);
      }
    }
  }

  Future<void> _addCustomItem(ProviderBooking booking) async {
    final result = await showDialog<_CustomItemFormResult>(
      context: context,
      builder: (_) => const _CustomItemFormDialog(),
    );

    if (result == null || !mounted) {
      return;
    }

    setState(() => _isMutatingItems = true);
    try {
      final updated = await context
          .read<ProviderApiService>()
          .addCustomBookingItem(
            widget.session.token,
            booking.id,
            name: result.name,
            unitPrice: result.price,
            quantity: result.quantity,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _detail = ProviderBookingDetail(
          booking: updated,
          messages: _detail?.messages ?? const <ProviderBookingMessage>[],
        );
      });
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _isMutatingItems = false);
      }
    }
  }

  Future<void> _removeItem(ProviderBooking booking, int itemId) async {
    setState(() => _isMutatingItems = true);
    try {
      final updated = await context
          .read<ProviderApiService>()
          .removeBookingItem(widget.session.token, booking.id, itemId);
      if (!mounted) {
        return;
      }
      setState(() {
        _detail = ProviderBookingDetail(
          booking: updated,
          messages: _detail?.messages ?? const <ProviderBookingMessage>[],
        );
      });
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _isMutatingItems = false);
      }
    }
  }

  Future<void> _pickDeliveryDate(ProviderBooking booking) async {
    final minDate =
        DateTime.tryParse(booking.minDeliveryDate ?? '') ?? DateTime.now();
    final maxDate =
        DateTime.tryParse(booking.maxDeliveryDate ?? '') ??
        DateTime.tryParse(booking.event.eventDate) ??
        minDate.add(const Duration(days: 7));
    final initial =
        DateTime.tryParse(_selectedDeliveryDate ?? '') ?? maxDate;

    final clampedInitial = initial.isBefore(minDate)
        ? minDate
        : (initial.isAfter(maxDate) ? maxDate : initial);

    final picked = await showDatePicker(
      context: context,
      initialDate: clampedInitial,
      firstDate: minDate,
      lastDate: maxDate,
    );
    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      _selectedDeliveryDate = _toIsoDate(picked);
    });
  }

  Future<void> _pickDeliveryTime() async {
    final parts = (_selectedDeliveryTime ?? '11:00').split(':');
    final initialTime = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 11,
      minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );

    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );
    if (picked == null || !mounted) {
      return;
    }

    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() {
      _selectedDeliveryTime = '$hh:$mm';
    });
  }

  Future<void> _confirmDelivery(ProviderBooking booking) async {
    if (_isConfirmingDelivery || booking.noticeExpired) {
      return;
    }

    final date = _selectedDeliveryDate ?? '';
    final time = _selectedDeliveryTime ?? '';
    if (date.isEmpty || time.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona fecha y hora de entrega.'),
        ),
      );
      return;
    }

    setState(() => _isConfirmingDelivery = true);
    try {
      final updated = await context.read<ProviderApiService>().confirmBooking(
        widget.session.token,
        booking.id,
        deliveryDate: date,
        deliveryTime: time,
        deliveryNotes: _notesController.text,
      );
      if (!mounted) {
        return;
      }

      setState(() {
        _detail = ProviderBookingDetail(
          booking: updated,
          messages: _detail?.messages ?? const <ProviderBookingMessage>[],
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Entrega confirmada. El organizador ya puede realizar el pago.',
          ),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _isConfirmingDelivery = false);
      }
    }
  }

  Future<void> _showDeliveryQrDialog(ProviderBooking booking) async {
    final token = booking.qrToken;
    if (!booking.qrEnabled || token == null || token.isEmpty) {
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'QR de Entrega',
            textAlign: TextAlign.center,
          ),
          content: SizedBox(
            width: 260,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: SizedBox(
                    width: 210,
                    height: 210,
                    child: QrImageView(
                      data: token,
                      version: QrVersions.auto,
                      size: 210,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  booking.event.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Entrega: ${booking.deliveryDate ?? ''} ${booking.deliveryTime ?? ''}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final title = detail?.booking.event.name ?? 'Detalle del evento';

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

  Widget _buildBody(ProviderBookingDetail? detail) {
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
              const SizedBox(height: 14),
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

    final booking = detail.booking;
    final event = booking.event;

    return RefreshIndicator(
      onRefresh: _loadDetail,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSummaryCard(booking, event),
          const SizedBox(height: 16),
          _buildQrBlock(booking),
          const SizedBox(height: 16),
          _buildItemsBlock(booking),
          const SizedBox(height: 16),
          _buildDeliveryBlock(booking),
          const SizedBox(height: 16),
          _buildChatBlock(detail.messages),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(ProviderBooking booking, ProviderEventInfo event) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              event.name,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${event.category} · ${event.eventDate} ${event.eventTime} · ${event.guestCount} invitados',
              style: const TextStyle(color: Color(0xFF475569)),
            ),
            const SizedBox(height: 6),
            Text(
              'Organizador: ${event.organizerName}',
              style: const TextStyle(color: Color(0xFF334155)),
            ),
            if (event.venueName != null) ...[
              const SizedBox(height: 4),
              Text(
                'Salón: ${event.venueName}${event.venueAddress != null ? ' (${event.venueAddress})' : ''}',
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      booking.statusLabel,
                      style: const TextStyle(
                        color: Color(0xFF1D4ED8),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '\$${booking.totalAmount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQrBlock(ProviderBooking booking) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'QR de entrega en salón',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: booking.qrEnabled
                  ? () => _showDeliveryQrDialog(booking)
                  : null,
              icon: const Icon(Icons.qr_code_2),
              label: const Text('Mostrar mi QR de entrega'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF15803D),
                minimumSize: const Size.fromHeight(50),
              ),
            ),
            if (!booking.qrEnabled && booking.qrReason != null) ...[
              const SizedBox(height: 8),
              Text(
                booking.qrReason!,
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildItemsBlock(ProviderBooking booking) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Paquetes y conceptos cotizados',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            for (final item in booking.items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${item.quantity} × \$${item.unitPrice.toStringAsFixed(2)} = \$${item.subtotal.toStringAsFixed(2)}',
                ),
                trailing: (booking.canEditItems && booking.items.length > 1)
                    ? IconButton(
                        tooltip: 'Eliminar concepto',
                        onPressed: _isMutatingItems
                            ? null
                            : () => _removeItem(booking, item.id),
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Color(0xFFB91C1C),
                        ),
                      )
                    : null,
              ),
            if (booking.canEditItems) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isMutatingItems
                        ? null
                        : () => _addCatalogItem(booking),
                    icon: const Icon(Icons.add_shopping_cart_outlined),
                    label: const Text('Del catálogo'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isMutatingItems
                        ? null
                        : () => _addCustomItem(booking),
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text('Cotización especial'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryBlock(ProviderBooking booking) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Acuerdo de entrega y confirmación',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (booking.noticeDeadline != null) ...[
              const SizedBox(height: 6),
              Text(
                'Fecha límite de aviso (1 semana antes): ${booking.noticeDeadline}',
                style: TextStyle(
                  color: booking.noticeExpired
                      ? const Color(0xFFB91C1C)
                      : const Color(0xFF64748B),
                  fontSize: 13,
                  fontWeight: booking.noticeExpired
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            ],
            if (booking.noticeExpired) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'El plazo límite de confirmación ya expiró para este evento.',
                  style: TextStyle(
                    color: Color(0xFFB91C1C),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: booking.noticeExpired
                        ? null
                        : () => _pickDeliveryDate(booking),
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(_selectedDeliveryDate ?? 'Fecha'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        booking.noticeExpired ? null : _pickDeliveryTime,
                    icon: const Icon(Icons.access_time),
                    label: Text(_selectedDeliveryTime ?? 'Hora'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesController,
              enabled: !booking.noticeExpired && !_isConfirmingDelivery,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notas de entrega (opcional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: (booking.noticeExpired || _isConfirmingDelivery)
                  ? null
                  : () => _confirmDelivery(booking),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                minimumSize: const Size.fromHeight(48),
              ),
              child: _isConfirmingDelivery
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Confirmar entrega y paquete'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatBlock(List<ProviderBookingMessage> messages) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Chat con el organizador',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (messages.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Aún no hay mensajes. Escribe al organizador para acordar detalles.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              )
            else
              Column(
                children: [
                  for (final message in messages)
                    Align(
                      alignment: message.isFromProvider
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        constraints: const BoxConstraints(maxWidth: 280),
                        decoration: BoxDecoration(
                          color: message.isFromProvider
                              ? const Color(0xFF2563EB)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              message.senderName,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: message.isFromProvider
                                    ? const Color(0xFFDBEAFE)
                                    : const Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              message.body,
                              style: TextStyle(
                                color: message.isFromProvider
                                    ? Colors.white
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                            if (message.createdAt.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                message.createdAt,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: message.isFromProvider
                                      ? const Color(0xFFBFDBFE)
                                      : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    enabled: !_isSendingMessage,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: const InputDecoration(
                      hintText: 'Escribe un mensaje...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _isSendingMessage ? null : _sendMessage,
                  icon: _isSendingMessage
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _toIsoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

class _CustomItemFormResult {
  const _CustomItemFormResult({
    required this.name,
    required this.price,
    required this.quantity,
  });

  final String name;
  final double price;
  final int quantity;
}

class _CustomItemFormDialog extends StatefulWidget {
  const _CustomItemFormDialog();

  @override
  State<_CustomItemFormDialog> createState() => _CustomItemFormDialogState();
}

class _CustomItemFormDialogState extends State<_CustomItemFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cotización especial'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Concepto',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Ingresa el concepto.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Precio unitario (MXN)',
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
                controller: _quantityController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Cantidad',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final parsed = int.tryParse(value?.trim() ?? '');
                  if (parsed == null || parsed < 1) {
                    return 'Cantidad mínima: 1.';
                  }
                  return null;
                },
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
                _CustomItemFormResult(
                  name: _nameController.text.trim(),
                  price: double.tryParse(_priceController.text.trim()) ?? 0,
                  quantity:
                      int.tryParse(_quantityController.text.trim()) ?? 1,
                ),
              );
            }
          },
          child: const Text('Agregar'),
        ),
      ],
    );
  }
}
