import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

// ======================================================= HELP DESK (tickets)
class SupportPage extends ConsumerStatefulWidget {
  const SupportPage({super.key});
  @override
  ConsumerState<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends ConsumerState<SupportPage> {
  late Future<List<Map<String, dynamic>>> future = _load();
  Map<String, dynamic>? open;
  String filter = 'all';

  Future<List<Map<String, dynamic>>> _load() async {
    var q = sb.from('support_tickets').select('*, user:profiles!support_tickets_user_id_fkey(full_name, email)');
    if (filter != 'all') q = q.eq('status', filter);
    return List<Map<String, dynamic>>.from(await q.order('updated_at', ascending: false));
  }

  void reload() => setState(() => future = _load());

  Future<void> _newTicket() async {
    final subject = TextEditingController(), body = TextEditingController();
    var category = 'application';
    String? appId;
    final apps = List<Map<String, dynamic>>.from(await sb.from('applications').select('id, title, reference_no').eq('applicant_id', sb.auth.currentUser!.id));
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
        title: const Text('New support request'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField(initialValue: category, decoration: const InputDecoration(labelText: 'Category'),
                  items: const {'application': 'Application question', 'payment': 'Payment issue', 'legal': 'Legal guidance', 'technical': 'Technical problem', 'other': 'Other'}
                      .entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                  onChanged: (v) => set(() => category = v!)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(initialValue: appId, isExpanded: true, decoration: const InputDecoration(labelText: 'Related application (optional)'),
                  items: [const DropdownMenuItem(value: null, child: Text('None')),
                    ...apps.map((a) => DropdownMenuItem(value: a['id'] as String, child: Text('${a['title']} ${a['reference_no'] ?? ''}', overflow: TextOverflow.ellipsis)))],
                  onChanged: (v) => appId = v),
              const SizedBox(height: 12),
              TextField(controller: subject, decoration: const InputDecoration(labelText: 'Subject')),
              const SizedBox(height: 12),
              TextField(controller: body, maxLines: 5, decoration: const InputDecoration(labelText: 'Describe your issue')),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, subject.text.trim().isNotEmpty && body.text.trim().isNotEmpty), child: const Text('Submit')),
        ],
      )),
    );
    if (ok != true) return;
    try {
      final t = await sb.from('support_tickets').insert({
        'user_id': sb.auth.currentUser!.id, 'subject': subject.text.trim(), 'category': category, 'application_id': appId,
      }).select().single();
      await sb.from('ticket_messages').insert({'ticket_id': t['id'], 'author_id': sb.auth.currentUser!.id, 'body': body.text.trim()});
      if (mounted) toast(context, 'Ticket ${t['ticket_no']} created. We will reply here.');
      setState(() { open = t; future = _load(); });
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final role = ref.watch(profileProvider).value?['role'] ?? 'applicant';
    final staff = role != 'applicant';
    final list = FutureBuilder(
      future: future,
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(snap.error!);
        if (!snap.hasData) return const LoadingView();
        if (snap.data!.isEmpty) {
          return EmptyState(icon: Icons.support_agent_outlined, title: 'No tickets', message: staff ? 'No support requests yet.' : 'Need help? Open a ticket and an OARG officer will reply.');
        }
        const colors = {'open': Colors.orange, 'answered': Brand.green, 'closed': Colors.grey};
        return ListView(shrinkWrap: !wide, physics: wide ? null : const NeverScrollableScrollPhysics(), children: [
          for (final t in snap.data!)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: open?['id'] == t['id'] ? Brand.green.withValues(alpha: .06) : null,
              child: ListTile(
                onTap: () => setState(() => open = t),
                title: Text(t['subject'], style: const TextStyle(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('${t['ticket_no']} • ${t['category']}${staff ? ' • ${t['user']?['full_name']}' : ''}\n${fmtDateTime(t['updated_at'])}'),
                isThreeLine: true,
                trailing: Text('${t['status']}'.toUpperCase(), style: TextStyle(color: colors[t['status']], fontWeight: FontWeight.w900, fontSize: 11)),
              ),
            ),
        ]);
      },
    );
    final thread = open == null
        ? const Card(child: EmptyState(icon: Icons.forum_outlined, title: 'Select a ticket', message: 'Conversation appears here.'))
        : _Thread(key: ValueKey(open!['id']), ticket: open!, staff: staff, onChanged: reload);
    return Padding(
      padding: EdgeInsets.all(wide ? 32 : 16),
      child: Constrained(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageHeader('Help Desk', subtitle: staff ? 'Respond to applicant enquiries.' : 'Ask OARG officers about your applications, payments or the law.', actions: [
            if (!staff) FilledButton.icon(onPressed: _newTicket, icon: const Icon(Icons.add_comment_outlined), label: const Text('New ticket')),
            OutlinedButton.icon(onPressed: () => context.go('/help'), icon: const Icon(Icons.help_center_outlined), label: const Text('FAQs')),
          ]),
          Wrap(spacing: 8, children: [
            for (final f in ['all', 'open', 'answered', 'closed'])
              ChoiceChip(label: Text(f[0].toUpperCase() + f.substring(1)), selected: filter == f, onSelected: (_) { filter = f; reload(); }),
          ]),
          const SizedBox(height: 14),
          Expanded(
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 380, child: list),
                    const SizedBox(width: 20),
                    Expanded(child: thread),
                  ])
                : ListView(children: [if (open != null) SizedBox(height: 520, child: thread) else list]),
          ),
          if (!wide && open != null) TextButton(onPressed: () => setState(() => open = null), child: const Text('Back to tickets')),
        ]),
      ),
    );
  }
}

class _Thread extends StatefulWidget {
  final Map<String, dynamic> ticket;
  final bool staff;
  final VoidCallback onChanged;
  const _Thread({super.key, required this.ticket, required this.staff, required this.onChanged});
  @override
  State<_Thread> createState() => _ThreadState();
}

class _ThreadState extends State<_Thread> {
  final msg = TextEditingController();
  late final Stream<List<Map<String, dynamic>>> stream =
      sb.from('ticket_messages').stream(primaryKey: ['id']).eq('ticket_id', widget.ticket['id']).order('created_at');
  final names = <String, String>{};

  Future<void> send() async {
    if (msg.text.trim().isEmpty) return;
    final text = msg.text.trim();
    msg.clear();
    try {
      await sb.from('ticket_messages').insert({'ticket_id': widget.ticket['id'], 'author_id': sb.auth.currentUser!.id, 'body': text});
      widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = sb.auth.currentUser!.id;
    final t = widget.ticket;
    return Card(
      child: Column(children: [
        ListTile(
          title: Text(t['subject'], style: const TextStyle(fontWeight: FontWeight.w900)),
          subtitle: Text('${t['ticket_no']} • ${t['category']}'),
          trailing: t['status'] == 'closed'
              ? null
              : TextButton(onPressed: () async {
                  await sb.from('support_tickets').update({'status': 'closed'}).eq('id', t['id']);
                  widget.onChanged();
                }, child: const Text('Close ticket')),
        ),
        const Divider(height: 1),
        Expanded(
          child: StreamBuilder(
            stream: stream,
            builder: (context, snap) {
              if (!snap.hasData) return const LoadingView();
              return ListView(padding: const EdgeInsets.all(16), children: [
                for (final m in snap.data!)
                  Align(
                    alignment: m['author_id'] == me ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 480),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: m['author_id'] == me ? Brand.heroGradient : null,
                        color: m['author_id'] == me ? null : Theme.of(context).dividerTheme.color,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(m['author_id'] == me ? 'You' : (m['author_id'] == t['user_id'] ? 'Applicant' : 'OARG Officer'),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: m['author_id'] == me ? Colors.white70 : Brand.green)),
                        const SizedBox(height: 4),
                        Text(m['body'], style: TextStyle(color: m['author_id'] == me ? Colors.white : null)),
                        const SizedBox(height: 4),
                        Text(fmtDateTime(m['created_at']), style: TextStyle(fontSize: 10, color: m['author_id'] == me ? Colors.white60 : Colors.grey)),
                      ]),
                    ).animate().fadeIn().slideY(begin: .1),
                  ),
              ]);
            },
          ),
        ),
        if (t['status'] != 'closed')
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(child: TextField(controller: msg, onSubmitted: (_) => send(), decoration: const InputDecoration(hintText: 'Write a reply…', isDense: true))),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: send, icon: const Icon(Icons.send_outlined)),
            ]),
          ),
      ]),
    );
  }
}

// ======================================================= HELP CENTRE (FAQ)
const faqs = <(String, String, String)>[
  ('Getting started', 'Who can apply?', 'Any individual, company, NGO, researcher or government body. Foreign applicants may apply directly or through a Sierra Leone agent.'),
  ('Getting started', 'Do I need to register copyright?', 'No — copyright exists automatically once a work is created. Registration gives you official, dated proof of ownership, which is very valuable in disputes.'),
  ('Getting started', 'What documents do I need?', 'A valid national ID or passport, plus type-specific items: a specimen of the work, a logo for trademarks, drawings and claims for patents, photographs for designs, or a source-code extract for software.'),
  ('Payments', 'How do I pay?', 'All fees are paid online through Monime using Orange Money, Afrimoney, bank or card. Fees are calculated by the system from the official fee schedule.'),
  ('Payments', 'My money was deducted but the status is still pending', 'Open the application and press "I already paid — check payment status". The system confirms directly with Monime. If it is still pending after 30 minutes, open a help-desk ticket with your transaction reference.'),
  ('Payments', 'Can I get a receipt?', 'Yes. Every confirmed payment has an official PDF receipt — open the application and use the receipt icon next to the payment.'),
  ('Process', 'How long does registration take?', 'Typical targets: business names 1–3 days, copyright 1–2 weeks, trademarks 3–6 months (including the 60-day opposition period), patents 12+ months.'),
  ('Process', 'What is the opposition period?', 'After examination, applications are published in the IP Gazette for 60 days. Anyone who believes the application conflicts with their earlier rights can file an opposition.'),
  ('Process', 'The examiner requested more information. What do I do?', 'Read the remarks on your application page, edit the application or upload the requested documents, then press "Resubmit".'),
  ('After registration', 'How do I prove my registration?', 'Download your certificate. Its QR code links to the public register page that confirms authenticity in real time.'),
  ('After registration', 'When must I renew?', 'Trademarks every 10 years, industrial designs every 5 years, business names yearly and patents need annual maintenance. You will be able to renew online from the application page.'),
  ('Digital Public Goods', 'What is a Digital Public Good?', 'Open-source software, open data, open AI models, open standards or open content that adhere to privacy and other laws, do no harm, and help attain the SDGs — as defined by the DPG Standard.'),
  ('Digital Public Goods', 'Can proprietary software be a DPG?', 'No. A DPG must use an approved open licence. Use the Licence Advisor in the Compliance Hub to choose one.'),
  ('Privacy', 'How is my data protected?', 'Data is encrypted in transit and at rest, documents are stored privately with time-limited links, every change is written to an audit log, and access is enforced by role-based rules in the database.'),
];

class HelpCentrePage extends StatefulWidget {
  final bool publicMode;
  const HelpCentrePage({super.key, this.publicMode = false});
  @override
  State<HelpCentrePage> createState() => _HelpCentrePageState();
}

class _HelpCentrePageState extends State<HelpCentrePage> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final rows = faqs.where((f) => q.isEmpty || '${f.$2} ${f.$3}'.toLowerCase().contains(q)).toList();
    final groups = <String, List<(String, String, String)>>{};
    for (final f in rows) {
      groups.putIfAbsent(f.$1, () => []).add(f);
    }
    final body = ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
      Constrained(
        maxWidth: 860,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.circular(6)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('How can we help?', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              TextField(
                onChanged: (v) => setState(() => q = v.toLowerCase()),
                decoration: const InputDecoration(hintText: 'Search questions…', prefixIcon: Icon(Icons.search_outlined), fillColor: Colors.white),
              ),
            ]),
          ),
          const SizedBox(height: 24),
          for (final g in groups.entries) ...[
            Text(g.key.toUpperCase(), style: const TextStyle(color: Brand.green, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 12)),
            const SizedBox(height: 8),
            for (final f in g.value)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text(f.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedAlignment: Alignment.centerLeft,
                  children: [Text(f.$3, style: const TextStyle(height: 1.5))],
                ),
              ),
            const SizedBox(height: 16),
          ],
          SectionCard(
            child: Row(children: [
              const Icon(Icons.support_agent_outlined, color: Brand.green, size: 36),
              const SizedBox(width: 14),
              const Expanded(child: Text('Still need help? Our officers answer help-desk tickets on working days.')),
              FilledButton(onPressed: () => context.go('/support'), child: const Text('Contact us')),
            ]),
          ),
        ]),
      ),
    ]);
    if (!widget.publicMode) return body;
    return Scaffold(
      appBar: AppBar(title: GestureDetector(onTap: () => context.go('/'), child: const BrandLogo(size: 32))),
      body: body,
    );
  }
}
