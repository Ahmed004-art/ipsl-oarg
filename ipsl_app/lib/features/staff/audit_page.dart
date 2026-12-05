import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

class AuditPage extends StatefulWidget {
  const AuditPage({super.key});
  @override
  State<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends State<AuditPage> {
  String? table;
  late Future<List<Map<String, dynamic>>> future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    var q = sb.from('audit_logs').select();
    if (table != null) q = q.eq('table_name', table!);
    final logs = List<Map<String, dynamic>>.from(await q.order('created_at', ascending: false).limit(200));
    final ids = logs.map((l) => l['actor_id']).whereType<String>().toSet().toList();
    final names = ids.isEmpty ? <Map<String, dynamic>>[] : List<Map<String, dynamic>>.from(await sb.from('profiles').select('id, full_name').inFilter('id', ids));
    final map = {for (final n in names) n['id']: n['full_name']};
    for (final l in logs) {
      l['actor'] = map[l['actor_id']] ?? 'System';
    }
    return logs;
  }

  String _changes(Map l) {
    if (l['action'] != 'UPDATE') return '';
    final o = Map<String, dynamic>.from(l['old_data'] ?? {}), n = Map<String, dynamic>.from(l['new_data'] ?? {});
    return n.keys.where((k) => k != 'updated_at' && '${o[k]}' != '${n[k]}').map((k) => '$k: ${o[k]} → ${n[k]}').join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    const colors = {'INSERT': Colors.green, 'UPDATE': Colors.blue, 'DELETE': Colors.red};
    return ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
      Constrained(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageHeader('Audit Logs', subtitle: 'Tamper-evident record of every change, written by database triggers.',
              actions: [IconButton.filledTonal(onPressed: () => setState(() => future = _load()), icon: const Icon(Icons.refresh_outlined))]),
          Wrap(spacing: 8, children: [
            for (final t in [null, 'applications', 'payments', 'documents', 'profiles', 'fee_schedule'])
              ChoiceChip(label: Text(t ?? 'All'), selected: table == t, onSelected: (_) => setState(() { table = t; future = _load(); })),
          ]),
          const SizedBox(height: 16),
          FutureBuilder(
            future: future,
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(snap.error!);
              if (!snap.hasData) return const LoadingView();
              if (snap.data!.isEmpty) return const EmptyState(icon: Icons.history_outlined, title: 'No activity', message: 'Changes will be logged here.');
              return Column(children: [
                for (final l in snap.data!)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ExpansionTile(
                      shape: const Border(),
                      leading: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: colors[l['action']]!.withValues(alpha: .12), borderRadius: BorderRadius.circular(8)),
                        child: Text(l['action'], style: TextStyle(color: colors[l['action']], fontWeight: FontWeight.w800, fontSize: 11)),
                      ),
                      title: Text('${l['actor']} • ${l['table_name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${fmtDateTime(l['created_at'])}${_changes(l).isNotEmpty ? '\n${_changes(l).split('\n').first}' : ''}'),
                      childrenPadding: const EdgeInsets.all(16),
                      children: [
                        SelectableText(const JsonEncoder.withIndent('  ').convert(l['new_data'] ?? l['old_data']),
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                      ],
                    ),
                  ),
              ]);
            },
          ),
        ]),
      ),
    ]);
  }
}
