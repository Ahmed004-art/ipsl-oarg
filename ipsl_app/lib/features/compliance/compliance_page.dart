import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class CompliancePage extends StatelessWidget {
  const CompliancePage({super.key});
  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return DefaultTabController(
      length: 4,
      child: Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(wide ? 32 : 16, wide ? 32 : 16, wide ? 32 : 16, 0),
          child: Constrained(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const PageHeader('Legal Compliance Hub',
                  subtitle: 'Understand your rights, pick the right licence, and check Digital Public Goods readiness.'),
              Card(
                child: TabBar(
                  isScrollable: !wide,
                  tabAlignment: wide ? TabAlignment.fill : TabAlignment.start,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.circular(14)),
                  labelColor: Colors.white,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w800),
                  padding: const EdgeInsets.all(6),
                  tabs: const [
                    Tab(icon: Icon(Icons.explore_rounded), text: 'Which IP do I need?'),
                    Tab(icon: Icon(Icons.balance_rounded), text: 'Licence Advisor'),
                    Tab(icon: Icon(Icons.public_rounded), text: 'DPG Standard Check'),
                    Tab(icon: Icon(Icons.menu_book_rounded), text: 'Legal Guides'),
                  ],
                ),
              ),
            ]),
          ),
        ),
        const Expanded(child: TabBarView(children: [_IpFinder(), _LicenceAdvisor(), _DpgCheck(), _Guides()])),
      ]),
    );
  }
}

Widget _pad(BuildContext c, Widget child) => ListView(
      padding: EdgeInsets.all(isWide(c) ? 32 : 16),
      children: [Constrained(maxWidth: 900, child: child)],
    );

// ------------------------------------------------------------------ IP finder
class _IpFinder extends StatefulWidget {
  const _IpFinder();
  @override
  State<_IpFinder> createState() => _IpFinderState();
}

class _IpFinderState extends State<_IpFinder> {
  String? pick;
  static const options = [
    ('I wrote, composed, painted, filmed or photographed something', 'copyright', Icons.brush_rounded),
    ('I have a brand name, logo or slogan for my products/services', 'trademark', Icons.verified_rounded),
    ('I invented a new machine, process or technical solution', 'patent', Icons.lightbulb_rounded),
    ('I created the unique look or shape of a product', 'industrial_design', Icons.design_services_rounded),
    ('I built software, an app or a digital platform', 'software', Icons.code_rounded),
    ('I want to trade under a name as a sole trader or partnership', 'business_name', Icons.storefront_rounded),
  ];
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ip = pick == null ? null : ipInfo(pick!);
    return _pad(context, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('What did you create?', style: t.titleLarge),
      const SizedBox(height: 14),
      for (final o in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            color: pick == o.$2 ? Brand.green.withValues(alpha: .08) : null,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              leading: Icon(o.$3, color: pick == o.$2 ? Brand.green : null),
              title: Text(o.$1, style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: Icon(pick == o.$2 ? Icons.check_circle_rounded : Icons.circle_outlined, color: pick == o.$2 ? Brand.green : Colors.grey),
              onTap: () => setState(() => pick = o.$2),
            ),
          ),
        ),
      if (ip != null) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Recommended: ${ip.label}', style: t.headlineSmall?.copyWith(color: Colors.white)),
            const SizedBox(height: 8),
            Text(_finderAdvice[ip.key]!, style: const TextStyle(color: Colors.white, height: 1.6)),
            const SizedBox(height: 8),
            Text('Protection: ${ip.protection}', style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Brand.greenDeep),
              onPressed: () => context.go('/apply?type=${ip.key}'),
              icon: const Icon(Icons.arrow_forward_rounded), label: Text('Apply for ${ip.label}')),
          ]),
        ).animate().fadeIn().slideY(begin: .1),
      ],
    ]));
  }
}

const _finderAdvice = {
  'copyright': 'Copyright protects original literary, artistic and musical works automatically on creation under the Copyright Act, 2011 — '
      'but registering with OARG gives you official evidence of ownership and the date of creation, which is decisive in disputes.',
  'trademark': 'A trademark gives you the exclusive right to use your brand for the goods/services in the classes you register (Trade Marks Act, 2014). '
      'Check the register for similar marks first — this portal does that automatically while you type.',
  'patent': 'A patent protects inventions that are new, involve an inventive step and are industrially applicable (Patents and Industrial Designs Act, 2012). '
      'Do NOT publicly disclose your invention before filing — public disclosure can destroy novelty.',
  'industrial_design': 'Industrial design registration protects the new visual appearance of a product, not how it works. '
      'If the product is also technically novel, consider a patent as well.',
  'software': 'Software is protected as a literary work under copyright. Registering it establishes ownership and records your licence. '
      'If you want it recognised as a Digital Public Good, use an approved open licence and run the DPG Standard check.',
  'business_name': 'Under the Registration of Business Act, anyone trading under a name other than their own full name must register it. '
      'Note: a business name is not a trademark — also register a trademark to protect your brand.',
};

// ------------------------------------------------------------- licence advisor
class _LicenceAdvisor extends StatefulWidget {
  const _LicenceAdvisor();
  @override
  State<_LicenceAdvisor> createState() => _LicenceAdvisorState();
}

class _LicenceAdvisorState extends State<_LicenceAdvisor> {
  bool? openSource, copyleft, patents, network, library;

  ({String id, String name, String why, List<String> obligations})? get result {
    if (openSource == null) return null;
    if (openSource == false) {
      return (id: 'Proprietary', name: 'Proprietary licence (EULA)', why: 'You want to keep the source closed and control distribution. '
          'Note: proprietary software cannot qualify as a Digital Public Good.',
          obligations: ['Draft an End-User Licence Agreement', 'Register copyright to prove ownership', 'Protect source code as a trade secret']);
    }
    if (copyleft == null) return null;
    if (copyleft == true) {
      if (network == null) return null;
      if (network == true) {
        return (id: 'AGPL-3.0-only', name: 'GNU Affero GPL v3', why: 'Strong copyleft that also covers software offered over a network (SaaS), '
            'so anyone running a modified version as a web service must share their changes.',
            obligations: ['Provide source to network users', 'Keep the licence notice', 'Derivatives must be AGPL']);
      }
      if (library == null) return null;
      return library == true
          ? (id: 'LGPL-3.0-only', name: 'GNU LGPL v3', why: 'Weak copyleft for libraries: modifications to your library stay open, but others may link to it from proprietary apps.',
              obligations: ['Share changes to the library itself', 'Allow re-linking', 'Keep notices'])
          : (id: 'GPL-3.0-only', name: 'GNU GPL v3', why: 'Strong copyleft: anyone who distributes your software or a modified version must release the source under GPL too.',
              obligations: ['Distribute source code', 'Derivatives must be GPL', 'Keep copyright & licence notices']);
    }
    if (patents == null) return null;
    return patents == true
        ? (id: 'Apache-2.0', name: 'Apache License 2.0', why: 'Permissive with an explicit patent grant and patent-retaliation clause — ideal for government and enterprise adoption.',
            obligations: ['Keep NOTICE file & licence', 'State significant changes', 'Patent grant to users'])
        : (id: 'MIT', name: 'MIT License', why: 'The simplest, most popular permissive licence: anyone may use, modify and sell your code as long as they keep the copyright notice.',
            obligations: ['Include copyright & licence notice']);
  }

  Widget q(String text, bool? value, ValueChanged<bool> on) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              emptySelectionAllowed: true,
              segments: const [ButtonSegment(value: true, label: Text('Yes'), icon: Icon(Icons.check)), ButtonSegment(value: false, label: Text('No'), icon: Icon(Icons.close))],
              selected: value == null ? {} : {value},
              onSelectionChanged: (s) => setState(() => on(s.first)),
            ),
          ]),
        ),
      ).animate().fadeIn().slideY(begin: .1);

  @override
  Widget build(BuildContext context) {
    final r = result;
    final t = Theme.of(context).textTheme;
    return _pad(context, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Answer a few questions to get a recommended software licence', style: t.titleLarge),
      const SizedBox(height: 14),
      q('Do you want others to freely use, study, modify and share your code (open source)?', openSource, (v) { openSource = v; copyleft = patents = network = library = null; }),
      if (openSource == true) ...[
        const SizedBox(height: 10),
        q('Must modified versions also remain open source (copyleft)?', copyleft, (v) { copyleft = v; patents = network = library = null; }),
      ],
      if (openSource == true && copyleft == false) ...[
        const SizedBox(height: 10),
        q('Does your code contain inventions where you want to grant explicit patent rights?', patents, (v) => patents = v),
      ],
      if (copyleft == true) ...[
        const SizedBox(height: 10),
        q('Will the software mainly run as a web/network service (SaaS)?', network, (v) { network = v; library = null; }),
      ],
      if (copyleft == true && network == false) ...[
        const SizedBox(height: 10),
        q('Is it a library meant to be linked into other programs?', library, (v) => library = v),
      ],
      if (r != null) ...[
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [Brand.navy, Color(0xFF13325E)]), borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('RECOMMENDED LICENCE', style: TextStyle(color: Brand.gold, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 12)),
            const SizedBox(height: 8),
            Text(r.name, style: t.headlineSmall?.copyWith(color: Colors.white)),
            Text('SPDX: ${r.id}', style: const TextStyle(color: Colors.white54)),
            const SizedBox(height: 12),
            Text(r.why, style: const TextStyle(color: Colors.white, height: 1.6)),
            const SizedBox(height: 14),
            for (final o in r.obligations)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [const Icon(Icons.check_rounded, color: Brand.gold, size: 18), const SizedBox(width: 8), Text(o, style: const TextStyle(color: Colors.white))]),
              ),
            const SizedBox(height: 10),
            Text(r.id == 'Proprietary' ? '✗ Not eligible as a Digital Public Good' : '✓ OSI-approved — eligible for the DPG Standard',
                style: TextStyle(color: r.id == 'Proprietary' ? Colors.redAccent : const Color(0xFF6EE7B7), fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Brand.gold, foregroundColor: Brand.navy),
              onPressed: () => context.go('/apply?type=software'),
              icon: const Icon(Icons.app_registration_rounded), label: const Text('Register my software')),
          ]),
        ).animate().fadeIn().scale(begin: const Offset(.97, .97)),
      ],
    ]));
  }
}

// -------------------------------------------------------------- DPG checklist
const dpgIndicators = [
  ('SDG relevance', 'The project clearly contributes to at least one UN Sustainable Development Goal.'),
  ('Approved open licence', 'Released under an OSI-approved (software), Creative Commons (content) or open data licence.'),
  ('Clear ownership', 'Ownership of the project and everything it produces is clearly defined and documented.'),
  ('Platform independence', 'Mandatory dependencies do not lock users into proprietary components, or open alternatives exist.'),
  ('Documentation', 'Source code, use cases and functional requirements are documented so others can deploy it.'),
  ('Data extraction', 'Non-personal data and content can be exported in non-proprietary formats.'),
  ('Privacy & applicable laws', 'Complies with privacy and other applicable laws (e.g. data protection, IP law of Sierra Leone).'),
  ('Standards & best practices', 'Follows relevant open standards, security best practices and principles for digital development.'),
  ('Do no harm by design', 'Anticipates and prevents harm: data privacy & security, inappropriate content, protection from harassment.'),
];

class _DpgCheck extends StatefulWidget {
  const _DpgCheck();
  @override
  State<_DpgCheck> createState() => _DpgCheckState();
}

class _DpgCheckState extends State<_DpgCheck> {
  final checks = List<bool>.filled(dpgIndicators.length, false);
  final name = TextEditingController();
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    final score = checks.where((c) => c).length;
    final pct = score / dpgIndicators.length;
    final color = pct == 1 ? Brand.green : pct >= .6 ? Colors.amber.shade700 : Brand.danger;
    final t = Theme.of(context).textTheme;
    return _pad(context, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(children: [
            SizedBox(
              width: 110, height: 110,
              child: Stack(alignment: Alignment.center, children: [
                TweenAnimationBuilder(
                  tween: Tween(begin: 0.0, end: pct),
                  duration: const Duration(milliseconds: 600),
                  builder: (_, v, _) => SizedBox(width: 110, height: 110,
                      child: CircularProgressIndicator(value: v, strokeWidth: 10, color: color, backgroundColor: color.withValues(alpha: .15), strokeCap: StrokeCap.round)),
                ),
                Text('$score/9', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
              ]),
            ),
            const SizedBox(width: 24),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Digital Public Goods Standard', style: t.titleLarge),
                const SizedBox(height: 6),
                Text(pct == 1
                    ? '🎉 Your project meets all 9 indicators. You can apply for recognition at digitalpublicgoods.net.'
                    : 'Meet all 9 indicators to be recognised as a Digital Public Good. ${9 - score} remaining.',
                    style: TextStyle(color: color, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Project name', prefixIcon: Icon(Icons.inventory_2_rounded))),
      const SizedBox(height: 16),
      for (var i = 0; i < dpgIndicators.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: CheckboxListTile(
              value: checks[i],
              onChanged: (v) => setState(() => checks[i] = v ?? false),
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              title: Text('${i + 1}. ${dpgIndicators[i].$1}', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(dpgIndicators[i].$2),
            ),
          ),
        ),
      const SizedBox(height: 10),
      FilledButton.icon(
        onPressed: saving ? null : () async {
          if (name.text.trim().isEmpty) return toast(context, 'Enter a project name', error: true);
          setState(() => saving = true);
          try {
            await sb.from('compliance_assessments').insert({
              'user_id': sb.auth.currentUser!.id,
              'project_name': name.text.trim(),
              'answers': {for (var i = 0; i < checks.length; i++) 'indicator_${i + 1}': checks[i]},
              'score': score,
            });
            if (context.mounted) toast(context, 'Assessment saved to your account');
          } catch (e) {
            if (context.mounted) toast(context, friendlyError(e), error: true);
          }
          if (mounted) setState(() => saving = false);
        },
        icon: const Icon(Icons.save_rounded), label: const Text('Save assessment')),
    ]));
  }
}

// ------------------------------------------------------------------ guides
class _Guides extends StatelessWidget {
  const _Guides();
  static const guides = <String, List<(String, String)>>{
    'copyright': [
      ('Law', 'Copyright Act, 2011 (Sierra Leone); Berne Convention; WIPO Copyright Treaty.'),
      ('What is protected', 'Original literary, musical, artistic, audiovisual works, and computer programs. Ideas, facts and methods are not protected.'),
      ('Requirements', 'Originality and fixation in a material form. Protection arises automatically; registration provides evidence.'),
      ('Documents', 'Valid ID, a copy/specimen of the work, details of authors, and assignment deed if the applicant is not the author.'),
      ('Duration', 'Life of the author plus 70 years (generally).'),
    ],
    'trademark': [
      ('Law', 'Trade Marks Act, 2014; Paris Convention; ARIPO Banjul Protocol.'),
      ('Registrable', 'Distinctive words, logos, slogans, shapes or sounds. Not descriptive, generic, deceptive or confusingly similar to existing marks.'),
      ('Process', 'Search → file with Nice classes → examination → publication for opposition → registration.'),
      ('Documents', 'Valid ID, clear representation of the mark, list of goods/services, power of attorney if filed by an agent.'),
      ('Duration', '10 years from filing, renewable indefinitely for 10-year periods.'),
    ],
    'patent': [
      ('Law', 'Patents and Industrial Designs Act, 2012; Paris Convention; ARIPO Harare Protocol; PCT.'),
      ('Patentability', 'Novelty (not disclosed anywhere before filing), inventive step (not obvious) and industrial applicability.'),
      ('Not patentable', 'Discoveries, scientific theories, mathematical methods, plant/animal varieties, methods of medical treatment.'),
      ('Documents', 'Description, claims, abstract, drawings, ID and, where relevant, priority documents.'),
      ('Duration', '20 years from filing date, subject to annual maintenance fees.'),
    ],
    'industrial_design': [
      ('Law', 'Patents and Industrial Designs Act, 2012; Hague Agreement principles.'),
      ('Requirements', 'The design must be new and relate to appearance (shape, pattern, ornament), not technical function.'),
      ('Documents', 'Representations/photographs from multiple views, product indication, ID.'),
      ('Duration', '5 years, renewable for further periods.'),
    ],
    'software': [
      ('Law', 'Computer programs are protected as literary works under the Copyright Act, 2011.'),
      ('Licensing', 'Choose an OSI-approved licence for open source (MIT, Apache-2.0, GPL-3.0). Put a LICENSE file in your repository.'),
      ('DPGs', 'To become a Digital Public Good, satisfy all 9 indicators of the DPG Standard and apply to the DPG Alliance registry.'),
      ('Data protection', 'Collect only necessary personal data, secure it, obtain consent and respect user rights.'),
    ],
    'business_name': [
      ('Law', 'Registration of Business Act, 2007.'),
      ('Who must register', 'Any individual or partnership carrying on business under a name other than their true full names.'),
      ('Documents', 'ID of proprietor(s), business address, nature of business.'),
      ('Renewal', 'Registration must be renewed annually.'),
    ],
  };

  @override
  Widget build(BuildContext context) {
    return _pad(context, Column(children: [
      for (final ip in ipTypes)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              shape: const Border(),
              tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              leading: IpBadge(ip.key, size: 40),
              title: Text(ip.label, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(ip.protection),
              childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [
                for (final g in guides[ip.key]!) InfoRow(g.$1, g.$2),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(onPressed: () => context.go('/apply?type=${ip.key}'), child: Text('Apply for ${ip.label}')),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
      const Text('Guidance is informational and not legal advice. Consult OARG or a qualified IP practitioner for specific cases.',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
    ]));
  }
}
