import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

/// A draggable, resizable container for dashboard widgets with support for:
/// - Drag and drop repositioning
/// - Resize handles
/// - Multiple widget types: Note, Timer, Chart, Checklist
/// - Long-press editing with customizable dialogs
/// - Color and configuration customization
class DashboardWidgetContainer extends StatefulWidget {
  final Map<String, dynamic> widgetData;
  final double cellWidth;
  final double rowHeight;
  final Function(Map<String, dynamic> newData) onUpdate;
  final VoidCallback onDelete;

  final bool isSelected;
  final VoidCallback onSelect;

  final VoidCallback? onUpdateEnd;

  const DashboardWidgetContainer({
    super.key,
    required this.widgetData,
    required this.cellWidth,
    required this.rowHeight,
    required this.onUpdate,
    required this.onDelete,
    required this.isSelected,
    required this.onSelect,
    this.onUpdateEnd,
  });

  @override
  State<DashboardWidgetContainer> createState() =>
      _DashboardWidgetContainerState();
}

class _DashboardWidgetContainerState extends State<DashboardWidgetContainer> {
  Offset? _dragStart;
  late double _startX, _startY;

  Offset? _resizeStart;
  late double _startW, _startH;

  DateTime _lastUpdate = DateTime.now();

  double _snap(double value) {
    return value.roundToDouble();
  }

  void _onPanStart(DragStartDetails d) {
    _dragStart = d.globalPosition;
    _startX = (widget.widgetData['x'] as num).toDouble();
    _startY = (widget.widgetData['y'] as num).toDouble();

    widget.onUpdateEnd?.call();
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_dragStart == null) return;

    final dx = d.globalPosition.dx - _dragStart!.dx;
    final dy = d.globalPosition.dy - _dragStart!.dy;
    final deltaCols = dx / widget.cellWidth;
    final deltaRows = dy / widget.rowHeight;

    var newX = (_startX + deltaCols).clamp(0.0, double.infinity);
    var newY = (_startY + deltaRows).clamp(0.0, double.infinity);

    newX = double.parse(newX.toStringAsFixed(2));
    newY = double.parse(newY.toStringAsFixed(2));

    _updateWidgetData(x: newX, y: newY);
  }

  void _onPanEnd(DragEndDetails d) {
    _dragStart = null;

    var x = (widget.widgetData['x'] as num).toDouble();
    var y = (widget.widgetData['y'] as num).toDouble();

    if (widget.isSelected) {
      x = _snap(x);
      y = _snap(y);
    }

    _updateWidgetData(x: x, y: y);
  }

  void _onResizeStart(DragStartDetails d) {
    _resizeStart = d.globalPosition;
    _startW = (widget.widgetData['w'] as num).toDouble();
    _startH = (widget.widgetData['h'] as num).toDouble();

    widget.onUpdateEnd?.call();
  }

  void _onResizeUpdate(DragUpdateDetails d) {
    if (_resizeStart == null) return;

    final dx = d.globalPosition.dx - _resizeStart!.dx;
    final dy = d.globalPosition.dy - _resizeStart!.dy;
    final deltaCols = dx / widget.cellWidth;
    final deltaRows = dy / widget.rowHeight;

    var newW = (_startW + deltaCols).clamp(1.0, double.infinity);
    var newH = (_startH + deltaRows).clamp(1.0, double.infinity);

    newW = double.parse(newW.toStringAsFixed(2));
    newH = double.parse(newH.toStringAsFixed(2));

    _updateWidgetData(w: newW, h: newH);
  }

  void _onResizeEnd(DragEndDetails d) {
    _resizeStart = null;

    var w = (widget.widgetData['w'] as num).toDouble();
    var h = (widget.widgetData['h'] as num).toDouble();

    if (widget.isSelected) {
      w = max(1.0, _snap(w));
      h = max(1.0, _snap(h));
    }

    _updateWidgetData(w: w, h: h);
  }

  void _updateWidgetData({double? x, double? y, double? w, double? h}) {
    try {
      widget.onUpdate({
        'x': x ?? widget.widgetData['x'],
        'y': y ?? widget.widgetData['y'],
        'w': w ?? widget.widgetData['w'],
        'h': h ?? widget.widgetData['h'],
        'config': widget.widgetData['config'],
      });

      final now = DateTime.now();
      if (now.difference(_lastUpdate).inMilliseconds > 80) {
        _lastUpdate = now;
      }
    } catch (_) {}
  }

  void _openEditDialog() {
    final type = widget.widgetData['type'] as String? ?? 'note';
    final config = widget.widgetData['config'] as Map? ?? {};

    switch (type) {
      case 'note':
        _NoteEditor.show(context, config, _handleConfigUpdate);
        break;
      case 'chart':
        _ChartEditor.show(context, config, _handleConfigUpdate);
        break;
      case 'checklist':
        _ChecklistEditor.show(context, config, _handleConfigUpdate);
        break;
      case 'timer':
        final secs = (config['timerSeconds'] as int?) ?? 0;
        _TimerEditor.show(context, config, secs, _handleConfigUpdate);
        break;
    }
  }

  void _handleConfigUpdate(Map<String, dynamic> newConfig) {
    try {
      widget.onUpdate({
        'x': widget.widgetData['x'],
        'y': widget.widgetData['y'],
        'w': widget.widgetData['w'],
        'h': widget.widgetData['h'],
        'config': newConfig,
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.widgetData['type'] as String? ?? 'note';
    final config = widget.widgetData['config'] as Map? ?? {};
    final bgColor =
        ColorUtils.fromHex(config['bgColor'] as String?) ?? Colors.white;

    return GestureDetector(
      onTap: widget.onSelect,
      onPanStart: _onPanStart,
      onPanUpdate: _onPanUpdate,
      onPanEnd: _onPanEnd,
      onLongPress: _openEditDialog,
      child: Material(
        elevation: widget.isSelected ? 8 : 4,
        borderRadius: BorderRadius.circular(8),
        color: bgColor,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: widget.isSelected
                ? Border.all(
              color: Theme.of(context).colorScheme.primary,
              width: 2,
            )
                : null,
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: _buildWidgetContent(type, config),
                ),
              ),
              _buildResizeHandle(),
              _buildDeleteButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWidgetContent(String type, Map config) {
    switch (type) {
      case 'note':
        return _NoteWidget(config: config);
      case 'timer':
        return TimerWidget(
          title: (config['title'] as String?) ?? 'Timer',
          initialSeconds: (config['timerSeconds'] as int?) ?? 0,
          onChanged: (s) =>
              _handleConfigUpdate({...config, 'timerSeconds': s}),
          onEditRequested: (s) =>
              _TimerEditor.show(context, config, s, _handleConfigUpdate),
        );
      case 'chart':
        return _ChartWidget(config: config);
      case 'checklist':
        return _ChecklistWidget(config: config, onUpdate: _handleConfigUpdate);
      default:
        return Center(child: Text(type));
    }
  }

  Widget _buildResizeHandle() {
    return Positioned(
      right: 6,
      bottom: 6,
      child: GestureDetector(
        onPanStart: _onResizeStart,
        onPanUpdate: _onResizeUpdate,
        onPanEnd: _onResizeEnd,
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: Colors.grey[300],
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Icon(Icons.open_in_full, size: 12),
        ),
      ),
    );
  }

  Widget _buildDeleteButton() {
    return Positioned(
      right: 4,
      top: 4,
      child: IconButton(
        icon: const Icon(Icons.close, size: 18),
        onPressed: widget.onDelete,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
      ),
    );
  }
}

// ============================================================================
// WIDGET TYPES
// ============================================================================

class _NoteWidget extends StatelessWidget {
  final Map config;

  const _NoteWidget({required this.config});

  @override
  Widget build(BuildContext context) {
    final title = (config['title'] ?? 'Note') as String;
    final text = (config['text'] ?? '') as String;
    final fontSize = (config['fontSize'] as num?)?.toDouble() ?? 14.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.edit, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: fontSize + 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: SingleChildScrollView(
            child: Text(text, style: TextStyle(fontSize: fontSize)),
          ),
        ),
      ],
    );
  }
}

class _ChartWidget extends StatelessWidget {
  final Map config;

  const _ChartWidget({required this.config});

  @override
  Widget build(BuildContext context) {
    final data = (config['data'] as List?)
        ?.map((e) => (e as num).toDouble())
        .toList() ??
        _sampleChartData();
    final barColor =
        ColorUtils.fromHex(config['barColor'] as String?) ?? Colors.blueAccent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.bar_chart, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                (config['title'] as String?) ?? 'Chart',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(child: SimpleBarChart(data: data, barColor: barColor)),
      ],
    );
  }

  static List<double> _sampleChartData() {
    final r = Random(123);
    return List.generate(5, (i) => 20 + r.nextDouble() * 80);
  }
}

class _ChecklistWidget extends StatelessWidget {
  final Map config;
  final Function(Map<String, dynamic>) onUpdate;

  const _ChecklistWidget({required this.config, required this.onUpdate});

  @override
  Widget build(BuildContext context) {
    final title = (config['title'] ?? 'Checklist') as String;
    final items = (config['items'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.check_box, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child:
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('No items'))
              : Scrollbar(
            thumbVisibility: true,
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (ctx, i) => _buildChecklistItem(items, i),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChecklistItem(List<Map<String, dynamic>> items, int index) {
    final item = items[index];
    final text = (item['text'] ?? '') as String;
    final checked = (item['checked'] as bool?) ?? false;

    return InkWell(
      onTap: () => _toggleItem(items, index, text, checked),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6.0),
        child: Row(
          children: [
            Checkbox(
              value: checked,
              onChanged: (v) => _toggleItem(items, index, text, v ?? false),
            ),
            const SizedBox(width: 6),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }

  void _toggleItem(
      List<Map<String, dynamic>> items, int index, String text, bool newChecked) {
    final newItems = List<Map<String, dynamic>>.from(items);
    newItems[index] = {'text': text, 'checked': newChecked};
    onUpdate({...config, 'items': newItems});
  }
}

// ============================================================================
// TIMER WIDGET
// ============================================================================

class TimerWidget extends StatefulWidget {
  final String title;
  final int initialSeconds;
  final void Function(int)? onChanged;
  final void Function(int currentSeconds)? onEditRequested;

  const TimerWidget({
    super.key,
    required this.title,
    this.initialSeconds = 0,
    this.onChanged,
    this.onEditRequested,
  });

  @override
  State<TimerWidget> createState() => _TimerWidgetState();
}

class _TimerWidgetState extends State<TimerWidget> {
  late int _seconds;
  Timer? _ticker;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _seconds = widget.initialSeconds;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _start() {
    if (_running) return;
    _running = true;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _seconds += 1);
      widget.onChanged?.call(_seconds);
    });
  }

  void _pause() {
    _ticker?.cancel();
    _ticker = null;
    _running = false;
    widget.onChanged?.call(_seconds);
  }

  void _reset() {
    _ticker?.cancel();
    _ticker = null;
    _running = false;
    setState(() => _seconds = 0);
    widget.onChanged?.call(_seconds);
  }

  String _formatTime(int s) {
    final mm = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.timer, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                widget.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => widget.onEditRequested?.call(_seconds),
              tooltip: 'Edit timer',
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            const baseStyle =
            TextStyle(fontSize: 64, fontWeight: FontWeight.bold);
            final boxHeight = min(68.0, constraints.maxHeight * 0.25 + 44);
            final boxWidth = constraints.maxWidth;

            return SizedBox(
              width: boxWidth,
              height: boxHeight,
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(_formatTime(_seconds), style: baseStyle),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Expanded(
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildTimerButton('Start', _start, enabled: !_running),
                _buildTimerButton('Pause', _pause, enabled: _running),
                _buildTimerButton('Reset', _reset, outlined: true),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimerButton(
      String label,
      VoidCallback onPressed, {
        bool enabled = true,
        bool outlined = false,
      }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: outlined
          ? OutlinedButton(onPressed: onPressed, child: Text(label))
          : ElevatedButton(
          onPressed: enabled ? onPressed : null, child: Text(label)),
    );
  }
}

// ============================================================================
// BAR CHART
// ============================================================================

class SimpleBarChart extends StatelessWidget {
  final List<double> data;
  final Color barColor;

  const SimpleBarChart({super.key, required this.data, required this.barColor});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return CustomPaint(
          size: Size(constraints.maxWidth, constraints.maxHeight),
          painter: _BarChartPainter(data: data, color: barColor),
        );
      },
    );
  }
}

class _BarChartPainter extends CustomPainter {
  final List<double> data;
  final Color color;

  _BarChartPainter({required this.data, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final maxV = data.isEmpty ? 1.0 : data.reduce(max);
    final barW = size.width / max(1, (data.length * 1.8));

    for (var i = 0; i < data.length; i++) {
      final v = data[i];
      final h = (v / maxV) * size.height * 0.8;
      final x = i * barW * 1.8 + (barW * 0.4);
      final y = size.height - h;

      paint.color = color;
      final rect = Rect.fromLTWH(x, y, barW, h);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        paint,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: v.toStringAsFixed(0),
          style: const TextStyle(fontSize: 10, color: Colors.black54),
        ),
        textDirection: TextDirection.ltr,
      );
      tp.layout(minWidth: 0, maxWidth: barW * 2);
      tp.paint(canvas, Offset(x, y - 14));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ============================================================================
// EDITOR DIALOGS
// ============================================================================

class _NoteEditor {
  static Future<void> show(
      BuildContext context,
      Map config,
      Function(Map<String, dynamic>) onSave,
      ) async {
    final titleController = TextEditingController(text: config['title'] ?? '');
    final textController = TextEditingController(text: config['text'] ?? '');
    double fontSize = (config['fontSize'] as num?)?.toDouble() ?? 14.0;
    Color bgColor =
        ColorUtils.fromHex(config['bgColor'] as String?) ?? Colors.white;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Edit Note'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'Title'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: textController,
                    decoration: const InputDecoration(labelText: 'Text'),
                    maxLines: 6,
                  ),
                  const SizedBox(height: 12),
                  _buildFontSizeSlider(
                      fontSize, (v) => setState(() => fontSize = v)),
                  const SizedBox(height: 8),
                  _buildColorPicker(
                    context,
                    'Background',
                    bgColor,
                        (c) => setState(() => bgColor = c),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      onSave({
        ...config,
        'title': titleController.text,
        'text': textController.text,
        'fontSize': fontSize,
        'bgColor': ColorUtils.toHex(bgColor),
      });
    }
  }
}

class _TimerEditor {
  static Future<void> show(
      BuildContext context,
      Map config,
      int currentSeconds,
      Function(Map<String, dynamic>) onSave,
      ) async {
    final titleController = TextEditingController(text: config['title'] ?? '');
    final secondsController =
    TextEditingController(text: currentSeconds.toString());
    Color bgColor =
        ColorUtils.fromHex(config['bgColor'] as String?) ?? Colors.white;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Edit Timer'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Timer title'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: secondsController,
                  keyboardType:
                  const TextInputType.numberWithOptions(decimal: false),
                  decoration:
                  const InputDecoration(labelText: 'Initial seconds'),
                ),
                const SizedBox(height: 12),
                _buildColorPicker(
                  context,
                  'Background',
                  bgColor,
                      (c) => setState(() => bgColor = c),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      final parsed =
          int.tryParse(secondsController.text.trim()) ?? currentSeconds;
      onSave({
        ...config,
        'title': titleController.text,
        'timerSeconds': parsed,
        'bgColor': ColorUtils.toHex(bgColor),
      });
    }
  }
}

class _ChartEditor {
  static Future<void> show(
      BuildContext context,
      Map config,
      Function(Map<String, dynamic>) onSave,
      ) async {
    final existing = (config['data'] as List?)?.cast<dynamic?>() ?? [];
    final controllers = existing
        .map((v) => TextEditingController(text: (v ?? 0).toString()))
        .toList();
    final titleController = TextEditingController(text: config['title'] ?? '');
    Color barColor =
        ColorUtils.fromHex(config['barColor'] as String?) ?? Colors.blueAccent;

    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          void onReorder(int oldIndex, int newIndex) {
            if (oldIndex < newIndex) newIndex -= 1;
            final controller = controllers.removeAt(oldIndex);
            controllers.insert(newIndex, controller);
            setState(() {});
          }

          List<double> toDoubles() {
            return controllers
                .map((c) => double.tryParse(c.text.trim()) ?? 0.0)
                .toList();
          }

          final screenWidth = MediaQuery.of(context).size.width;
          final verticalLayout = screenWidth < 560;

          return AlertDialog(
            insetPadding:
            const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
            title: const Text('Edit Chart Data'),
            content: SizedBox(
              width: verticalLayout ? 420 : 760,
              child: verticalLayout
                  ? _buildVerticalLayout(context, titleController, controllers,
                  barColor, onReorder, toDoubles, setState)
                  : _buildHorizontalLayout(context, titleController,
                  controllers, barColor, onReorder, toDoubles, setState),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  onSave({
                    ...config,
                    'data': toDoubles(),
                    'title': titleController.text,
                    'barColor': ColorUtils.toHex(barColor),
                  });
                  Navigator.of(context).pop(true);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  static Widget _buildVerticalLayout(
      BuildContext context,
      TextEditingController titleController,
      List<TextEditingController> controllers,
      Color barColor,
      Function(int, int) onReorder,
      List<double> Function() toDoubles,
      StateSetter setState,
      ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: titleController,
          decoration: const InputDecoration(labelText: 'Chart title'),
        ),
        const SizedBox(height: 8),
        _buildColorPicker(
            context, 'Bar color', barColor, (c) => setState(() => barColor = c)),
        const SizedBox(height: 8),
        const Align(
            alignment: Alignment.centerLeft, child: Text('Drag to reorder bars')),
        const SizedBox(height: 8),
        _buildReorderableList(context, controllers, onReorder, setState),
        const SizedBox(height: 8),
        _buildChartButtons(controllers, setState),
        const SizedBox(height: 12),
        _buildChartPreview(toDoubles(), barColor, context),
      ],
    );
  }

  static Widget _buildHorizontalLayout(
      BuildContext context,
      TextEditingController titleController,
      List<TextEditingController> controllers,
      Color barColor,
      Function(int, int) onReorder,
      List<double> Function() toDoubles,
      StateSetter setState,
      ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          flex: 6,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Chart title'),
              ),
              const SizedBox(height: 8),
              _buildColorPicker(context, 'Bar color', barColor,
                      (c) => setState(() => barColor = c)),
              const SizedBox(height: 8),
              const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Drag the handle to reorder bars.')),
              const SizedBox(height: 8),
              _buildReorderableList(context, controllers, onReorder, setState),
              const SizedBox(height: 10),
              _buildChartButtons(controllers, setState),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Flexible(
          flex: 4,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Align(
                  alignment: Alignment.centerLeft, child: Text('Preview')),
              const SizedBox(height: 8),
              _buildChartPreview(toDoubles(), barColor, context),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _buildReorderableList(
      BuildContext context,
      List<TextEditingController> controllers,
      Function(int, int) onReorder,
      StateSetter setState,
      ) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 280),
      child: Scrollbar(
        thumbVisibility: true,
        child: ReorderableListView.builder(
          shrinkWrap: true,
          buildDefaultDragHandles: false,
          itemCount: controllers.length,
          onReorder: onReorder,
          proxyDecorator: (child, index, animation) => Material(
            elevation: 6,
            color: Theme.of(context).dialogBackgroundColor,
            child: child,
          ),
          itemBuilder: (ctx, i) {
            return Padding(
              key: ValueKey(i),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  ReorderableDragStartListener(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0),
                      child: Icon(Icons.drag_handle, color: Colors.grey[700]),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      controller: controllers[i],
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: InputDecoration(
                          labelText: 'Bar ${i + 1} value', isDense: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, size: 20),
                    onPressed: () => setState(() => controllers.removeAt(i)),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static Widget _buildChartButtons(
      List<TextEditingController> controllers, StateSetter setState) {
    return Row(
      children: [
        ElevatedButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add bar'),
          onPressed: () => setState(
                  () => controllers.add(TextEditingController(text: '10'))),
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          onPressed: () {
            setState(() {
              controllers.clear();
              final r = Random();
              for (var k = 0; k < 5; k++) {
                controllers.add(
                    TextEditingController(text: (10 + r.nextInt(90)).toString()));
              }
            });
          },
          child: const Text('Sample 5'),
        ),
      ],
    );
  }

  static Widget _buildChartPreview(
      List<double> data, Color barColor, BuildContext context) {
    return Container(
      height: 200,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black12),
        borderRadius: BorderRadius.circular(8),
        color: Theme.of(context).cardColor,
      ),
      child: SimpleBarChart(data: data, barColor: barColor),
    );
  }
}

class _ChecklistEditor {
  static Future<void> show(
      BuildContext context,
      Map config,
      Function(Map<String, dynamic>) onSave,
      ) async {
    final existing =
        (config['items'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final controllers = existing
        .map((it) => TextEditingController(text: it['text'] ?? ''))
        .toList();
    final checked =
    existing.map((it) => (it['checked'] as bool?) ?? false).toList();
    final titleController = TextEditingController(text: config['title'] ?? '');
    Color bgColor =
        ColorUtils.fromHex(config['bgColor'] as String?) ?? Colors.white;

    if (controllers.isEmpty) {
      controllers.add(TextEditingController(text: 'New item'));
      checked.add(false);
    }

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          void onReorder(int oldIndex, int newIndex) {
            if (oldIndex < newIndex) newIndex -= 1;
            final c = controllers.removeAt(oldIndex);
            final b = checked.removeAt(oldIndex);
            controllers.insert(newIndex, c);
            checked.insert(newIndex, b);
            setState(() {});
          }

          return AlertDialog(
            insetPadding:
            const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
            title: const Text('Edit Checklist'),
            content: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'Title'),
                  ),
                  const SizedBox(height: 8),
                  _buildColorPicker(context, 'Background', bgColor,
                          (c) => setState(() => bgColor = c)),
                  const SizedBox(height: 8),
                  const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Drag to reorder items')),
                  const SizedBox(height: 8),
                  _buildChecklistItems(
                      context, controllers, checked, onReorder, setState),
                  const SizedBox(height: 8),
                  _buildChecklistButtons(controllers, checked, setState),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) {
      final items = <Map<String, dynamic>>[];
      for (var i = 0; i < controllers.length; i++) {
        items.add({'text': controllers[i].text, 'checked': checked[i]});
      }
      onSave({
        ...config,
        'title': titleController.text,
        'items': items,
        'bgColor': ColorUtils.toHex(bgColor),
      });
    }
  }

  static Widget _buildChecklistItems(
      BuildContext context,
      List<TextEditingController> controllers,
      List<bool> checked,
      Function(int, int) onReorder,
      StateSetter setState,
      ) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 300),
      child: Scrollbar(
        thumbVisibility: true,
        child: ReorderableListView.builder(
          shrinkWrap: true,
          buildDefaultDragHandles: false,
          itemCount: controllers.length,
          onReorder: onReorder,
          proxyDecorator: (child, index, animation) => Material(
            elevation: 6,
            color: Theme.of(context).dialogBackgroundColor,
            child: child,
          ),
          itemBuilder: (ctx, i) {
            return ListTile(
              key: ValueKey(i),
              leading: ReorderableDragStartListener(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Icon(Icons.drag_handle, color: Colors.grey[700]),
                ),
              ),
              title: TextField(
                controller: controllers[i],
                decoration:
                InputDecoration(labelText: 'Item ${i + 1}', isDense: true),
                onChanged: (_) => setState(() {}),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: checked[i],
                    onChanged: (v) => setState(() => checked[i] = v ?? false),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, size: 20),
                    onPressed: () {
                      setState(() {
                        controllers.removeAt(i);
                        checked.removeAt(i);
                        if (controllers.isEmpty) {
                          controllers
                              .add(TextEditingController(text: 'New item'));
                          checked.add(false);
                        }
                      });
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static Widget _buildChecklistButtons(
      List<TextEditingController> controllers,
      List<bool> checked,
      StateSetter setState,
      ) {
    return Row(
      children: [
        ElevatedButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add item'),
          onPressed: () {
            setState(() {
              controllers.add(TextEditingController(text: 'New item'));
              checked.add(false);
            });
          },
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          onPressed: () {
            setState(() {
              controllers.clear();
              checked.clear();
              controllers.add(TextEditingController(text: 'Sample 1'));
              controllers.add(TextEditingController(text: 'Sample 2'));
              checked.add(false);
              checked.add(false);
            });
          },
          child: const Text('Sample 2'),
        ),
      ],
    );
  }
}

// ============================================================================
// SHARED DIALOG WIDGETS
// ============================================================================

Widget _buildFontSizeSlider(double fontSize, Function(double) onChanged) {
  return Row(
    children: [
      const Text('Font size'),
      const SizedBox(width: 12),
      Expanded(
        child: Slider(
          min: 10,
          max: 32,
          divisions: 11,
          value: fontSize,
          label: '${fontSize.toStringAsFixed(0)}',
          onChanged: onChanged,
        ),
      ),
      Text('${fontSize.toStringAsFixed(0)}'),
    ],
  );
}

Widget _buildColorPicker(
    BuildContext context,
    String label,
    Color currentColor,
    Function(Color) onColorChanged,
    ) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Text(label),
      const SizedBox(width: 12),
      GestureDetector(
        onTap: () {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text('Pick $label color'),
              content: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ColorUtils.presetColors.map((c) {
                  return GestureDetector(
                    onTap: () {
                      onColorChanged(c);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.black26),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          );
        },
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: currentColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.black26),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Text(ColorUtils.toHex(currentColor),
          style: const TextStyle(fontSize: 12)),
    ],
  );
}

// ============================================================================
// COLOR UTILITIES
// ============================================================================

class ColorUtils {
  static const List<Color> presetColors = [
    Colors.white,
    Color(0xFFFFF9C4),
    Color(0xFFD7FFD9),
    Color(0xFFDCEFFF),
    Color(0xFFFFE0E0),
    Color(0xFFF0E6FF),
    Color(0xFFFFF3E0),
    Colors.blueAccent,
    Colors.greenAccent,
    Colors.orangeAccent,
    Colors.pinkAccent,
    Colors.grey,
  ];

  static String toHex(Color c) {
    return '#${c.value.toRadixString(16).padLeft(8, '0').toUpperCase()}';
  }

  static Color? fromHex(String? hex) {
    if (hex == null) return null;
    var clean = hex.replaceFirst('#', '');
    try {
      if (clean.length == 6) {
        clean = 'FF$clean';
      } else if (clean.length == 3) {
        final r = clean[0];
        final g = clean[1];
        final b = clean[2];
        clean = 'FF$r$r$g$g$b$b';
      }
      final v = int.parse(clean, radix: 16);
      return Color(v);
    } catch (_) {
      return null;
    }
  }
}