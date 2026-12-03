import 'package:flutter/material.dart';
import '../../core/models/comparison_record.dart';
import '../../core/services/diff_service.dart';
import '../../core/services/cloud_sync_service.dart';
import '../../core/services/local_database.dart';
import '../compare/result_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.active});
  final bool active;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<ComparisonRecord>> _history;
  final CloudSyncService _cloudSync = CloudSyncService();
  bool _syncing = false;

  @override
  void dispose() {
    _cloudSync.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      setState(_loadHistory);
      _syncCloudHistory();
    }
  }

  void _loadHistory() {
    _history = LocalDatabase.instance.all();
  }

  Future<void> _delete(ComparisonRecord record) async {
    try {
      await LocalDatabase.instance.delete(record.id!);
      if (mounted) {
        setState(_loadHistory);
        _syncCloudHistory();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete comparison: $error')),
        );
      }
    }
  }

  Future<void> _syncCloudHistory({bool manual = false}) async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final result = manual
          ? await _cloudSync.syncNow()
          : await _cloudSync.syncIfEnabled();
      if (!mounted) return;
      if (result != null) {
        setState(_loadHistory);
        if (manual) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Sync complete: ${result.uploaded} uploaded, '
                '${result.downloaded} downloaded, '
                '${result.deleted} deletions synced.',
              ),
            ),
          );
        }
      } else if (manual) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enable cloud sync in Profile before syncing.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              manual
                  ? 'Could not sync history: $error'
                  : 'History is saved locally. Cloud sync failed: $error',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('History'),
          actions: [
            IconButton(
              onPressed:
                  _syncing ? null : () => _syncCloudHistory(manual: true),
              tooltip: 'Sync cloud history',
              icon: _syncing
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_sync_outlined),
            ),
            IconButton(
              onPressed: () => setState(_loadHistory),
              tooltip: 'Refresh history',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: FutureBuilder<List<ComparisonRecord>>(
          future: _history,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                          'Could not load comparison history: ${snapshot.error}'),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => setState(_loadHistory),
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              );
            }
            final records = snapshot.data ?? [];
            if (records.isEmpty) {
              return const Center(child: Text('No saved comparisons yet.'));
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: records.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final record = records[index];
                return Card(
                  child: ListTile(
                    title: Text(record.title),
                    subtitle: Text(record.createdAt.toLocal().toString()),
                    leading: const Icon(Icons.compare_arrows),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ResultScreen(
                            original: record.originalText,
                            revised: record.revisedText,
                            lines: DiffService().compare(
                              record.originalText,
                              record.revisedText,
                            ),
                            ignoreCase: false,
                            ignoreWhitespace: false,
                            saveToHistory: false,
                          ),
                        ),
                      );
                    },
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(record),
                    ),
                  ),
                );
              },
            );
          },
        ),
      );
}
