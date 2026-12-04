import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/repo.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../dashboard/dashboard_page.dart';
import 'certificate.dart';
import 'payment_sheet.dart';

final appDetailProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) async {
  final a = await Repo.application(id);
  // Sync any pending Monime payment of the current user directly with Monime (webhook fallback).
  final pending = (a['payments'] as List).where((p) =>
      p['status'] == 'pending' && p['provider'] == 'monime' && p['payer_id'] == sb.auth.currentUser?.id);
  if (pending.isEmpty) return a;
  var changed = false;
  for (final p in pending) {
    try {
      final r = await sb.functions.invoke('monime-checkout', body: {'action': 'status', 'payment_id': p['id']});
      if ((r.data as Map)['status'] != 'pending') changed = true;
    } catch (_) {}
  }
  return changed ? Repo.application(id) : a;
});

class ApplicationDetailPage extends ConsumerWidget {
  final String id;
  const ApplicationDetailPage({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(appDetailProvider(id));
    final role = ref.watch(profileProvider).value?['role'] ?? 'applicant';
    final staff = role != 'applicant';
    final examiner = role == 'examiner';
    final wide = isWide(context);
    return async.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(appDetailProvider(id))),
      data: (a) {
        void reload() {
          ref.invalidate(appDetailProvider(id));
          ref.invalidate(myAppsProvider);
        }
        final mine = a['applicant_id'] == sb.auth.currentUser?.id;
        final main = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _DetailsCard(a),
          const SizedBox(height: 20),
          _DocumentsCard(a, canUpload: mine && ['draft', 'info_requested', 'submitted'].contains(a['status']), onChanged: reload),
          const SizedBox(height: 20),
          _PaymentsCard(a, staff: staff, mine: mine, onChanged: reload),
          const SizedBox(height: 20),
          _RemarksCard(a, staff: staff),
        ]);
        final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (a['status'] == 'registered') _CertificateCard(a),
          if (a['status'] == 'registered') const SizedBox(height: 20),
          if (mine && a['status'] == 'registered' && a['ip_type'] != 'copyright' && a['ip_type'] != 'software') ...[
            _RenewalCard(a, onChanged: reload), const SizedBox(height: 20)],
          if (examiner) ...[_ExaminerPanel(a, onChanged: reload), const SizedBox(height: 20)],
          if ((a['oppositions'] as List? ?? []).isNotEmpty) ...[_OppositionsCard(a, staff: examiner, onChanged: reload), const SizedBox(height: 20)],
          if (mine && a['status'] == 'info_requested') ...[_ResubmitCard(a, onChanged: reload), const SizedBox(height: 20)],
          _TimelineCard(a),
        ]);
        return ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
          Constrained(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextButton.icon(
                style: TextButton.styleFrom(alignment: Alignment.centerLeft),
                onPressed: () => context.go(staff && !mine ? '/review' : '/applications'),
                icon: const Icon(Icons.arrow_back_rounded), label: const Text('Back')),
              const SizedBox(height: 8),
              _Header(a),
              const SizedBox(height: 20),
              _ProgressBar(a['status']),
              const SizedBox(height: 24),
              if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 3, child: main),
                  const SizedBox(width: 20),
                  Expanded(flex: 2, child: side),
                ])
              else ...[side, const SizedBox(height: 20), main],
            ]),
          ),
        ]);
      },
    );
  }
}

class _Header extends StatelessWidget {
  final Map<String, dynamic> a;
  const _Header(this.a);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ip = ipInfo(a['ip_type']);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Wrap(spacing: 18, runSpacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
          IpBadge(a['ip_type'], size: 64),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a['title'], style: t.headlineSmall),
            const SizedBox(height: 4),
            Text('${ip.label}  •  ${a['reference_no'] ?? 'Draft'}${a['registration_no'] != null ? '  •  Reg. ${a['registration_no']}' : ''}',
                style: t.bodyMedium?.copyWith(color: t.bodyMedium?.color?.withValues(alpha: .6))),
          ]),
          StatusChip(a['status'], large: true),
        ]),
      ),
    ).animate().fadeIn();
  }
}

class _ProgressBar extends StatelessWidget {
  final String status;
  const _ProgressBar(this.status);
  @override
  Widget build(BuildContext context) {
    if (status == 'draft' || status == 'rejected' || status == 'withdrawn') return const SizedBox.shrink();
    final idx = status == 'info_requested' ? 1 : statusFlow.indexOf(status);
    return Row(children: [
      for (var i = 0; i < statusFlow.length; i++) ...[
        Expanded(
          child: Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              height: 8,
              decoration: BoxDecoration(
                gradient: i <= idx ? Brand.heroGradient : null,
                color: i <= idx ? null : Theme.of(context).dividerTheme.color,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 8),
            Text(statusInfo(statusFlow[i]).label,
                style: TextStyle(fontSize: 12, fontWeight: i == idx ? FontWeight.w800 : FontWeight.w500,
                    color: i <= idx ? null : Colors.grey)),
          ]),
        ),
        if (i < statusFlow.length - 1) const SizedBox(width: 8),
      ],
    ]);
  }
}

class _DetailsCard extends StatelessWidget {
  final Map<String, dynamic> a;
  const _DetailsCard(this.a);
  @override
  Widget build(BuildContext context) {
    final d = Repo.detailOf(a) ?? {};
    final parties = (a['application_parties'] as List? ?? []);
    final applicant = a['applicant'] ?? {};
    String pretty(String k) => k.replaceAll('_', ' ').replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase());
    return SectionCard(
      title: 'Application details',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if ((a['description'] ?? '').toString().isNotEmpty) ...[Text(a['description']), const Divider(height: 28)],
        for (final e in d.entries)
          if (e.key != 'application_id' && e.value != null && '${e.value}'.isNotEmpty)
            InfoRow(pretty(e.key), e.value is List
                ? (e.value as List).map((c) => e.key == 'nice_classes' ? '$c – ${niceClasses[c]}' : '$c').join('\n')
                : e.value is bool ? (e.value ? 'Yes' : 'No') : '${e.value}'),
        const Divider(height: 28),
        InfoRow('Applicant', '${applicant['full_name'] ?? ''} (${applicant['email'] ?? ''})'),
        if ((applicant['organization'] ?? '').toString().isNotEmpty) InfoRow('Organisation', applicant['organization']),
        for (final p in parties) InfoRow(pretty(p['role']), '${p['full_name']} • ${p['nationality'] ?? ''}${(p['address'] ?? '').toString().isNotEmpty ? ' • ${p['address']}' : ''}'),
        InfoRow('Submitted', fmtDateTime(a['submitted_at'])),
        if (a['examiner'] != null) InfoRow('Examiner', a['examiner']['full_name']),
        if (a['expires_at'] != null) InfoRow('Protection until', fmtDate(a['expires_at'])),
      ]),
    );
  }
}

class _DocumentsCard extends StatelessWidget {
  final Map<String, dynamic> a;
  final bool canUpload;
  final VoidCallback onChanged;
  const _DocumentsCard(this.a, {required this.canUpload, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final docs = (a['documents'] as List? ?? []);
    return SectionCard(
      title: 'Documents (${docs.length})',
      child: docs.isEmpty
          ? const Text('No documents uploaded.')
          : Column(children: [
              for (final d in docs)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon((d['mime_type'] ?? '').toString().contains('pdf') ? Icons.picture_as_pdf_rounded
                      : (d['mime_type'] ?? '').toString().contains('image') ? Icons.image_rounded : Icons.insert_drive_file_rounded, color: Brand.blue),
                  title: Text(d['file_name'], style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${d['doc_type']} • ${((d['size_bytes'] ?? 0) / 1024).toStringAsFixed(0)} KB • ${fmtDate(d['uploaded_at'])}'),
                  trailing: IconButton(
                    tooltip: 'Open (secure link, expires in 5 min)',
                    icon: const Icon(Icons.open_in_new_rounded),
                    onPressed: () async {
                      try {
                        final url = await Repo.signedUrl(d['storage_path']);
                        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
                      } catch (e) {
                        if (context.mounted) toast(context, friendlyError(e), error: true);
                      }
                    },
                  ),
                ),
            ]),
    );
  }
}

class _PaymentsCard extends StatelessWidget {
  final Map<String, dynamic> a;
  final bool staff, mine;
  final VoidCallback onChanged;
  const _PaymentsCard(this.a, {required this.staff, required this.mine, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final pays = (a['payments'] as List? ?? []);
    final colors = {'pending': Colors.orange, 'verified': Brand.green, 'failed': Brand.danger, 'refunded': Colors.blueGrey};
    return SectionCard(
      title: 'Payments',
      trailing: mine && pays.where((p) => p['status'] != 'failed').isEmpty && a['status'] != 'draft'
          ? FilledButton.tonal(
              onPressed: () async {
                final fee = await Repo.feeFor(a['ip_type'], classes: ((Repo.detailOf(a)?['nice_classes'] ?? [1]) as List).length);
                if (context.mounted && await showPaymentSheet(context, appId: a['id'], amount: fee, title: a['title']) != null) onChanged();
              },
              child: const Text('Pay fee'))
          : null,
      child: pays.isEmpty
          ? const Text('No payments recorded.')
          : Column(children: [
              for (final p in pays)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(backgroundColor: (colors[p['status']] ?? Colors.grey).withValues(alpha: .15),
                      child: Icon(Icons.receipt_rounded, color: colors[p['status']])),
                  title: Text('${money(p['amount_sle'])} • ${p['purpose'] == 'renewal' ? 'Renewal' : 'Filing'} • ${p['method'].toString().replaceAll('_', ' ')}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${p['transaction_ref']} • ${fmtDateTime(p['paid_at'])}'),
                  trailing: staff && p['status'] == 'pending'
                      ? Wrap(spacing: 4, children: [
                          IconButton(tooltip: 'Verify', icon: const Icon(Icons.check_circle_rounded, color: Brand.green), onPressed: () async {
                            await sb.from('payments').update({'status': 'verified', 'verified_by': sb.auth.currentUser!.id}).eq('id', p['id']);
                            onChanged();
                          }),
                          IconButton(tooltip: 'Mark failed', icon: const Icon(Icons.cancel_rounded, color: Brand.danger), onPressed: () async {
                            await sb.from('payments').update({'status': 'failed', 'verified_by': sb.auth.currentUser!.id}).eq('id', p['id']);
                            onChanged();
                          }),
                        ])
                      : Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
                          Chip(label: Text(p['status'], style: TextStyle(color: colors[p['status']], fontWeight: FontWeight.w700)),
                              backgroundColor: (colors[p['status']] ?? Colors.grey).withValues(alpha: .1), side: BorderSide.none),
                          if (p['status'] == 'verified')
                            IconButton(tooltip: 'Download receipt', icon: const Icon(Icons.receipt_long_rounded, color: Brand.green),
                                onPressed: () => downloadReceipt(Map<String, dynamic>.from(p), a)),
                        ]),
                ),
            ]),
    );
  }
}

class _RemarksCard extends StatelessWidget {
  final Map<String, dynamic> a;
  final bool staff;
  const _RemarksCard(this.a, {required this.staff});
  @override
  Widget build(BuildContext context) {
    final notes = List<Map<String, dynamic>>.from(a['examiner_notes'] ?? [])..sort((x, y) => y['created_at'].compareTo(x['created_at']));
    if (notes.isEmpty) return const SizedBox.shrink();
    return SectionCard(
      title: 'Examiner remarks',
      child: Column(children: [
        for (final n in notes)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: (n['is_internal'] ? Colors.purple : Brand.blue).withValues(alpha: .06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(n['is_internal'] ? Icons.lock_rounded : Icons.chat_bubble_rounded, size: 14, color: n['is_internal'] ? Colors.purple : Brand.blue),
                const SizedBox(width: 6),
                Text(n['is_internal'] ? 'Internal note' : 'Message to applicant', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text(fmtDateTime(n['created_at']), style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ]),
              const SizedBox(height: 6),
              Text(n['note']),
            ]),
          ),
      ]),
    );
  }
}

class _TimelineCard extends StatelessWidget {
  final Map<String, dynamic> a;
  const _TimelineCard(this.a);
  @override
  Widget build(BuildContext context) {
    final h = List<Map<String, dynamic>>.from(a['status_history'] ?? [])..sort((x, y) => y['changed_at'].compareTo(x['changed_at']));
    return SectionCard(
      title: 'Tracking history',
      child: Column(children: [
        for (final (i, e) in h.indexed)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Column(children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: statusInfo(e['to_status']).color.withValues(alpha: .15), shape: BoxShape.circle),
                  child: Icon(statusInfo(e['to_status']).icon, size: 16, color: statusInfo(e['to_status']).color),
                ),
                if (i < h.length - 1) Expanded(child: Container(width: 2, color: Theme.of(context).dividerTheme.color)),
              ]),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 18, top: 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(statusInfo(e['to_status']).label, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(fmtDateTime(e['changed_at']), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  ]),
                ),
              ),
            ]),
          ).animate().fadeIn(delay: (60 * i).ms).slideX(begin: .1),
      ]),
    );
  }
}

class _CertificateCard extends StatefulWidget {
  final Map<String, dynamic> a;
  const _CertificateCard(this.a);
  @override
  State<_CertificateCard> createState() => _CertificateCardState();
}

class _CertificateCardState extends State<_CertificateCard> {
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.workspace_premium_rounded, color: Brand.gold, size: 40),
        const SizedBox(height: 10),
        const Text('Registration granted', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
        const SizedBox(height: 4),
        Text('${widget.a['registration_no']}\nValid until ${fmtDate(widget.a['expires_at'])}', style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Brand.greenDeep),
            onPressed: busy ? null : () async {
              setState(() => busy = true);
              try { await downloadCertificate(widget.a); } catch (e) { if (context.mounted) toast(context, friendlyError(e), error: true); }
              if (mounted) setState(() => busy = false);
            },
            icon: const Icon(Icons.download_rounded), label: const Text('Download certificate')),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
            onPressed: () => previewCertificate(widget.a),
            icon: const Icon(Icons.print_rounded), label: const Text('Print')),
        ]),
      ]),
    ).animate().fadeIn().shimmer(delay: 400.ms, duration: 1200.ms, color: Colors.white24);
  }
}

class _ResubmitCard extends StatefulWidget {
  final Map<String, dynamic> a;
  final VoidCallback onChanged;
  const _ResubmitCard(this.a, {required this.onChanged});
  @override
  State<_ResubmitCard> createState() => _ResubmitCardState();
}

class _ResubmitCardState extends State<_ResubmitCard> {
  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.orange.withValues(alpha: .08),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Row(children: [Icon(Icons.info_rounded, color: Colors.orange), SizedBox(width: 8), Text('Action required', style: TextStyle(fontWeight: FontWeight.w800))]),
          const SizedBox(height: 8),
          const Text('Read the examiner\'s remarks, update your application or upload documents, then resubmit.'),
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: () => context.go('/apply?type=${widget.a['ip_type']}&draft=${widget.a['id']}'),
              icon: const Icon(Icons.edit_rounded), label: const Text('Edit application')),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () async {
              try {
                await sb.from('applications').update({'status': 'submitted'}).eq('id', widget.a['id']);
                widget.onChanged();
                if (context.mounted) toast(context, 'Application resubmitted');
              } catch (e) {
                if (context.mounted) toast(context, friendlyError(e), error: true);
              }
            },
            icon: const Icon(Icons.send_rounded), label: const Text('Resubmit')),
        ]),
      ),
    );
  }
}

/// Examiner / Registrar actions.
class _ExaminerPanel extends StatefulWidget {
  final Map<String, dynamic> a;
  final VoidCallback onChanged;
  const _ExaminerPanel(this.a, {required this.onChanged});
  @override
  State<_ExaminerPanel> createState() => _ExaminerPanelState();
}

class _ExaminerPanelState extends State<_ExaminerPanel> {
  final note = TextEditingController();
  bool busy = false;

  Future<void> act(String status, {bool requireNote = false, bool internal = false}) async {
    if (requireNote && note.text.trim().isEmpty) return toast(context, 'Please write a remark for the applicant', error: true);
    setState(() => busy = true);
    try {
      await Repo.setStatus(widget.a['id'], status, note: note.text, internal: internal);
      note.clear();
      widget.onChanged();
      if (mounted) toast(context, 'Status updated to ${statusInfo(status).label}');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.a['status'];
    final paid = (widget.a['payments'] as List).any((p) => p['status'] == 'verified');
    final openOpp = (widget.a['oppositions'] as List? ?? []).any((o) => o['status'] == 'pending');
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Brand.blue, width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Row(children: [
            Icon(Icons.fact_check_rounded, color: Brand.blue),
            SizedBox(width: 8),
            Text('Examination actions', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ]),
          const SizedBox(height: 12),
          if (!paid)
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: Colors.orange.withValues(alpha: .1), borderRadius: BorderRadius.circular(10)),
              child: const Text('⚠ No verified payment yet — verify the fee before granting.', style: TextStyle(fontSize: 13)),
            ),
          if (openOpp)
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: Brand.danger.withValues(alpha: .08), borderRadius: BorderRadius.circular(10)),
              child: const Text('⚖ A pending opposition must be decided before registration can be granted.', style: TextStyle(fontSize: 13)),
            ),
          TextField(controller: note, maxLines: 3, decoration: const InputDecoration(hintText: 'Remark / reason (sent to applicant)…')),
          const SizedBox(height: 12),
          if (busy) const LinearProgressIndicator(),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (s == 'submitted')
              FilledButton.icon(onPressed: busy ? null : () => act('under_examination'), icon: const Icon(Icons.play_arrow_rounded), label: const Text('Start examination')),
            if (s == 'under_examination' || s == 'submitted')
              OutlinedButton.icon(onPressed: busy ? null : () => act('info_requested', requireNote: true), icon: const Icon(Icons.help_rounded), label: const Text('Request info')),
            if (s == 'under_examination')
              FilledButton.tonalIcon(onPressed: busy ? null : () => act('published'), icon: const Icon(Icons.campaign_rounded), label: const Text('Publish')),
            if (s == 'under_examination' || s == 'published')
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Brand.green),
                onPressed: busy || !paid || openOpp ? null : () => act('registered'),
                icon: const Icon(Icons.verified_rounded), label: const Text('Grant registration')),
            if (!['registered', 'rejected', 'draft'].contains(s))
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Brand.danger),
                onPressed: busy ? null : () => act('rejected', requireNote: true), icon: const Icon(Icons.block_rounded), label: const Text('Reject')),
            TextButton.icon(onPressed: busy ? null : () async {
              if (note.text.trim().isEmpty) return;
              await sb.from('examiner_notes').insert({'application_id': widget.a['id'], 'author_id': sb.auth.currentUser!.id, 'note': note.text.trim(), 'is_internal': true});
              note.clear();
              widget.onChanged();
            }, icon: const Icon(Icons.lock_rounded, size: 18), label: const Text('Internal note')),
          ]),
        ]),
      ),
    );
  }
}


class _RenewalCard extends StatelessWidget {
  final Map<String, dynamic> a;
  final VoidCallback onChanged;
  const _RenewalCard(this.a, {required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final exp = a['expires_at'] == null ? null : DateTime.parse(a['expires_at']);
    final days = exp?.difference(DateTime.now()).inDays ?? 0;
    final urgent = days < 180;
    return Card(
      color: urgent ? Colors.orange.withValues(alpha: .08) : null,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.autorenew_rounded, color: urgent ? Colors.orange : Brand.green),
            const SizedBox(width: 8),
            const Text('Renewal', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ]),
          const SizedBox(height: 8),
          Text(days < 0 ? 'Protection expired ${-days} days ago — renew now to restore it.'
              : 'Protection expires on ${fmtDate(a['expires_at'])} ($days days left).'),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () async {
              final fee = await Repo.feeFor(a['ip_type'], renewal: true);
              if (!context.mounted) return;
              await showPaymentSheet(context, appId: a['id'], amount: fee, title: a['title'], purpose: 'renewal');
              onChanged();
            },
            icon: const Icon(Icons.payments_rounded), label: const Text('Renew with Monime')),
        ]),
      ),
    );
  }
}

class _OppositionsCard extends StatelessWidget {
  final Map<String, dynamic> a;
  final bool staff;
  final VoidCallback onChanged;
  const _OppositionsCard(this.a, {required this.staff, required this.onChanged});

  Future<void> _decide(BuildContext context, Map o, String status) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: Text(status == 'upheld' ? 'Uphold opposition' : 'Dismiss opposition'),
      content: TextField(controller: note, maxLines: 4, decoration: const InputDecoration(hintText: 'Reasons for decision (sent to both parties)')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
      ],
    ));
    if (ok != true) return;
    try {
      await sb.from('oppositions').update({'status': status, 'decision_note': note.text.trim(), 'decided_by': sb.auth.currentUser!.id,
        'decided_at': DateTime.now().toUtc().toIso8601String()}).eq('id', o['id']);
      if (status == 'upheld') await Repo.setStatus(a['id'], 'rejected', note: 'Refused following successful opposition. ${note.text.trim()}');
      onChanged();
    } catch (e) {
      if (context.mounted) toast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ops = List<Map<String, dynamic>>.from(a['oppositions']);
    const colors = {'pending': Colors.orange, 'upheld': Brand.danger, 'dismissed': Brand.green, 'withdrawn': Colors.grey};
    return SectionCard(
      title: 'Oppositions (${ops.length})',
      child: Column(children: [
        for (final o in ops)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: (colors[o['status']] ?? Colors.grey).withValues(alpha: .4))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${o['grounds']}', style: const TextStyle(fontWeight: FontWeight.w800))),
                Text('${o['status']}'.toUpperCase(), style: TextStyle(color: colors[o['status']], fontWeight: FontWeight.w900, fontSize: 11)),
              ]),
              const SizedBox(height: 4),
              Text('By ${o['opponent']?['full_name'] ?? 'Opponent'} • ${fmtDate(o['created_at'])}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 6),
              Text(o['statement'] ?? ''),
              if ((o['earlier_right'] ?? '').toString().isNotEmpty) Text('Earlier right: ${o['earlier_right']}', style: const TextStyle(fontStyle: FontStyle.italic)),
              if ((o['decision_note'] ?? '').toString().isNotEmpty) ...[const SizedBox(height: 6), Text('Decision: ${o['decision_note']}')],
              if (staff && o['status'] == 'pending') ...[
                const SizedBox(height: 10),
                Wrap(spacing: 8, children: [
                  OutlinedButton(onPressed: () => _decide(context, o, 'dismissed'), child: const Text('Dismiss')),
                  FilledButton(style: FilledButton.styleFrom(backgroundColor: Brand.danger), onPressed: () => _decide(context, o, 'upheld'), child: const Text('Uphold & refuse')),
                ]),
              ],
            ]),
          ),
      ]),
    );
  }
}
