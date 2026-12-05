import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Official IP Gazette: applications published for opposition (60-day window).
class GazettePage extends StatefulWidget {
  final bool publicMode;
  const GazettePage({super.key, this.publicMode = false});
  @override
  State<GazettePage> createState() => _GazettePageState();
}

class _GazettePageState extends State<GazettePage> {
  late Future<List<Map<String, dynamic>>> future = _load();
  String? type;
  Future<List<Map<String, dynamic>>> _load() async {
    var q = sb.from('public_gazette').select();
    if (type != null) q = q.eq('ip_type', type!);
    return List<Map<String, dynamic>>.from(await q.order('published_at', ascending: false));
  }

  Future<void> _oppose(Map g) async {
    if (sb.auth.currentSession == null) {
      context.go('/login?next=${Uri.encodeComponent('/gazette')}');
      return;
    }
    final grounds = ValueNotifier('Likelihood of confusion with an earlier mark');
    final statement = TextEditingController(), earlier = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Notice of opposition\n${g['title']}'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ValueListenableBuilder(
                valueListenable: grounds,
                builder: (_, v, _) => DropdownButtonFormField<String>(
                  initialValue: v,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Grounds'),
                  items: const [
                    'Likelihood of confusion with an earlier mark',
                    'Earlier unregistered rights / prior use',
                    'Lack of novelty (prior art)',
                    'Descriptive or non-distinctive',
                    'Application filed in bad faith',
                    'Contrary to public order or morality',
                    'Applicant is not the owner / author',
                  ].map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (x) => grounds.value = x!,
                ),
              ),
              const SizedBox(height: 12),
              TextField(controller: earlier, decoration: const InputDecoration(labelText: 'Earlier right relied on (reg. no., mark, publication)')),
              const SizedBox(height: 12),
              TextField(controller: statement, maxLines: 5, decoration: const InputDecoration(labelText: 'Statement of facts and arguments')),
              const SizedBox(height: 8),
              const Text('Oppositions are shared with the applicant and decided by an OARG examiner.', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, statement.text.trim().length >= 20), child: const Text('File opposition')),
        ],
      ),
    );
    if (ok != true) {
      if (ok == false && statement.text.isNotEmpty && statement.text.trim().length < 20 && mounted) {
        toast(context, 'Please give a fuller statement (20+ characters)', error: true);
      }
      return;
    }
    try {
      await sb.from('oppositions').insert({
        'application_id': g['id'], 'opponent_id': sb.auth.currentUser!.id,
        'grounds': grounds.value, 'statement': statement.text.trim(), 'earlier_right': earlier.text.trim(),
      });
      if (mounted) toast(context, 'Opposition filed. The examiner and applicant have been notified.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final body = ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
      Constrained(
        maxWidth: 1000,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const PageHeader('Official IP Gazette',
              subtitle: 'Applications published for opposition. Any interested party may oppose within 60 days of publication.'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(label: const Text('All'), selected: type == null, onSelected: (_) => setState(() { type = null; future = _load(); })),
            for (final ip in ipTypes)
              ChoiceChip(avatar: Icon(ip.icon, size: 16, color: ip.color), label: Text(ip.label), selected: type == ip.key,
                  onSelected: (_) => setState(() { type = ip.key; future = _load(); })),
          ]),
          const SizedBox(height: 18),
          FutureBuilder(
            future: future,
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(snap.error!);
              if (!snap.hasData) return const LoadingView();
              if (snap.data!.isEmpty) {
                return const EmptyState(icon: Icons.newspaper_outlined, title: 'No publications', message: 'There are no applications currently open for opposition.');
              }
              return Column(children: [
                for (final (i, g) in snap.data!.indexed) _entry(g).animate().fadeIn(delay: (40 * i).ms).slideY(begin: .05),
              ]);
            },
          ),
        ]),
      ),
    ]);
    if (!widget.publicMode) return body;
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(onTap: () => context.go('/'), child: const BrandLogo(size: 32)),
        actions: [TextButton(onPressed: () => context.go(sb.auth.currentSession != null ? '/dashboard' : '/login'),
            child: Text(sb.auth.currentSession != null ? 'Dashboard' : 'Sign in')), const SizedBox(width: 12)],
      ),
      body: body,
    );
  }

  Widget _entry(Map g) {
    final deadline = DateTime.parse(g['opposition_deadline']);
    final left = deadline.difference(DateTime.now()).inDays;
    final open = left >= 0;
    final pct = (1 - (left / 60)).clamp(0.0, 1.0);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IpBadge(g['ip_type'], size: 46),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g['title'], style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
              Text('${g['reference_no']} • ${ipInfo(g['ip_type']).label} • Published ${fmtDate(g['published_at'])}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ])),
          ]),
          const SizedBox(height: 12),
          InfoRow('Applicant', '${g['applicant_name']}${(g['organization'] ?? '').toString().isNotEmpty ? ' (${g['organization']})' : ''}'),
          if (g['nice_classes'] != null) InfoRow('Nice classes', (g['nice_classes'] as List).join(', ')),
          if (g['goods_services'] != null) InfoRow('Goods / services', g['goods_services']),
          if ((g['description'] ?? '').toString().isNotEmpty) InfoRow('Description', g['description']),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(open ? 'Opposition period: $left days left (until ${fmtDate(g['opposition_deadline'])})' : 'Opposition period closed',
                    style: TextStyle(fontWeight: FontWeight.w700, color: open ? (left < 10 ? Colors.orange : Brand.green) : Colors.grey, fontSize: 13)),
                const SizedBox(height: 6),
                ClipRRect(borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: pct, minHeight: 6, color: left < 10 ? Colors.orange : Brand.green)),
              ]),
            ),
            const SizedBox(width: 16),
            if (open) OutlinedButton.icon(onPressed: () => _oppose(g), icon: const Icon(Icons.gavel_outlined, size: 18), label: const Text('Oppose')),
          ]),
        ]),
      ),
    );
  }
}
