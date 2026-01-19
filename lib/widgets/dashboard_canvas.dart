import 'package:flutter/material.dart';
import 'dashboard_widget_container.dart';

class DashboardCanvasWidget extends StatelessWidget {
  final List<Map<String, dynamic>> widgets;
  final double cellWidth;
  final double rowHeight;
  final void Function(String widgetId, Map<String, dynamic> partial) onUpdate;
  final void Function(String widgetId) onDelete;

  final String? selectedWidgetId;
  final void Function(String widgetId) onSelect;
  final VoidCallback? onDeselectAll;
  final void Function(String widgetId)? onUpdateEnd;

  const DashboardCanvasWidget({
    super.key,
    required this.widgets,
    required this.cellWidth,
    required this.rowHeight,
    required this.onUpdate,
    required this.onDelete,
    required this.selectedWidgetId,
    required this.onSelect,
    this.onDeselectAll,
    this.onUpdateEnd,
  });

  @override
  Widget build(BuildContext context) {
    final maxRow = _calcMaxRow();
    final canvasHeight = (maxRow + 4) * rowHeight;

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          onDeselectAll?.call();
        },
        child: SizedBox(
          width: double.infinity,
          height: canvasHeight,
          child: Stack(
            children: [
              if (selectedWidgetId != null)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _GridPainter(
                      cellWidth: cellWidth,
                      rowHeight: rowHeight,
                    ),
                  ),
                ),
              ...widgets.map((w) {
                final id = (w['id'] ?? '') as String;
                final x = ((w['x'] ?? 0) as num).toDouble();
                final y = ((w['y'] ?? 0) as num).toDouble();
                final wCols = ((w['w'] ?? 1) as num).toDouble();
                final hRows = ((w['h'] ?? 1) as num).toDouble();

                final left = x * cellWidth;
                final top = y * rowHeight;
                final width = (wCols * cellWidth) - 8;
                final height = (hRows * rowHeight) - 8;

                return Positioned(
                  left: left,
                  top: top,
                  width: width > 20 ? width : cellWidth,
                  height: height > 24 ? height : rowHeight,
                  child: DashboardWidgetContainer(
                    widgetData: Map<String, dynamic>.from(w),
                    cellWidth: cellWidth,
                    rowHeight: rowHeight,
                    isSelected: selectedWidgetId == id,
                    onSelect: () => onSelect(id),
                    onUpdate: (newData) {
                      onUpdate(id, newData);
                    },
                    onDelete: () {
                      onDelete(id);
                    },
                    onUpdateEnd: () {
                      onUpdateEnd?.call(id);
                    },
                  ),
                );
              }).toList(),
            ],
          ),
        ),
      ),
    );
  }

  int _calcMaxRow() {
    var maxRow = 0.0;
    for (final w in widgets) {
      final y = ((w['y'] ?? 0) as num).toDouble();
      final h = ((w['h'] ?? 1) as num).toDouble();
      maxRow = maxRow < (y + h) ? (y + h) : maxRow;
    }
    return maxRow.ceil();
  }
}

class _GridPainter extends CustomPainter {
  final double cellWidth;
  final double rowHeight;

  _GridPainter({
    required this.cellWidth,
    required this.rowHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withOpacity(0.05)
      ..strokeWidth = 1;

    for (double x = 0; x <= size.width; x += cellWidth) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        paint,
      );
    }

    for (double y = 0; y <= size.height; y += rowHeight) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}