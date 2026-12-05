import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

class SearchPage extends StatefulWidget {
  final bool publicMode;
  const SearchPage({super.key, this.publicMode = false});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final q = TextEditingController();
  String? type;
  List<Map<String, dynamic>> rows = [];
  bool loading = false;
  Timer? _deb;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (q.text.isEmpty && rows.isEmpty) {
      q.text = GoRouterState.of(context).uri.queryParameters['q'] ?? '';
      _search();
    }
  }

  Future<void> _search() async {
    setState(() => loading = true);
    try {
      var query = sb.from('public_register').select();
      final s = q.text.trim().replaceAll(RegExp(r'[,()]'), ' ');
      if (s.isNotEmpty) {
        query = query.or('title.ilike.%$s%,reference_no.ilike.%$s%,registration_no.ilike.%$s%,owner_name.ilike.%$s%,organization.ilike.%$s%');
      }
      if (type != null) query = query.eq('ip_type', type!);
      rows = List<Map<String, dynamic>>.from(await query.order('decided_at', ascending: false, nullsFirst: false).limit(60));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final body = ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
      Constrained(
        maxWidth: 1000,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const PageHeader('Public IP Register', subtitle: 'Search published and registered intellectual property in Sierra Leone.'),
          TextField(
            controller: q,
            onChanged: (_) { _deb?.cancel(); _deb = Timer(const Duration(milliseconds: 400), _search); },
            decoration: InputDecoration(
              hintText: 'Title, owner, reference or registration number…',
              prefixIcon: const Icon(Icons.search_outlined),
              suffixIcon: loading ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))) : null,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(label: const Text('All types'), selected: type == null, onSelected: (_) { setState(() => type = null); _search(); }),
            for (final ip in ipTypes)
              ChoiceChip(avatar: Icon(ip.icon, size: 16, color: ip.color), label: Text(ip.label), selected: type == ip.key,
                  onSelected: (_) { setState(() => type = ip.key); _search(); }),
          ]),
          const SizedBox(height: 20),
          Text('${rows.length} result(s)', style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.grey)),
          const SizedBox(height: 10),
          if (!loading && rows.isEmpty)
            const EmptyState(icon: Icons.search_off_outlined, title: 'No matches', message: 'Try a different search term or IP type.')
          else
            for (final (i, r) in rows.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    leading: IpBadge(r['ip_type'], size: 44),
                    title: Text(r['title'], style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text('${r['owner_name']}${r['organization'] != null && r['organization'] != '' ? ' • ${r['organization']}' : ''}\n'
                        '${r['registration_no'] ?? r['reference_no']} • ${ipInfo(r['ip_type']).label}'),
                    isThreeLine: true,
                    trailing: StatusChip(r['status']),
                    onTap: () => context.go('/verify/${r['id']}'),
                  ),
                ).animate().fadeIn(delay: (30 * i).ms),
              ),
        ]),
      ),
    ]);
    if (!widget.publicMode) return body;
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(onTap: () => context.go('/'), child: const BrandLogo(size: 32)),
        actions: [
          TextButton(onPressed: () => context.go(sb.auth.currentSession != null ? '/dashboard' : '/login'),
              child: Text(sb.auth.currentSession != null ? 'Dashboard' : 'Sign in')),
          const SizedBox(width: 12),
        ],
      ),
      body: body,
    );
  }
}
