import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class PaymentsPage extends StatefulWidget {
  const PaymentsPage({super.key});
  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<PaymentsPage> {
  String status = 'pending';
  late Future<List<Map<String, dynamic>>> future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    var q = sb.from('payments').select('*, applications(id, title, reference_no, ip_type), payer:profiles!payments_payer_id_fkey(full_name)');
    if (status != 'all') q = q.eq('status', status);
    return List<Map<String, dynamic>>.from(await q.order('paid_at', ascending: false));
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
      Constrained(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const PageHeader('Payments', subtitle: 'All payments are settled automatically by Monime — confirmed, cancelled or expired. No manual verification.'),
          Wrap(spacing: 8, children: [
            for (final s in ['pending', 'verified', 'expired', 'cancelled', 'failed', 'all'])
              ChoiceChip(label: Text(s[0].toUpperCase() + s.substring(1)), selected: status == s,
                  onSelected: (_) => setState(() { status = s; future = _load(); })),
          ]),
          const SizedBox(height: 18),
          FutureBuilder(
            future: future,
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(snap.error!);
              if (!snap.hasData) return const LoadingView();
              final rows = snap.data!;
              if (rows.isEmpty) return const EmptyState(icon: Icons.receipt_long_outlined, title: 'No payments', message: 'Nothing to reconcile.');
              final total = rows.fold<double>(0, (s, p) => s + (p['amount_sle'] as num));
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${rows.length} payment(s) • ${money(total)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                for (final p in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        leading: IpBadge(p['applications']?['ip_type'] ?? 'copyright', size: 40),
                        title: Text('${money(p['amount_sle'])}  •  ${p['transaction_ref']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('${p['payer']?['full_name']} • ${p['method'].toString().replaceAll('_', ' ')}'
                            '${p['payer_msisdn'] != null ? ' • ${p['payer_msisdn']}' : ''}\n'
                            '${p['applications']?['title']} (${p['applications']?['reference_no'] ?? 'draft'}) • ${fmtDateTime(p['paid_at'])}'),
                        isThreeLine: true,
                        onTap: () => context.go('/applications/${p['applications']['id']}'),
                        trailing: Text(p['status'] == 'pending' ? 'awaiting payment' : p['status'], style: TextStyle(fontWeight: FontWeight.w800,
                            color: {'verified': Brand.green, 'pending': Colors.orange, 'expired': Colors.blueGrey, 'cancelled': Colors.grey}[p['status']] ?? Brand.danger)),
                      ),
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
