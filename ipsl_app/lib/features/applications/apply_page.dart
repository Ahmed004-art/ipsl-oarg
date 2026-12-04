import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/repo.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../dashboard/dashboard_page.dart';
import 'payment_sheet.dart';

const spdxLicenses = {
  'MIT': 'MIT License (permissive)',
  'Apache-2.0': 'Apache 2.0 (permissive + patent grant)',
  'GPL-3.0-only': 'GNU GPL v3 (strong copyleft)',
  'AGPL-3.0-only': 'GNU AGPL v3 (network copyleft)',
  'LGPL-3.0-only': 'GNU LGPL v3 (weak copyleft)',
  'MPL-2.0': 'Mozilla Public License 2.0',
  'BSD-3-Clause': 'BSD 3-Clause',
  'Proprietary': 'Proprietary / All rights reserved',
};

class ApplyPage extends ConsumerStatefulWidget {
  final String? type, draftId;
  const ApplyPage({super.key, this.type, this.draftId});
  @override
  ConsumerState<ApplyPage> createState() => _ApplyPageState();
}

class _Party {
  final name = TextEditingController(), nationality = TextEditingController(text: 'Sierra Leonean'), address = TextEditingController();
  String role;
  _Party(this.role);
}

class _ApplyPageState extends ConsumerState<ApplyPage> {
  int step = 0;
  String? type;
  String? appId;
  bool busy = false, loading = false;
  final _detailsForm = GlobalKey<FormState>();
  final _partiesForm = GlobalKey<FormState>();

  // common
  final title = TextEditingController(), description = TextEditingController();
  // type-specific text fields
  final f = <String, TextEditingController>{};
  TextEditingController c(String k) => f.putIfAbsent(k, () => TextEditingController());
  // non-text fields
  final niceSel = <int>{};
  bool published = false, openSource = true;
  String workType = 'literary', markType = 'word', patentKind = 'invention', license = 'MIT', bizType = 'Sole proprietorship';
  DateTime? creationDate, priorityDate;
  final parties = <_Party>[];
  List<Map<String, dynamic>> docs = [];
  List<Map<String, dynamic>> payments = [];
  List<Map<String, dynamic>> conflicts = [];
  Timer? _deb;
  double fee = 0;

  @override
  void initState() {
    super.initState();
    type = widget.type;
    if (type != null) step = 1;
    if (widget.draftId != null) _loadDraft(widget.draftId!);
    if (parties.isEmpty) parties.add(_Party(_defaultRole));
  }

  String get _defaultRole => switch (type) {
        'copyright' => 'author',
        'patent' => 'inventor',
        'industrial_design' => 'designer',
        'software' => 'developer',
        'business_name' => 'proprietor',
        _ => 'owner',
      };

  Future<void> _loadDraft(String id) async {
    setState(() => loading = true);
    try {
      final a = await Repo.application(id);
      appId = id;
      type = a['ip_type'];
      title.text = a['title'] ?? '';
      description.text = a['description'] ?? '';
      final d = Repo.detailOf(a) ?? {};
      d.forEach((k, v) {
        if (v is String || v is num) c(k).text = '$v';
      });
      published = d['is_published'] ?? false;
      openSource = d['is_open_source'] ?? true;
      workType = d['work_type'] ?? workType;
      markType = d['mark_type'] ?? markType;
      patentKind = d['patent_kind'] ?? patentKind;
      license = d['license_spdx'] ?? license;
      bizType = d['business_type'] ?? bizType;
      if (d['creation_date'] != null) creationDate = DateTime.parse(d['creation_date']);
      if (d['priority_date'] != null) priorityDate = DateTime.parse(d['priority_date']);
      niceSel.addAll(((d['nice_classes'] ?? []) as List).cast<int>());
      parties.clear();
      for (final p in (a['application_parties'] as List)) {
        final x = _Party(p['role']);
        x.name.text = p['full_name'] ?? '';
        x.nationality.text = p['nationality'] ?? '';
        x.address.text = p['address'] ?? '';
        parties.add(x);
      }
      if (parties.isEmpty) parties.add(_Party(_defaultRole));
      docs = List<Map<String, dynamic>>.from(a['documents']);
      payments = List<Map<String, dynamic>>.from(a['payments']);
      step = 1;
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
    if (mounted) setState(() => loading = false);
  }

  Map<String, dynamic> _detail() {
    String? v(String k) => f[k]?.text.trim().isEmpty ?? true ? null : f[k]!.text.trim();
    String? d(DateTime? x) => x?.toIso8601String().substring(0, 10);
    return switch (type) {
      'copyright' => {'work_type': workType, 'creation_date': d(creationDate), 'is_published': published, 'language': v('language')},
      'trademark' => {'mark_text': v('mark_text') ?? title.text.trim(), 'mark_type': markType, 'nice_classes': niceSel.toList()..sort(),
          'goods_services': v('goods_services'), 'colors_claimed': v('colors_claimed')},
      'patent' => {'patent_kind': patentKind, 'technical_field': v('technical_field'), 'abstract': v('abstract'), 'claims': v('claims'),
          'priority_date': d(priorityDate), 'priority_country': v('priority_country')},
      'industrial_design' => {'product': v('product'), 'locarno_class': v('locarno_class'), 'novelty_statement': v('novelty_statement')},
      'software' => {'version': v('version'), 'languages': v('languages'), 'license_spdx': license, 'repository_url': v('repository_url'),
          'is_open_source': openSource},
      _ => {'business_type': bizType, 'nature_of_business': v('nature_of_business'), 'principal_address': v('principal_address')},
    };
  }

  Future<bool> _saveDraft({bool quiet = false}) async {
    setState(() => busy = true);
    try {
      appId = await Repo.saveApplication(
        id: appId, type: type!, title: title.text.trim(), description: description.text.trim(),
        detail: _detail(),
        parties: parties.where((p) => p.name.text.trim().isNotEmpty).map((p) => {
              'role': p.role, 'full_name': p.name.text.trim(), 'nationality': p.nationality.text.trim(), 'address': p.address.text.trim(),
            }).toList(),
        status: 'draft',
      );
      fee = await Repo.feeFor(type!, classes: niceSel.isEmpty ? 1 : niceSel.length);
      if (!quiet && mounted) toast(context, 'Draft saved');
      ref.invalidate(myAppsProvider);
      return true;
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _checkMarks(String q) {
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 450), () async {
      try {
        final r = await Repo.similarMarks(q);
        if (mounted) setState(() => conflicts = r.where((m) => m['application_id'] != appId).toList());
      } catch (_) {}
    });
  }

  Future<void> _next() async {
    if (step == 1 && !_detailsForm.currentState!.validate()) return;
    if (step == 1 && type == 'trademark' && niceSel.isEmpty) return toast(context, 'Select at least one Nice class', error: true);
    if (step == 2) {
      if (!_partiesForm.currentState!.validate()) return;
      if (!await _saveDraft(quiet: true)) return;
    }
    if (step == 3) {
      final needed = ipInfo(type!).requiredDocs.length;
      if (docs.length < needed) {
        return toast(context, 'Please upload all $needed required documents', error: true);
      }
    }
    setState(() => step++);
  }

  Future<void> _upload(String docType) async {
    final res = await FilePicker.pickFiles(type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'zip', 'txt', 'docx']);
    if (res.isEmpty) return;
    final file = res.first;
    setState(() => busy = true);
    try {
      await Repo.uploadDocument(appId: appId!, docType: docType, fileName: file.name, bytes: await file.readAsBytes());
      docs = List<Map<String, dynamic>>.from(await sb.from('documents').select().eq('application_id', appId!));
      if (mounted) toast(context, '${file.name} uploaded securely');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _pay() async {
    await showPaymentSheet(context, appId: appId!, amount: fee, title: title.text);
    await _syncPayments(quiet: true);
  }

  /// Re-checks pending Monime payments and reloads payment rows.
  Future<void> _syncPayments({bool quiet = false}) async {
    setState(() => busy = true);
    try {
      for (final p in payments.where((p) => p['status'] == 'pending')) {
        await sb.functions.invoke('monime-checkout', body: {'action': 'status', 'payment_id': p['id']});
      }
      payments = List<Map<String, dynamic>>.from(await sb.from('payments').select().eq('application_id', appId!));
      if (!quiet && mounted && !payments.any((p) => p['status'] == 'verified')) {
        toast(context, 'Payment not confirmed yet. Complete it on the Monime page.');
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _submit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Submit application?'),
        content: const Text('I declare that the information given is true and correct, and that I am the owner or authorised '
            'representative. Submitting false information is an offence under Sierra Leone law.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('I declare & submit')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => busy = true);
    try {
      await sb.from('applications').update({'status': 'submitted'}).eq('id', appId!);
      ref.invalidate(myAppsProvider);
      final a = await sb.from('applications').select('reference_no').eq('id', appId!).single();
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          icon: const Icon(Icons.celebration_rounded, size: 56, color: Brand.green),
          title: const Text('Application submitted!'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Your reference number is'),
            const SizedBox(height: 8),
            SelectableText(a['reference_no'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Brand.green)),
            const SizedBox(height: 8),
            const Text('You will be notified at every stage of examination.', textAlign: TextAlign.center),
          ]),
          actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Track application'))],
        ),
      );
      if (mounted) context.go('/applications/$appId');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  // ---------------------------------------------------------------- UI
  @override
  Widget build(BuildContext context) {
    if (loading) return const LoadingView();
    final wide = isWide(context);
    const labels = ['Type', 'Details', 'Owners', 'Documents', 'Review & Pay'];
    return ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
      Constrained(
        maxWidth: 980,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageHeader(type == null ? 'New Application' : 'New ${ipInfo(type!).label} Application',
              subtitle: appId == null ? 'Complete each step — your progress is saved as a draft.' : 'Draft saved • continue where you left off',
              actions: [if (appId != null && step > 0) OutlinedButton.icon(onPressed: busy ? null : _saveDraft, icon: const Icon(Icons.save_rounded), label: const Text('Save draft'))]),
          _Stepper(labels: labels, current: step),
          const SizedBox(height: 24),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: KeyedSubtree(key: ValueKey(step), child: switch (step) {
              0 => _typeStep(),
              1 => _detailsStep(),
              2 => _partiesStep(),
              3 => _docsStep(),
              _ => _reviewStep(),
            }),
          ),
          const SizedBox(height: 24),
          if (step > 0)
            Row(children: [
              if (step > (widget.type != null && appId == null ? 1 : 0))
                OutlinedButton.icon(onPressed: busy ? null : () => setState(() => step--), icon: const Icon(Icons.arrow_back_rounded), label: const Text('Back')),
              const Spacer(),
              if (step < 4)
                FilledButton.icon(
                  onPressed: busy ? null : _next,
                  icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Continue')),
            ]),
        ]),
      ),
    ]);
  }

  Widget _typeStep() {
    final w = MediaQuery.sizeOf(context).width;
    return GridView.count(
      crossAxisCount: w > 900 ? 3 : w > 560 ? 2 : 1,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: 1.6,
      children: [
        for (final ip in ipTypes)
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() {
                type = ip.key;
                parties..clear()..add(_Party(_defaultRole));
                step = 1;
              }),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  IpBadge(ip.key),
                  const SizedBox(height: 12),
                  Text(ip.label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Expanded(child: Text(ip.blurb, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.fade)),
                ]),
              ),
            ),
          ),
      ],
    ).animate().fadeIn();
  }

  InputDecoration _dec(String label, {String? hint, IconData? icon}) =>
      InputDecoration(labelText: label, hintText: hint, prefixIcon: icon == null ? null : Icon(icon));
  String? _req(String? v) => (v ?? '').trim().isEmpty ? 'Required' : null;
  Widget _gap() => const SizedBox(height: 16);

  Widget _dateField(String label, DateTime? value, ValueChanged<DateTime> onPick) => InkWell(
        onTap: () async {
          final d = await showDatePicker(context: context, firstDate: DateTime(1950), lastDate: DateTime.now(), initialDate: value ?? DateTime.now());
          if (d != null) setState(() => onPick(d));
        },
        child: InputDecorator(decoration: _dec(label, icon: Icons.event_rounded), child: Text(value == null ? 'Select date' : fmtDate(value.toIso8601String()))),
      );

  Widget _detailsStep() {
    final ip = ipInfo(type!);
    return SectionCard(
      title: '${ip.label} details',
      child: Form(
        key: _detailsForm,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(controller: title, validator: _req,
              decoration: _dec(switch (type) {
                'trademark' => 'Trademark name / brand',
                'business_name' => 'Proposed business name',
                'patent' => 'Title of invention',
                'software' => 'Software / project name',
                'industrial_design' => 'Title of design',
                _ => 'Title of work',
              }, icon: Icons.title_rounded),
              onChanged: type == 'trademark' ? (v) { c('mark_text').text = v; _checkMarks(v); } : null),
          if (type == 'trademark') _conflictPanel(),
          _gap(),
          TextFormField(controller: description, maxLines: 3, decoration: _dec('Short description', icon: Icons.notes_rounded)),
          _gap(),
          ...switch (type) {
            'copyright' => [
                DropdownButtonFormField(initialValue: workType, decoration: _dec('Type of work', icon: Icons.category_rounded),
                    items: const ['literary', 'musical', 'artistic', 'audiovisual', 'photographic', 'dramatic', 'architectural']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e[0].toUpperCase() + e.substring(1)))).toList(),
                    onChanged: (v) => workType = v!),
                _gap(),
                _dateField('Date of creation', creationDate, (d) => creationDate = d),
                _gap(),
                TextFormField(controller: c('language'), decoration: _dec('Language of work', icon: Icons.translate_rounded)),
                SwitchListTile(contentPadding: EdgeInsets.zero, value: published, onChanged: (v) => setState(() => published = v),
                    title: const Text('This work has been published')),
              ],
            'trademark' => [
                DropdownButtonFormField(initialValue: markType, decoration: _dec('Mark type', icon: Icons.style_rounded),
                    items: const {'word': 'Word mark', 'figurative': 'Figurative (logo)', 'combined': 'Combined (word + logo)', 'sound': 'Sound mark'}
                        .entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                    onChanged: (v) => markType = v!),
                _gap(),
                Text('Nice classes (${niceSel.length} selected) — fee is charged per class', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                SizedBox(
                  height: 190,
                  child: SingleChildScrollView(
                    child: Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final e in niceClasses.entries)
                        FilterChip(
                          label: Text('${e.key} · ${e.value}', style: const TextStyle(fontSize: 12)),
                          selected: niceSel.contains(e.key),
                          onSelected: (s) => setState(() => s ? niceSel.add(e.key) : niceSel.remove(e.key)),
                        ),
                    ]),
                  ),
                ),
                _gap(),
                TextFormField(controller: c('goods_services'), maxLines: 3, validator: _req,
                    decoration: _dec('Goods / services covered', hint: 'e.g. Rice, flour and cassava products', icon: Icons.inventory_2_rounded)),
                _gap(),
                TextFormField(controller: c('colors_claimed'), decoration: _dec('Colours claimed (optional)', icon: Icons.palette_rounded)),
              ],
            'patent' => [
                DropdownButtonFormField(initialValue: patentKind, decoration: _dec('Kind of protection', icon: Icons.category_rounded),
                    items: const [DropdownMenuItem(value: 'invention', child: Text('Patent for invention')), DropdownMenuItem(value: 'utility_model', child: Text('Utility model'))],
                    onChanged: (v) => patentKind = v!),
                _gap(),
                TextFormField(controller: c('technical_field'), validator: _req, decoration: _dec('Technical field', hint: 'e.g. Agricultural machinery', icon: Icons.science_rounded)),
                _gap(),
                TextFormField(controller: c('abstract'), validator: _req, maxLines: 4, decoration: _dec('Abstract (max 150 words)', icon: Icons.short_text_rounded)),
                _gap(),
                TextFormField(controller: c('claims'), validator: _req, maxLines: 6,
                    decoration: _dec('Claims', hint: '1. A device comprising…\n2. The device of claim 1, wherein…', icon: Icons.format_list_numbered_rounded)),
                _gap(),
                _dateField('Priority date (if claiming earlier filing)', priorityDate, (d) => priorityDate = d),
                _gap(),
                TextFormField(controller: c('priority_country'), decoration: _dec('Priority country (optional)', icon: Icons.flag_rounded)),
              ],
            'industrial_design' => [
                TextFormField(controller: c('product'), validator: _req, decoration: _dec('Product the design is applied to', icon: Icons.chair_rounded)),
                _gap(),
                TextFormField(controller: c('locarno_class'), decoration: _dec('Locarno class (e.g. 06-01)', icon: Icons.tag_rounded)),
                _gap(),
                TextFormField(controller: c('novelty_statement'), maxLines: 4, validator: _req, decoration: _dec('Statement of novelty', icon: Icons.auto_awesome_rounded)),
              ],
            'software' => [
                Row(children: [
                  Expanded(child: TextFormField(controller: c('version'), decoration: _dec('Version', hint: '1.0.0', icon: Icons.numbers_rounded))),
                  const SizedBox(width: 12),
                  Expanded(child: TextFormField(controller: c('languages'), decoration: _dec('Languages / stack', hint: 'Dart, SQL', icon: Icons.code_rounded))),
                ]),
                _gap(),
                DropdownButtonFormField(initialValue: license, decoration: _dec('Licence (SPDX)', icon: Icons.balance_rounded),
                    items: spdxLicenses.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                    onChanged: (v) => setState(() { license = v!; openSource = v != 'Proprietary'; })),
                TextButton.icon(onPressed: () => context.go('/compliance'), icon: const Icon(Icons.help_outline_rounded, size: 18),
                    label: const Text('Not sure? Use the licence advisor')),
                TextFormField(controller: c('repository_url'), decoration: _dec('Public repository URL', hint: 'https://github.com/…', icon: Icons.link_rounded),
                    validator: (v) => openSource && (v ?? '').trim().isNotEmpty && !Uri.parse(v!.trim()).isAbsolute ? 'Enter a valid URL' : null),
                SwitchListTile(contentPadding: EdgeInsets.zero, value: openSource, onChanged: (v) => setState(() => openSource = v),
                    title: const Text('Open source / candidate Digital Public Good')),
              ],
            _ => [
                DropdownButtonFormField(initialValue: bizType, decoration: _dec('Business type', icon: Icons.business_center_rounded),
                    items: const ['Sole proprietorship', 'Partnership'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                    onChanged: (v) => bizType = v!),
                _gap(),
                TextFormField(controller: c('nature_of_business'), validator: _req, decoration: _dec('Nature of business', icon: Icons.work_rounded)),
                _gap(),
                TextFormField(controller: c('principal_address'), validator: _req, decoration: _dec('Principal place of business', icon: Icons.location_on_rounded)),
              ],
          },
        ]),
      ),
    ).animate().fadeIn().slideX(begin: .03);
  }

  Widget _conflictPanel() {
    if (conflicts.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.orange.withValues(alpha: .1), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.orange.withValues(alpha: .4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.warning_amber_rounded, color: Colors.orange),
          SizedBox(width: 8),
          Text('Similar existing marks found', style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 6),
        const Text('Your mark may be refused if it is confusingly similar in the same class.', style: TextStyle(fontSize: 13)),
        const SizedBox(height: 8),
        for (final m in conflicts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(child: Text('“${m['mark_text']}”  •  classes ${(m['nice_classes'] as List).join(', ')}', style: const TextStyle(fontWeight: FontWeight.w600))),
              Text('${((m['similarity'] as num) * 100).round()}% match', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.w800)),
            ]),
          ),
      ]),
    ).animate().fadeIn().shake(hz: 2, duration: 400.ms);
  }

  Widget _partiesStep() {
    const roleLabels = {'author': 'Author', 'owner': 'Owner', 'inventor': 'Inventor', 'designer': 'Designer', 'developer': 'Developer', 'proprietor': 'Proprietor'};
    return SectionCard(
      title: 'Owners, authors & inventors',
      trailing: TextButton.icon(onPressed: () => setState(() => parties.add(_Party(_defaultRole))), icon: const Icon(Icons.person_add_rounded), label: const Text('Add person')),
      child: Form(
        key: _partiesForm,
        child: Column(children: [
          for (final (i, p) in parties.indexed)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).dividerTheme.color!)),
              child: Column(children: [
                Row(children: [
                  CircleAvatar(radius: 14, backgroundColor: Brand.green, child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 12))),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 170,
                    child: DropdownButtonFormField(initialValue: p.role, isDense: true, decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                        items: roleLabels.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                        onChanged: (v) => p.role = v!),
                  ),
                  const Spacer(),
                  if (parties.length > 1) IconButton(onPressed: () => setState(() => parties.removeAt(i)), icon: const Icon(Icons.delete_outline_rounded, color: Brand.danger)),
                ]),
                const SizedBox(height: 12),
                TextFormField(controller: p.name, validator: _req, decoration: _dec('Full name', icon: Icons.person_rounded)),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: TextFormField(controller: p.nationality, decoration: _dec('Nationality', icon: Icons.flag_rounded))),
                  const SizedBox(width: 12),
                  Expanded(child: TextFormField(controller: p.address, decoration: _dec('Address', icon: Icons.home_rounded))),
                ]),
              ]),
            ),
        ]),
      ),
    ).animate().fadeIn().slideX(begin: .03);
  }

  Widget _docsStep() {
    final ip = ipInfo(type!);
    return SectionCard(
      title: 'Supporting documents',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Accepted: PDF, PNG, JPG, ZIP, TXT, DOCX — max 10 MB each. Files are stored privately and encrypted at rest.'),
        const SizedBox(height: 16),
        for (final req in ip.requiredDocs) _docSlot(req, required: true),
        _docSlot('Other supporting document', required: false),
      ]),
    ).animate().fadeIn().slideX(begin: .03);
  }

  Widget _docSlot(String label, {required bool required}) {
    final mine = docs.where((d) => d['doc_type'] == label).toList();
    final done = mine.isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: done ? Brand.green.withValues(alpha: .06) : null,
        border: Border.all(color: done ? Brand.green.withValues(alpha: .4) : Theme.of(context).dividerTheme.color!),
      ),
      child: Row(children: [
        Icon(done ? Icons.check_circle_rounded : Icons.upload_file_rounded, color: done ? Brand.green : Colors.grey),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$label${required ? ' *' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
            if (done) ...mine.map((d) => Row(children: [
                  Flexible(child: Text('${d['file_name']} • ${((d['size_bytes'] ?? 0) / 1024).toStringAsFixed(0)} KB', style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                  IconButton(iconSize: 16, visualDensity: VisualDensity.compact, icon: const Icon(Icons.close_rounded), onPressed: () async {
                    await Repo.deleteDocument(d);
                    setState(() => docs.remove(d));
                  }),
                ])),
          ]),
        ),
        OutlinedButton(onPressed: busy ? null : () => _upload(label), child: Text(done ? 'Add more' : 'Upload')),
      ]),
    );
  }

  Widget _reviewStep() {
    final ip = ipInfo(type!);
    final paid = payments.any((p) => p['status'] == 'verified');
    final pendingPay = payments.where((p) => p['status'] == 'pending').toList();
    final d = _detail();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionCard(
        title: 'Review',
        child: Column(children: [
          Row(children: [
            IpBadge(type!, size: 52),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title.text, style: Theme.of(context).textTheme.titleLarge),
              Text(ip.label),
            ])),
            TextButton(onPressed: () => setState(() => step = 1), child: const Text('Edit')),
          ]),
          const Divider(height: 28),
          for (final e in d.entries)
            if (e.value != null && '${e.value}'.isNotEmpty)
              InfoRow(e.key.replaceAll('_', ' ').replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase()),
                  e.value is List ? (e.value as List).join(', ') : e.value is bool ? (e.value ? 'Yes' : 'No') : '${e.value}'),
          InfoRow('People', parties.map((p) => '${p.name.text} (${p.role})').join(', ')),
          InfoRow('Documents', '${docs.length} file(s) uploaded'),
        ]),
      ),
      const SizedBox(height: 20),
      SectionCard(
        title: 'Fees & payment',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Text('Total payable', style: TextStyle(fontSize: 16)),
            const Spacer(),
            Text(money(fee), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Brand.green)),
          ]),
          if (type == 'trademark') Text('${niceSel.length} class(es) × filing fee + registration fee', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 16),
          if (paid)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Brand.green.withValues(alpha: .08), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Icon(Icons.receipt_long_rounded, color: Brand.green),
                const SizedBox(width: 10),
                const Expanded(child: Text('Payment confirmed by Monime. You can now submit your application.')),
              ]),
            )
          else ...[
            if (pendingPay.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OutlinedButton.icon(onPressed: busy ? null : _syncPayments, icon: const Icon(Icons.sync_rounded),
                    label: const Text('I already paid — check payment status')),
              ),
            FilledButton.tonalIcon(onPressed: _pay, icon: const Icon(Icons.account_balance_wallet_rounded), label: const Text('Pay now with Monime')),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: busy || !paid ? null : _submit,
            icon: const Icon(Icons.send_rounded),
            label: Text(paid ? 'Submit application' : 'Pay to submit'),
          ),
        ]),
      ),
    ]).animate().fadeIn();
  }
}

class _Stepper extends StatelessWidget {
  final List<String> labels;
  final int current;
  const _Stepper({required this.labels, required this.current});
  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return Row(children: [
      for (var i = 0; i < labels.length; i++) ...[
        Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 36, height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: i <= current ? Brand.heroGradient : null,
              color: i <= current ? null : Theme.of(context).dividerTheme.color,
            ),
            child: Center(child: i < current
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                : Text('${i + 1}', style: TextStyle(color: i <= current ? Colors.white : Colors.grey, fontWeight: FontWeight.w800))),
          ),
          if (wide) ...[
            const SizedBox(height: 6),
            Text(labels[i], style: TextStyle(fontSize: 12, fontWeight: i == current ? FontWeight.w800 : FontWeight.w500)),
          ],
        ]),
        if (i < labels.length - 1)
          Expanded(
            child: Container(
              height: 3,
              margin: EdgeInsets.only(bottom: wide ? 22 : 0, left: 6, right: 6),
              decoration: BoxDecoration(color: i < current ? Brand.green : Theme.of(context).dividerTheme.color, borderRadius: BorderRadius.circular(2)),
            ),
          ),
      ],
    ]);
  }
}
