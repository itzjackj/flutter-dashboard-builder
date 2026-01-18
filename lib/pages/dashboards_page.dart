import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/auth_provider.dart';
import 'login_page.dart';
import 'dashboard_editor_page.dart';

enum SortOption {
  nameAZ,
  nameZA,
  newest,
  oldest,
}

class DashboardsPage extends ConsumerStatefulWidget {
  const DashboardsPage({super.key});

  @override
  ConsumerState<DashboardsPage> createState() => _DashboardsPageState();
}

class _DashboardsPageState extends ConsumerState<DashboardsPage> {
  List<dynamic> dashboards = [];
  List<dynamic> filteredDashboards = [];
  bool loading = true;
  String? error;

  final _searchController = TextEditingController();
  String _searchQuery = '';
  Timer? _debounceTimer;

  SortOption _currentSort = SortOption.newest;

  @override
  void initState() {
    super.initState();
    _loadSortPreference();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadDashboards();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSortPreference() async {
    final prefs = await SharedPreferences.getInstance();
    final sortIndex = prefs.getInt('dashboard_sort') ?? SortOption.newest.index;
    setState(() {
      _currentSort = SortOption.values[sortIndex];
    });
  }

  Future<void> _saveSortPreference(SortOption sort) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('dashboard_sort', sort.index);
  }

  void _changeSortOption(SortOption newSort) {
    setState(() {
      _currentSort = newSort;
    });
    _saveSortPreference(newSort);
    _applyFiltersAndSort();
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      setState(() {
        _searchQuery = query.toLowerCase();
      });
      _applyFiltersAndSort();
    });
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
    });
    _applyFiltersAndSort();
  }

  void _applyFiltersAndSort() {
    List<dynamic> result = List.from(dashboards);

    if (_searchQuery.isNotEmpty) {
      result = result.where((d) {
        final name = (d['name'] ?? '').toString().toLowerCase();
        return name.contains(_searchQuery);
      }).toList();
    }

    switch (_currentSort) {
      case SortOption.nameAZ:
        result.sort((a, b) {
          final nameA = (a['name'] ?? '').toString().toLowerCase();
          final nameB = (b['name'] ?? '').toString().toLowerCase();
          return nameA.compareTo(nameB);
        });
        break;
      case SortOption.nameZA:
        result.sort((a, b) {
          final nameA = (a['name'] ?? '').toString().toLowerCase();
          final nameB = (b['name'] ?? '').toString().toLowerCase();
          return nameB.compareTo(nameA);
        });
        break;
      case SortOption.newest:
        result.sort((a, b) {
          final dateA = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
              DateTime(2000);
          final dateB = DateTime.tryParse(b['created_at']?.toString() ?? '') ??
              DateTime(2000);
          return dateB.compareTo(dateA);
        });
        break;
      case SortOption.oldest:
        result.sort((a, b) {
          final dateA = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
              DateTime(2000);
          final dateB = DateTime.tryParse(b['created_at']?.toString() ?? '') ??
              DateTime(2000);
          return dateA.compareTo(dateB);
        });
        break;
    }

    setState(() {
      filteredDashboards = result;
    });
  }

  Future<void> _loadDashboards() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });

    final api = ref.read(apiProvider);

    try {
      final res = await api.get("dashboards", auth: true);

      if (!mounted) return;

      if (res['status'] == 200) {
        final body = res['body'];
        List<dynamic> newDashboards = [];

        if (body is Map && body.containsKey('dashboards')) {
          newDashboards = body['dashboards'] ?? [];
        } else if (body is List) {
          newDashboards = body;
        } else {
          newDashboards = [];
        }

        if (!mounted) return;
        setState(() {
          dashboards = newDashboards;
          error = null;
        });
        _applyFiltersAndSort();
      } else {
        if (!mounted) return;
        setState(() {
          error = "Failed to load dashboards (status: ${res['status']}).";
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = "Network error: $e";
      });
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> _createDashboard() async {
    final nameController = TextEditingController();

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("New Dashboard"),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: "Dashboard name"),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              if (name.isEmpty) return;

              Navigator.pop(context);

              final api = ref.read(apiProvider);
              try {
                final res =
                await api.post("dashboards", {"name": name}, auth: true);

                if (!mounted) return;

                if (res['status'] == 201 || res['status'] == 200) {
                  await _loadDashboards();

                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Dashboard created!")),
                  );
                } else {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(
                            "Failed to create dashboard (status: ${res['status']}).")),
                  );
                }
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Network error: $e")),
                );
              }
            },
            child: const Text("Create"),
          ),
        ],
      ),
    );
  }

  Future<void> _showDashboardOptions(String id, String name) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Rename'),
                onTap: () => Navigator.of(ctx).pop('rename'),
              ),
              ListTile(
                leading: const Icon(Icons.copy_outlined),
                title: const Text('Duplicate'),
                onTap: () => Navigator.of(ctx).pop('duplicate'),
              ),
              ListTile(
                leading: const Icon(Icons.share_outlined),
                title: const Text('Export'),
                onTap: () => Navigator.of(ctx).pop('export'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title:
                const Text('Delete', style: TextStyle(color: Colors.red)),
                onTap: () => Navigator.of(ctx).pop('delete'),
              ),
            ],
          ),
        );
      },
    );

    if (action == 'rename') {
      await _renameDashboard(id, name);
    } else if (action == 'duplicate') {
      await _duplicateDashboard(id, name);
    } else if (action == 'export') {
      await _exportDashboard(id, name);
    } else if (action == 'delete') {
      await _deleteDashboard(id, name);
    }
  }

  Future<void> _renameDashboard(String id, String currentName) async {
    final nameController = TextEditingController(text: currentName);

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Dashboard'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: 'Dashboard name'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, nameController.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );

    if (result == null || result.isEmpty || result == currentName) return;

    final api = ref.read(apiProvider);
    try {
      final res = await api.put('dashboards/$id', {'name': result}, auth: true);

      if (!mounted) return;

      if (res['status'] == 200 || res['status'] == 204) {
        await _loadDashboards();

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Renamed to "$result"')),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to rename dashboard')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _duplicateDashboard(String id, String name) async {
    final api = ref.read(apiProvider);
    try {
      final getRes = await api.get('dashboards/$id', auth: true);

      if (getRes['status'] != 200) {
        throw Exception('Failed to fetch dashboard');
      }

      final originalDashboard = getRes['body'] as Map<String, dynamic>;
      final widgets = originalDashboard['widgets'] ?? [];

      final newName = '$name (Copy)';
      final createRes =
      await api.post('dashboards', {'name': newName}, auth: true);

      if (createRes['status'] != 200 && createRes['status'] != 201) {
        throw Exception('Failed to create dashboard');
      }

      final newDashboard = createRes['body'] as Map<String, dynamic>;
      final newId = newDashboard['id'].toString();

      if (widgets.isNotEmpty) {
        await api.post('dashboards/$newId/save', {'widgets': widgets},
            auth: true);
      }

      if (!mounted) return;

      await _loadDashboards();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Duplicated as "$newName"')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _exportDashboard(String id, String name) async {
    try {
      final api = ref.read(apiProvider);

      final res = await api.get('dashboards/$id', auth: true);

      if (res['status'] != 200) {
        throw Exception('Failed to fetch dashboard');
      }

      final dashboard = res['body'] as Map<String, dynamic>;

      final exportData = {
        'version': '1.0',
        'exported_at': DateTime.now().toIso8601String(),
        'dashboard': {
          'name': dashboard['name'],
          'widgets': dashboard['widgets'] ?? [],
        },
      };

      final jsonString =
      const JsonEncoder.withIndent('  ').convert(exportData);

      final directory = await getTemporaryDirectory();
      final fileName =
          '${name.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.json';
      final file = File('${directory.path}/$fileName');
      await file.writeAsString(jsonString);

      await Share.shareXFiles(
        [XFile(file.path)],
        subject: 'Dashboard: $name',
        text: 'Exported dashboard from Custom Dashboard App',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dashboard exported!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }

  Future<void> _importDashboard() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (result == null || result.files.isEmpty) return;

      final file = File(result.files.first.path!);
      final jsonString = await file.readAsString();
      final data = jsonDecode(jsonString) as Map<String, dynamic>;

      if (!data.containsKey('dashboard') || !data.containsKey('version')) {
        throw Exception('Invalid dashboard file format');
      }

      final dashboardData = data['dashboard'] as Map<String, dynamic>;
      final name = dashboardData['name'] as String? ?? 'Imported Dashboard';
      final widgets = dashboardData['widgets'] as List? ?? [];

      final api = ref.read(apiProvider);
      final createRes = await api.post('dashboards', {'name': '$name (Imported)'},
          auth: true);

      if (createRes['status'] != 200 && createRes['status'] != 201) {
        throw Exception('Failed to create dashboard');
      }

      final newDashboard = createRes['body'] as Map<String, dynamic>;
      final newId = newDashboard['id'].toString();

      if (widgets.isNotEmpty) {
        await api.post('dashboards/$newId/save', {'widgets': widgets},
            auth: true);
      }

      if (!mounted) return;

      await _loadDashboards();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported "$name"')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import failed: $e')),
      );
    }
  }

  Future<void> _deleteDashboard(String id, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Dashboard'),
        content: Text(
            'Are you sure you want to delete "$name"?\n\nThis will also delete all widgets and cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final api = ref.read(apiProvider);
    try {
      final res = await api.delete('dashboards/$id', auth: true);

      if (!mounted) return;

      if (res['status'] == 200 || res['status'] == 204) {
        await _loadDashboards();

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted "$name"')),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Failed to delete dashboard (status: ${res['status']})')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  String _getSortLabel(SortOption sort) {
    switch (sort) {
      case SortOption.nameAZ:
        return 'Name (A-Z)';
      case SortOption.nameZA:
        return 'Name (Z-A)';
      case SortOption.newest:
        return 'Newest First';
      case SortOption.oldest:
        return 'Oldest First';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Your Dashboards"),
        actions: [
          PopupMenuButton<SortOption>(
            icon: const Icon(Icons.sort),
            tooltip: 'Sort by',
            onSelected: _changeSortOption,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: SortOption.nameAZ,
                child: Row(
                  children: [
                    Icon(
                      Icons.check,
                      color: _currentSort == SortOption.nameAZ
                          ? Colors.blue
                          : Colors.transparent,
                    ),
                    const SizedBox(width: 8),
                    const Text('Name (A-Z)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: SortOption.nameZA,
                child: Row(
                  children: [
                    Icon(
                      Icons.check,
                      color: _currentSort == SortOption.nameZA
                          ? Colors.blue
                          : Colors.transparent,
                    ),
                    const SizedBox(width: 8),
                    const Text('Name (Z-A)'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: SortOption.newest,
                child: Row(
                  children: [
                    Icon(
                      Icons.check,
                      color: _currentSort == SortOption.newest
                          ? Colors.blue
                          : Colors.transparent,
                    ),
                    const SizedBox(width: 8),
                    const Text('Newest First'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: SortOption.oldest,
                child: Row(
                  children: [
                    Icon(
                      Icons.check,
                      color: _currentSort == SortOption.oldest
                          ? Colors.blue
                          : Colors.transparent,
                    ),
                    const SizedBox(width: 8),
                    const Text('Oldest First'),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.upload_file),
            onPressed: _importDashboard,
            tooltip: 'Import dashboard',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboards,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();

              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginPage()),
                    (route) => false,
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _createDashboard,
        tooltip: 'Create new dashboard',
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search dashboards...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: _clearSearch,
                )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[800]
                    : Colors.grey[100],
              ),
            ),
          ),
          if (!loading && filteredDashboards.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                children: [
                  Text(
                    '${filteredDashboards.length} ${filteredDashboards.length == 1 ? 'dashboard' : 'dashboards'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Sorted by: ${_getSortLabel(_currentSort)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    const Text(
                      'Failed to load dashboards',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _loadDashboards,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
                : filteredDashboards.isEmpty
                ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _searchQuery.isNotEmpty
                          ? Icons.search_off
                          : Icons.dashboard_outlined,
                      size: 72,
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withOpacity(0.6),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _searchQuery.isNotEmpty
                          ? 'No dashboards found'
                          : 'No dashboards yet',
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _searchQuery.isNotEmpty
                          ? 'Try a different search term'
                          : 'Create your first dashboard to get started!',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    if (_searchQuery.isEmpty) ...[
                      ElevatedButton.icon(
                        onPressed: _createDashboard,
                        icon: const Icon(Icons.add),
                        label: const Text('Create Dashboard'),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _importDashboard,
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Import Dashboard'),
                      ),
                    ] else
                      TextButton(
                        onPressed: _clearSearch,
                        child: const Text('Clear search'),
                      ),
                  ],
                ),
              ),
            )
                : RefreshIndicator(
              onRefresh: _loadDashboards,
              child: ListView.builder(
                itemCount: filteredDashboards.length,
                itemBuilder: (_, i) {
                  final d = filteredDashboards[i]
                  as Map<String, dynamic>? ??
                      {};
                  final id =
                  d['id'] != null ? d['id'].toString() : '';
                  final name = (d['name'] is String)
                      ? d['name'] as String
                      : (d['name']?.toString() ?? "Untitled");

                  return ListTile(
                    leading: const Icon(
                      Icons.dashboard,
                      color: Colors.blue,
                    ),
                    title: Text(name),
                    subtitle: const Text(
                      'Synced',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onLongPress: () =>
                        _showDashboardOptions(id, name),
                    onTap: () {
                      if (!mounted) return;
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => DashboardEditorPage(
                            dashboardId: id,
                            dashboardName: name,
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}