import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/avatar.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class AdminPage extends StatelessWidget {
  const AdminPage({super.key});
  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return DefaultTabController(
      length: 3,
      child: Padding(
        padding: EdgeInsets.all(wide ? 32 : 16),
        child: Constrained(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PageHeader('Administration', subtitle: 'Manage users, roles and the official fee schedule.'),
            const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
              Tab(icon: Icon(Icons.manage_accounts_outlined), text: 'Users & roles'),
              Tab(icon: Icon(Icons.price_change_outlined), text: 'Fee schedule'),
              Tab(icon: Icon(Icons.backup_outlined), text: 'Data backup'),
            ]),
            const SizedBox(height: 16),
            const Expanded(child: TabBarView(children: [_Users(), _Fees(), _Backup()])),
          ]),
        ),
      ),
    );
  }
}

class _Users extends StatefulWidget {
  const _Users();
  @override
  State<_Users> createState() => _UsersState();
}

class _UsersState extends State<_Users> {
  late Future<List<Map<String, dynamic>>> future = _load();
  String q = '';
  Future<List<Map<String, dynamic>>> _load() async => List<Map<String, dynamic>>.from(await sb.from('profiles').select().order('created_at', ascending: false));

  Future<void> _update(Map u, Map<String, dynamic> patch) async {
    try {
      await sb.from('profiles').update(patch).eq('id', u['id']);
      if (mounted) toast(context, 'Updated ${u['full_name']}');
      setState(() => future = _load());
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const roleColors = {'applicant': Brand.blue, 'examiner': Colors.orange, 'admin': Brand.green};
    return Column(children: [
      TextField(onChanged: (v) => setState(() => q = v.toLowerCase()),
          decoration: const InputDecoration(isDense: true, hintText: 'Search users…', prefixIcon: Icon(Icons.search_outlined))),
      const SizedBox(height: 12),
      Expanded(
        child: FutureBuilder(
          future: future,
          builder: (context, snap) {
            if (snap.hasError) return ErrorView(snap.error!);
            if (!snap.hasData) return const LoadingView();
            final rows = snap.data!.where((u) => '${u['full_name']} ${u['email']}'.toLowerCase().contains(q)).toList();
            return ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final u = rows[i];
                final me = u['id'] == sb.auth.currentUser?.id;
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                    leading: UserAvatar(url: u['avatar_url'], name: u['full_name'], radius: 20),
                    title: Row(children: [
                      Flexible(child: Text(u['full_name'], style: const TextStyle(fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
                      if (u['is_active'] == false) const Padding(padding: EdgeInsets.only(left: 8), child: Chip(label: Text('Suspended'), visualDensity: VisualDensity.compact)),
                    ]),
                    subtitle: Text('${u['email']} • ${(u['role'] as String).toUpperCase()} • joined ${fmtDate(u['created_at'])}', style: TextStyle(color: roleColors[u['role']])),
                    trailing: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                      DropdownButton<String>(
                        value: u['role'], underline: const SizedBox(), borderRadius: BorderRadius.circular(6),
                        items: const ['applicant', 'examiner', 'admin'].map((r) => DropdownMenuItem(value: r, child: Text(r[0].toUpperCase() + r.substring(1)))).toList(),
                        onChanged: me ? null : (r) => _update(u, {'role': r}),
                      ),
                      if (!me)
                        IconButton(
                          tooltip: u['is_active'] == false ? 'Reactivate' : 'Suspend',
                          icon: Icon(u['is_active'] == false ? Icons.lock_open_outlined : Icons.block_outlined, color: u['is_active'] == false ? Brand.green : Brand.danger),
                          onPressed: () => _update(u, {'is_active': !(u['is_active'] ?? true)}),
                        ),
                    ]),
                  ),
                );
              },
            );
          },
        ),
      ),
    ]);
  }
}

class _Fees extends StatefulWidget {
  const _Fees();
  @override
  State<_Fees> createState() => _FeesState();
}

class _FeesState extends State<_Fees> {
  late Future<List<Map<String, dynamic>>> future = _load();
  Future<List<Map<String, dynamic>>> _load() async => List<Map<String, dynamic>>.from(await sb.from('fee_schedule').select().order('ip_type').order('id'));

  Future<void> _edit(Map f) async {
    final c = TextEditingController(text: '${f['amount_sle']}');
    final v = await showDialog<double>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${ipInfo(f['ip_type']).label} — ${f['item']}'),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount (SLE)', prefixText: 'SLE ')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, double.tryParse(c.text)), child: const Text('Save')),
        ],
      ),
    );
    if (v == null || v < 0) return;
    try {
      await sb.from('fee_schedule').update({'amount_sle': v}).eq('id', f['id']);
      setState(() => future = _load());
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(snap.error!);
          if (!snap.hasData) return const LoadingView();
          return ListView(children: [
            for (final f in snap.data!)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: IpBadge(f['ip_type'], size: 38),
                    title: Text(f['item'], style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(ipInfo(f['ip_type']).label),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(money(f['amount_sle']), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                      IconButton(onPressed: () => _edit(f), icon: const Icon(Icons.edit_outlined)),
                    ]),
                  ),
                ),
              ),
          ]);
        },
      );
}


class _Backup extends StatefulWidget {
  const _Backup();
  @override
  State<_Backup> createState() => _BackupState();
}

class _BackupState extends State<_Backup> {
  static const tables = ['profiles', 'applications', 'application_parties', 'copyrights', 'trademarks', 'patents',
    'industrial_designs', 'software_registrations', 'business_names', 'status_history', 'documents', 'payments',
    'examiner_notes', 'oppositions', 'support_tickets', 'ticket_messages', 'compliance_assessments', 'fee_schedule', 'audit_logs'];
  bool busy = false;
  String progress = '';

  Future<void> run() async {
    setState(() => busy = true);
    try {
      final out = <String, dynamic>{'generated_at': DateTime.now().toUtc().toIso8601String(), 'system': 'SLIPR OARG', 'tables': {}};
      for (final t in tables) {
        setState(() => progress = 'Exporting $t…');
        final rows = <dynamic>[];
        for (var from = 0;; from += 1000) {
          final page = await sb.from(t).select().range(from, from + 999);
          rows.addAll(page);
          if (page.length < 1000) break;
        }
        (out['tables'] as Map)[t] = rows;
      }
      final bytes = utf8.encode(const JsonEncoder.withIndent(' ').convert(out));
      await FilePicker.saveFile(fileName: 'ipsl_backup_${DateTime.now().toIso8601String().substring(0, 10)}.json', bytes: bytes, mimeType: 'application/json');
      if (mounted) toast(context, 'Backup exported (${(bytes.length / 1024).toStringAsFixed(0)} KB)');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
    if (mounted) setState(() { busy = false; progress = ''; });
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
        SectionCard(
          title: 'Backup & recovery',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Export a complete JSON snapshot of the register (all 19 tables). Store it offline on encrypted media. '
                'Uploaded documents remain in encrypted cloud storage with redundant replication.'),
            const SizedBox(height: 12),
            const InfoRow('Database', 'PostgreSQL (Supabase) — encrypted at rest (AES-256), TLS in transit'),
            const InfoRow('Documents', 'Private object storage, signed links that expire after 5 minutes'),
            const InfoRow('Recommended schedule', 'Weekly export + before every fee or role change'),
            const SizedBox(height: 16),
            if (busy) ...[LinearProgressIndicator(), const SizedBox(height: 8), Text(progress)],
            const SizedBox(height: 8),
            FilledButton.icon(onPressed: busy ? null : run, icon: const Icon(Icons.cloud_download_outlined), label: const Text('Export full backup')),
          ]),
        ),
      ]);
}
