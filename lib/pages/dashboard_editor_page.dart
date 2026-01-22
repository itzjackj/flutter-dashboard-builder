import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../providers/auth_provider.dart';
import '../widgets/dashboard_canvas.dart';
import '../screens/notes_screen.dart';

class DashboardEditorPage extends ConsumerStatefulWidget {
  final String dashboardId;
  final String? dashboardName;

  const DashboardEditorPage({
    super.key,
    required this.dashboardId,
    this.dashboardName,
  });

  @override
  ConsumerState<DashboardEditorPage> createState() =>
      _DashboardEditorPageState();
}

class _DashboardEditorPageState extends ConsumerState<DashboardEditorPage> {
  final _uuid = const Uuid();

  List<Map<String, dynamic>> widgets = [];
  bool loading = true;
  String? error;
  bool _saving = false;

  String? _selectedWidgetId;

  bool _hasUnsavedChanges = false;
  String _saveStatus = 'saved';
  Timer? _autoSaveTimer;

  static const int _maxHistory = 20;

  final List<List<Map<String, dynamic>>> _undoStack = [];
  final List<List<Map<String, dynamic>>> _redoStack = [];

  bool _ignoreHistory = false;

  List<Map<String, dynamic>> _deepCopy(List<Map<String, dynamic>> source) {
    return jsonDecode(jsonEncode(source)).cast<Map<String, dynamic>>();
  }

  void _pushHistory() {
    if (_ignoreHistory) return;

    _undoStack.add(_deepCopy(widgets));

    if (_undoStack.length > _maxHistory) {
      _undoStack.removeAt(0);
    }

    _redoStack.clear();
  }

  void _undo() {
    if (_undoStack.isEmpty) return;

    _ignoreHistory = true;

    _redoStack.add(_deepCopy(widgets));

    final prev = _undoStack.removeLast();

    setState(() {
      widgets = _deepCopy(prev);
      _selectedWidgetId = null;
    });

    _ignoreHistory = false;
    _markUnsaved();
  }

  void _redo() {
    if (_redoStack.isEmpty) return;

    _ignoreHistory = true;

    _undoStack.add(_deepCopy(widgets));

    final next = _redoStack.removeLast();

    setState(() {
      widgets = _deepCopy(next);
      _selectedWidgetId = null;
    });

    _ignoreHistory = false;
    _markUnsaved();
  }

  void _markUnsaved() {
    if (!_hasUnsavedChanges) {
      setState(() {
        _hasUnsavedChanges = true;
        _saveStatus = 'unsaved';
      });
      _scheduleAutoSave();
    }
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 3), () {
      if (_hasUnsavedChanges && mounted) {
        _saveAllWidgets();
      }
    });
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadDashboard();
    });
  }

  Future<void> _loadDashboard() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final api = ref.read(apiProvider);
      final res =
      await api.get('dashboards/${widget.dashboardId}', auth: true);

      if (!mounted) return;

      if (res['status'] == 200 && res['body'] != null) {
        final body = res['body'];

        final rawWidgets = (body is Map && body['widgets'] is List)
            ? body['widgets'] as List
            : <dynamic>[];

        final parsed = rawWidgets.map<Map<String, dynamic>>((w) {
          if (w is Map) return Map<String, dynamic>.from(w);
          return <String, dynamic>{};
        }).toList();

        if (!mounted) return;
        setState(() {
          widgets = parsed;
          error = null;
          _selectedWidgetId = null;
          _undoStack.clear();
          _redoStack.clear();
          _hasUnsavedChanges = false;
          _saveStatus = 'saved';
        });
      } else {
        if (!mounted) return;
        setState(() {
          widgets = [];
          error = 'Failed to load dashboard (status ${res['status']}).';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        widgets = [];
        error = 'Network error while loading dashboard.';
      });
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> _addWidget(String type, {String? title}) async {
    _pushHistory();

    final id = _uuid.v4();
    final cfg = _defaultConfigForType(type);
    if (title != null && title.isNotEmpty) cfg['title'] = title;

    final newWidget = {
      'id': id,
      'type': type,
      'x': 0.0,
      'y': 0.0,
      'w': 2.0,
      'h': 2.0,
      'config': cfg,
    };

    widgets.add(Map<String, dynamic>.from(newWidget));
    if (mounted) {
      setState(() {
        _selectedWidgetId = id;
      });
    }
    _markUnsaved();
  }

  Map<String, dynamic> _defaultConfigForType(String type) {
    switch (type) {
      case 'note':
        return {
          'title': 'Note',
          'text': '',
          'fontSize': 14,
          'bgColor': '#FFFFFFFF'
        };
      case 'timer':
        return {'title': 'Timer', 'timerSeconds': 0, 'bgColor': '#FFFFFFFF'};
      case 'chart':
        return {
          'title': 'Chart',
          'data': [20.0, 40.0, 60.0],
          'barColor': '#FF2196F3'
        };
      case 'checklist':
        return {
          'title': 'Checklist',
          'items': [
            {'text': 'New item', 'checked': false}
          ],
          'bgColor': '#FFFFFFFF'
        };
      default:
        return {};
    }
  }

  Future<void> _deleteWidget(String widgetId) async {
    final idx = widgets
        .indexWhere((w) => (w['id']?.toString() ?? '') == widgetId);
    if (idx == -1) return;

    _pushHistory();

    widgets.removeAt(idx);
    if (mounted) {
      setState(() {
        if (_selectedWidgetId == widgetId) {
          _selectedWidgetId = null;
        }
      });
    }
    _markUnsaved();
  }

  Future<void> _onWidgetUpdate(
      String widgetId, Map<String, dynamic> partial) async {
    final idx = widgets
        .indexWhere((w) => (w['id']?.toString() ?? '') == widgetId);

    final isConfigChange = partial.containsKey('config');

    final before = isConfigChange ? jsonEncode(widgets) : null;

    if (idx != -1) {
      widgets[idx] = {...widgets[idx], ...partial};
    } else {
      widgets.add({'id': widgetId, ...partial});
    }

    if (isConfigChange && before != null) {
      final after = jsonEncode(widgets);
      if (before != after) {
        _pushHistory();
      }
    }

    if (mounted) setState(() {});
    _markUnsaved();
  }

  Future<bool> _saveAllWidgets() async {
    if (_saving) return false;
    _saving = true;

    setState(() {
      _saveStatus = 'saving';
    });

    try {
      final api = ref.read(apiProvider);
      final res = await api.post(
          'dashboards/${widget.dashboardId}/save', {'widgets': widgets},
          auth: true);

      if (!mounted) return false;

      if (res['status'] == 200 || res['status'] == 201) {
        if (mounted) {
          setState(() {
            _hasUnsavedChanges = false;
            _saveStatus = 'saved';
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Saved'),
              duration: Duration(seconds: 1),
            ),
          );
        }
        return true;
      } else {
        if (mounted) {
          setState(() {
            _saveStatus = 'unsaved';
          });
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Save failed.')));
        }
        return false;
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saveStatus = 'unsaved';
        });
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Network error during save.')));
      }
      return false;
    } finally {
      _saving = false;
    }
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) {
      return true;
    }

    _autoSaveTimer?.cancel();

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text(
          'Unsaved Changes',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: const Text(
          'You have unsaved changes. Do you want to save before leaving?',
          style: TextStyle(
            fontSize: 15,
            color: Color(0xFF6B7280),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop('cancel'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF6B7280),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 4),
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop('discard'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFEF4444),
                  side: const BorderSide(
                    color: Color(0xFFEF4444),
                    width: 1.5,
                  ),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Discard'),
              ),
              const SizedBox(width: 4),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop('save'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Save & Exit'),
              ),
            ],
          ),
        ],
      ),
    );

    if (action == 'cancel') {
      _scheduleAutoSave();
      return false;
    } else if (action == 'discard') {
      return true;
    } else if (action == 'save') {
      final saved = await _saveAllWidgets();
      return saved;
    }

    _scheduleAutoSave();
    return false;
  }

  Future<void> _showAddWidgetDialog() async {
    String selectedType = 'note';
    final titleController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx2, setDialogState) {
          return AlertDialog(
            title: const Text('Add Widget'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedType,
                  items: const [
                    DropdownMenuItem(value: 'note', child: Text('Note')),
                    DropdownMenuItem(value: 'chart', child: Text('Chart')),
                    DropdownMenuItem(value: 'timer', child: Text('Timer')),
                    DropdownMenuItem(
                        value: 'checklist', child: Text('Checklist / To-do')),
                  ],
                  onChanged: (v) =>
                      setDialogState(() => selectedType = v ?? 'note'),
                  decoration: const InputDecoration(labelText: 'Type'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleController,
                  decoration:
                  const InputDecoration(labelText: 'Optional title'),
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(ctx2).pop(false),
                  child: const Text('Cancel')),
              ElevatedButton(
                  onPressed: () => Navigator.of(ctx2).pop(true),
                  child: const Text('Create')),
            ],
          );
        });
      },
    );

    if (result == true) {
      await _addWidget(selectedType, title: titleController.text.trim());
    }
  }

  Widget _buildSaveStatusIndicator() {
    IconData icon;
    Color color;
    String text;

    switch (_saveStatus) {
      case 'saving':
        icon = Icons.sync;
        color = Colors.orange;
        text = 'Saving...';
        break;
      case 'unsaved':
        icon = Icons.circle;
        color = Colors.orange;
        text = 'Unsaved';
        break;
      case 'saved':
      default:
        icon = Icons.check_circle;
        color = Colors.green;
        text = 'Saved';
        break;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(fontSize: 12, color: color),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {  // ← FIXED
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.dashboardName ?? 'Editor'),
              _buildSaveStatusIndicator(),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.undo),
              tooltip: 'Undo',
              onPressed: _undoStack.isEmpty ? null : _undo,
            ),
            IconButton(
              icon: const Icon(Icons.redo),
              tooltip: 'Redo',
              onPressed: _redoStack.isEmpty ? null : _redo,
            ),
            IconButton(
              icon: const Icon(Icons.note),
              tooltip: 'View Notes',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => NotesScreen(
                      dashboardId: widget.dashboardId,
                      dashboardName: widget.dashboardName,
                    ),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: () async {
                await _saveAllWidgets();
              },
              tooltip: 'Save layout now',
            ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'add_timer') _addWidget('timer');
                if (v == 'add_chart') _addWidget('chart');
                if (v == 'add_note') _addWidget('note');
                if (v == 'add_checklist') _addWidget('checklist');
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                    value: 'add_note', child: Text('Add Note')),
                const PopupMenuItem(
                    value: 'add_timer', child: Text('Add Timer')),
                const PopupMenuItem(
                    value: 'add_chart', child: Text('Add Chart')),
                const PopupMenuItem(
                    value: 'add_checklist', child: Text('Add Checklist')),
              ],
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _showAddWidgetDialog,
          tooltip: 'Add widget (choose type)',
          child: const Icon(Icons.add),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
            ? Center(
          child: Text(
            error!,
            style: const TextStyle(color: Colors.red),
          ),
        )
            : widgets.isEmpty
            ? Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.dashboard_customize_outlined,
                  size: 72,
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withOpacity(0.6),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Your dashboard is empty',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tap the + button to add your first widget.\n'
                      'Drag to move • Resize from the corner • Long-press to edit',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _showAddWidgetDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('Add your first widget'),
                ),
              ],
            ),
          ),
        )
            : Padding(
          padding: const EdgeInsets.all(12.0),
          child: DashboardCanvasWidget(
            widgets: widgets,
            cellWidth: 100,
            rowHeight: 80,
            selectedWidgetId: _selectedWidgetId,
            onSelect: (id) {
              setState(() {
                _selectedWidgetId = id;
              });
            },
            onDeselectAll: () {
              setState(() {
                _selectedWidgetId = null;
              });
            },
            onUpdate:
                (String widgetId, Map<String, dynamic> partial) =>
                _onWidgetUpdate(widgetId, partial),
            onDelete: (String widgetId) =>
                _deleteWidget(widgetId),
            onUpdateEnd: (String widgetId) {
              _pushHistory();
            },
          ),
        ),
      ),
    );
  }
}