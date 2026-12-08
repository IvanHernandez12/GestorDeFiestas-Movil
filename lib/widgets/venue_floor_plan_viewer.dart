/*
 * @empresa Bigbitbyte
 * @descripción Visor 2D interactivo de solo lectura del acomodo de espacios, mesas y sillas.
 */

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/organizer_models.dart';
import '../models/venue_owner_models.dart';

class VenueFloorPlanViewer extends StatefulWidget {
  const VenueFloorPlanViewer({required this.layout, super.key});

  final VenueEventLayout layout;

  @override
  State<VenueFloorPlanViewer> createState() => _VenueFloorPlanViewerState();
}

class _VenueFloorPlanViewerState extends State<VenueFloorPlanViewer> {
  int _selectedFloor = 1;

  double _computeCanvasHeight(
    List<FloorPlanSpace> spaces,
    List<FloorPlanTable> tables,
  ) {
    var maxBottom = 650.0;
    for (final space in spaces) {
      final bottom = space.positionY + space.height / 2 + 60;
      if (bottom > maxBottom) {
        maxBottom = bottom;
      }
    }
    for (final table in tables) {
      final bottom = table.positionY + table.height / 2 + 60;
      if (bottom > maxBottom) {
        maxBottom = bottom;
      }
    }
    return maxBottom.clamp(500.0, 3000.0);
  }

  void _showGuestSeatDetails(
    BuildContext context,
    FloorPlanTable table,
    int seatNumber,
    FloorPlanGuest? guest,
  ) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mesa ${table.tableNumber} · Silla $seatNumber',
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                if (guest != null) ...[
                  Text(
                    guest.name,
                    style: const TextStyle(
                      color: Color(0xFF1D4ED8),
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (guest.categoryName != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Categoría: ${guest.categoryName}',
                      style: const TextStyle(color: Color(0xFF475569)),
                    ),
                  ],
                ] else
                  const Text(
                    'Asiento disponible (sin invitado asignado).',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final visibleSpaces = layout.spaces
        .where((s) => !layout.isTwoFloors || s.floor == _selectedFloor)
        .where((s) => s.positionX > 0 || s.positionY > 0)
        .toList(growable: false);
    final visibleTables = layout.tables
        .where((t) => !layout.isTwoFloors || t.floor == _selectedFloor)
        .where((t) => t.positionX > 0 || t.positionY > 0)
        .toList(growable: false);

    final canvasWidth = layout.canvasWidth > 0 ? layout.canvasWidth : 900.0;
    final canvasHeight = _computeCanvasHeight(visibleSpaces, visibleTables);

    final guestsByTableSeat = <String, FloorPlanGuest>{};
    for (final guest in layout.guests) {
      if (guest.seatNumber != null) {
        guestsByTableSeat['${guest.tableId}:${guest.seatNumber}'] = guest;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Plano 2D (${visibleTables.length} mesas · ${layout.guests.length} asignados)',
                  style: const TextStyle(
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (layout.isTwoFloors)
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment<int>(value: 1, label: Text('P1')),
                    ButtonSegment<int>(value: 2, label: Text('P2')),
                  ],
                  selected: <int>{_selectedFloor},
                  onSelectionChanged: (selection) {
                    if (selection.isNotEmpty) {
                      setState(() => _selectedFloor = selection.first);
                    }
                  },
                ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Pellizca para hacer zoom y toca cualquier silla para ver quién está sentado.',
            style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: InteractiveViewer(
                constrained: false,
                minScale: 0.35,
                maxScale: 3.5,
                boundaryMargin: const EdgeInsets.all(80),
                child: SizedBox(
                  width: canvasWidth,
                  height: canvasHeight,
                  child: CustomPaint(
                    painter: const _GridPainter(),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (final space in visibleSpaces)
                          Positioned(
                            left: space.positionX - space.width / 2,
                            top: space.positionY - space.height / 2,
                            width: space.width,
                            height: space.height,
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0E7FF),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF6366F1),
                                  width: 1.5,
                                ),
                              ),
                              padding: const EdgeInsets.all(4),
                              child: Text(
                                space.name,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF312E81),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        for (final table in visibleTables)
                          ..._buildTableAndSeats(
                            context,
                            table,
                            guestsByTableSeat,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildTableAndSeats(
    BuildContext context,
    FloorPlanTable table,
    Map<String, FloorPlanGuest> guestsByTableSeat,
  ) {
    final widgets = <Widget>[];
    final tableBorderColor = Color(
      parseHexColorValue(table.guestCategoryColor) ?? 0xFF334155,
    );

    widgets.add(
      Positioned(
        left: table.positionX - table.width / 2,
        top: table.positionY - table.height / 2,
        width: table.width,
        height: table.height,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: table.isRound ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: table.isRound ? null : BorderRadius.circular(10),
            border: Border.all(color: tableBorderColor, width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 4,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'M${table.tableNumber}',
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              if (table.guestCategoryName != null)
                Text(
                  table.guestCategoryName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tableBorderColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    const seatSize = 18.0;
    final rx = table.width / 2 + 16;
    final ry = table.height / 2 + 16;
    final capacity = math.max(table.capacity, 1);

    for (var seatNum = 1; seatNum <= capacity; seatNum++) {
      final angle = -math.pi / 2 + (2 * math.pi * (seatNum - 1)) / capacity;
      final seatCenterX = table.positionX + rx * math.cos(angle);
      final seatCenterY = table.positionY + ry * math.sin(angle);
      final guest = guestsByTableSeat['${table.id}:$seatNum'];
      final isOccupied = guest != null;
      final seatColor = isOccupied
          ? Color(parseHexColorValue(guest.categoryColor) ?? 0xFF2563EB)
          : const Color(0xFFE2E8F0);

      widgets.add(
        Positioned(
          left: seatCenterX - seatSize / 2,
          top: seatCenterY - seatSize / 2,
          width: seatSize,
          height: seatSize,
          child: GestureDetector(
            onTap: () => _showGuestSeatDetails(context, table, seatNum, guest),
            child: Tooltip(
              message: isOccupied
                  ? '${guest.name} (Mesa ${table.tableNumber}, Silla $seatNum)'
                  : 'Mesa ${table.tableNumber}, Silla $seatNum (Disponible)',
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: seatColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isOccupied ? Colors.white : const Color(0xFF94A3B8),
                    width: 1.2,
                  ),
                ),
                child: Text(
                  '$seatNum',
                  style: TextStyle(
                    color: isOccupied ? Colors.white : const Color(0xFF475569),
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return widgets;
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1;

    const step = 40.0;
    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
