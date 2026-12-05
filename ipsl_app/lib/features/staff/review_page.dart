import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});
  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  String tab = 'submitted';
  String? type;
  bool mine = false;
  String q = '';
  late Future<List<Map<String, dynamic>>> future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    var query = sb.from('applications').select('*, applicant:profiles!applications_applicant_id_fkey(full_name), '
        'examiner:profiles!applications_examiner_id_fkey(full_name), payments(status)').neq('status', 'draft');
    if (tab != 'all') query = query.eq('status', tab);
    if (type != null) query = query.eq('ip_type', type!);
    if (mine) query = query.eq('examiner_id', sb.auth.currentUser!.id);
    return List<Map<String, dynamic>>.from(await query.order('submitted_at', ascending: true));
  }

  void reload() => setState(() => future = _load());

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    const tabs = ['submitted', 'under_examination', 'info_requested', 'published', 'registered', 'rejected', 'all'];
    return ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
      Constrained(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageHeader('Examination Queue', subtitle: 'Oldest first. Examine, request information, publish and grant registrations.',
              actions: [IconButton.filledTonal(onPressed: reload, icon: const Icon(Icons.refresh_outlined))]),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final s in tabs)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: s == 'all' ? null : Icon(statusInfo(s).icon, size: 16, color: statusInfo(s).color),
                    label: Text(s == 'all' ? 'All' : statusInfo(s).label),
                    selected: tab == s,
                    onSelected: (_) { tab = s; reload(); },
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(
              width: 320,
              child: TextField(onChanged: (v) => setState(() => q = v.toLowerCase()),
                  decoration: const InputDecoration(isDense: true, hintText: 'Filter by title, ref, applicant…', prefixIcon: Icon(Icons.filter_list_outlined))),
            ),
            DropdownButton<String?>(
              value: type, hint: const Text('All IP types'), borderRadius: BorderRadius.circular(6),
              items: [const DropdownMenuItem(value: null, child: Text('All IP types')), ...ipTypes.map((i) => DropdownMenuItem(value: i.key, child: Text(i.label)))],
              onChanged: (v) { type = v; reload(); },
            ),
            FilterChip(label: const Text('Assigned to me'), selected: mine, onSelected: (v) { mine = v; reload(); }),
          ]),
          const SizedBox(height: 18),
          FutureBuilder(
            future: future,
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(snap.error!, onRetry: reload);
              if (!snap.hasData) return const LoadingView();
              final rows = snap.data!.where((a) => q.isEmpty ||
                  '${a['title']} ${a['reference_no']} ${a['applicant']?['full_name']}'.toLowerCase().contains(q)).toList();
              if (rows.isEmpty) return const EmptyState(icon: Icons.task_alt_outlined, title: 'Queue is clear', message: 'No applications in this state.');
              return Card(
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: wide ? 1100 : 800),
                    child: DataTable(
                      headingRowColor: WidgetStatePropertyAll(Theme.of(context).colorScheme.primary.withValues(alpha: .06)),
                      showCheckboxColumn: false,
                      columns: const [
                        DataColumn(label: Text('Application')),
                        DataColumn(label: Text('Reference')),
                        DataColumn(label: Text('Applicant')),
                        DataColumn(label: Text('Filed')),
                        DataColumn(label: Text('Waiting')),
                        DataColumn(label: Text('Fee')),
                        DataColumn(label: Text('Status')),
                      ],
                      rows: [
                        for (final a in rows)
                          DataRow(
                            onSelectChanged: (_) => context.go('/applications/${a['id']}'),
                            cells: [
                              DataCell(Row(children: [
                                IpBadge(a['ip_type'], size: 30),
                                const SizedBox(width: 10),
                                ConstrainedBox(constraints: const BoxConstraints(maxWidth: 240),
                                    child: Text(a['title'], overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                              ])),
                              DataCell(Text(a['reference_no'] ?? '—')),
                              DataCell(Text(a['applicant']?['full_name'] ?? '')),
                              DataCell(Text(fmtDate(a['submitted_at']))),
                              DataCell(_age(a['submitted_at'])),
                              DataCell(_feeChip(a['payments'] as List)),
                              DataCell(StatusChip(a['status'])),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ).animate().fadeIn();
            },
          ),
        ]),
      ),
    ]);
  }

  Widget _age(String? submitted) {
    if (submitted == null) return const Text('—');
    final d = DateTime.now().difference(DateTime.parse(submitted)).inDays;
    final c = d > 30 ? Colors.red : d > 14 ? Colors.orange : Colors.green;
    return Text('$d day${d == 1 ? '' : 's'}', style: TextStyle(color: c, fontWeight: FontWeight.w700));
  }

  Widget _feeChip(List pays) {
    final v = pays.any((p) => p['status'] == 'verified');
    final p = pays.any((p) => p['status'] == 'pending');
    return Text(v ? 'Verified' : p ? 'Pending' : 'Unpaid',
        style: TextStyle(fontWeight: FontWeight.w700, color: v ? Colors.green : p ? Colors.orange : Colors.red));
  }
}
