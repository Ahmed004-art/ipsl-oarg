import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show CountOption;
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'dashboard_page.dart';

/// Overview for examiners (work queue) and the Registrar/admin (system oversight).
class StaffDashboard extends StatefulWidget {
  final String role, name;
  const StaffDashboard({super.key, required this.role, required this.name});
  @override
  State<StaffDashboard> createState() => _StaffDashboardState();
}

class _StaffDashboardState extends State<StaffDashboard> {
  late Future<_Data> future = _load();

  Future<_Data> _load() async {
    final stats = Map<String, dynamic>.from(await sb.rpc('admin_stats'));
    final queue = List<Map<String, dynamic>>.from(await sb.from('applications')
        .select('id, title, ip_type, status, reference_no, submitted_at, examiner_id')
        .inFilter('status', ['submitted', 'under_examination', 'info_requested', 'published'])
        .order('submitted_at').limit(8));
    final pendingPays = await sb.from('payments').select('id').eq('status', 'pending').count(CountOption.exact);
    final openTickets = await sb.from('support_tickets').select('id').eq('status', 'open').count(CountOption.exact);
    final openOpps = await sb.from('oppositions').select('id').eq('status', 'pending').count(CountOption.exact);
    final expiring = await sb.from('applications').select('id').eq('status', 'registered')
        .lte('expires_at', DateTime.now().add(const Duration(days: 180)).toIso8601String().substring(0, 10)).count(CountOption.exact);
    return _Data(stats, queue, pendingPays.count, openTickets.count, openOpps.count, expiring.count);
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final admin = widget.role == 'admin';
    return RefreshIndicator(
      onRefresh: () async => setState(() => future = _load()),
      child: ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
        Constrained(
          child: FutureBuilder(
            future: future,
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(snap.error!, onRetry: () => setState(() => future = _load()));
              if (!snap.hasData) return const LoadingView();
              final d = snap.data!;
              final s = d.stats;
              final mine = d.queue.where((a) => a['examiner_id'] == sb.auth.currentUser?.id).length;
              final cards = admin
                  ? [
                      StatCard(label: 'Applications filed', value: '${s['total_apps']}', icon: Icons.folder_outlined, color: Brand.blue),
                      StatCard(label: 'Registered rights', value: '${s['registered']}', icon: Icons.workspace_premium_outlined, color: Brand.green),
                      StatCard(label: 'Revenue collected', value: money(s['revenue'] ?? 0), icon: Icons.payments_outlined, color: Colors.purple),
                      StatCard(label: 'Registered users', value: '${s['users']}', icon: Icons.people_alt_outlined, color: Colors.teal),
                    ]
                  : [
                      StatCard(label: 'Awaiting examination', value: '${s['pending']}', icon: Icons.inbox_outlined, color: Colors.orange),
                      StatCard(label: 'Assigned to me', value: '$mine', icon: Icons.person_pin_outlined, color: Brand.blue),
                      StatCard(label: 'Pending oppositions', value: '${d.opps}', icon: Icons.gavel_outlined, color: Brand.danger),
                      StatCard(label: 'Payments to verify', value: '${d.pays}', icon: Icons.receipt_long_outlined, color: Colors.purple),
                    ];
              final alerts = [
                if (d.pays > 0) (Icons.receipt_long_outlined, '${d.pays} payment(s) pending confirmation', '/payments', Colors.purple),
                if (d.tickets > 0) (Icons.support_agent_outlined, '${d.tickets} help-desk ticket(s) awaiting reply', '/support', Colors.orange),
                if (d.opps > 0 && !admin) (Icons.gavel_outlined, '${d.opps} opposition(s) to decide', '/review', Brand.danger),
                if (d.expiring > 0 && admin) (Icons.event_busy_outlined, '${d.expiring} registration(s) expire within 6 months', '/reports', Colors.blueGrey),
              ];
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                PageHeader('Welcome, ${widget.name}',
                    eyebrow: admin ? 'Registrar General · Administration' : 'Examination Division',
                    subtitle: admin
                        ? 'Oversee users, fees, revenue and the integrity of the register.'
                        : 'Examine applications, decide oppositions and grant registrations.',
                    actions: [
                      OutlinedButton(onPressed: () => context.go(admin ? '/reports' : '/gazette'), child: Text(admin ? 'Reports' : 'IP Gazette')),
                      FilledButton(onPressed: () => context.go(admin ? '/admin' : '/review'), child: Text(admin ? 'Manage users & fees' : 'Open examination queue')),
                    ]),
                const SizedBox(height: 22),
                GridView.count(
                  shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: wide ? 4 : 2, mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: wide ? 2.3 : 1.35,
                  children: cards,
                ),
                if (alerts.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  for (final a in alerts)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      color: a.$4.withValues(alpha: .07),
                      child: ListTile(
                        leading: Icon(a.$1, color: a.$4),
                        title: Text(a.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                        trailing: const Icon(Icons.chevron_right_outlined),
                        onTap: () => context.go(a.$3),
                      ),
                    ),
                ],
                const SizedBox(height: 20),
                SectionCard(
                  title: admin ? 'Applications in the pipeline' : 'Oldest pending applications',
                  trailing: admin ? null : TextButton(onPressed: () => context.go('/review'), child: const Text('Full queue')),
                  child: d.queue.isEmpty
                      ? const Text('No pending applications.')
                      : Column(children: [for (final a in d.queue) AppTile(a, basePath: 'staff')]),
                ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class _Data {
  final Map<String, dynamic> stats;
  final List<Map<String, dynamic>> queue;
  final int pays, tickets, opps, expiring;
  _Data(this.stats, this.queue, this.pays, this.tickets, this.opps, this.expiring);
}
