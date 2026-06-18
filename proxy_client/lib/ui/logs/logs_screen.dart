import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LogsScreen extends ConsumerWidget {
  const LogsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Connection Logs'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              // Clear logs
            },
          )
        ],
      ),
      body: Container(
        color: Colors.black87,
        padding: const EdgeInsets.all(12),
        width: double.infinity,
        child: SingleChildScrollView(
          child: const Text(
            '[INFO] Proxy engine started...\n'
            '[INFO] Loaded 340 rules.\n'
            '[INFO] Connection to Node 1 successful.\n'
            'Waiting for traffic...',
            style: TextStyle(
              fontFamily: 'monospace',
              color: Colors.greenAccent,
            ),
          ),
        ),
      ),
    );
  }
}