import 'package:flutter/material.dart';

class WidgetPickerPage extends StatelessWidget {
  const WidgetPickerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final types = [
      {'type': 'note', 'label': 'Note'},
      {'type': 'timer', 'label': 'Timer'},
      {'type': 'chart', 'label': 'Chart'},
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Add widget')),
      body: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: types.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final t = types[i];
          return ListTile(
            title: Text(t['label']!),
            onTap: () {
              final payload = {
                'type': t['type'],
                'x': 0,
                'y': 0,
                'w': 4,
                'h': 3,
                'config':
                t['type'] == 'note' ? {'title': 'Note', 'text': ''} : {}
              };
              Navigator.of(context).pop(payload);
            },
          );
        },
      ),
    );
  }
}