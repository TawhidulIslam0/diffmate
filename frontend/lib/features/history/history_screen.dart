import 'package:flutter/material.dart';
import '../../core/models/comparison_record.dart';
import '../../core/services/local_database.dart';
import '../../core/services/diff_service.dart';
import '../compare/result_screen.dart';

class HistoryScreen extends StatefulWidget { const HistoryScreen({super.key}); @override State<HistoryScreen> createState() => _HistoryScreenState(); }
class _HistoryScreenState extends State<HistoryScreen> {
  Future<List<ComparisonRecord>> _records() => LocalDatabase.instance.all();
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('History')), body: FutureBuilder<List<ComparisonRecord>>(
    future: _records(), builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
      final records = snapshot.data ?? [];
      if (records.isEmpty) return const Center(child: Text('No saved comparisons yet.'));
      return ListView.separated(padding: const EdgeInsets.all(16), itemCount: records.length, separatorBuilder: (_, __) => const SizedBox(height: 8), itemBuilder: (context, index) {
        final record = records[index];
        return Card(child: ListTile(title: Text(record.title), subtitle: Text(record.createdAt.toLocal().toString()), leading: const Icon(Icons.compare_arrows), onTap: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(original: record.originalText, revised: record.revisedText, lines: DiffService().compare(record.originalText, record.revisedText), ignoreCase: false, ignoreWhitespace: false)));
        }, trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async { await LocalDatabase.instance.delete(record.id!); setState(() {}); })));
      });
    }));
}
