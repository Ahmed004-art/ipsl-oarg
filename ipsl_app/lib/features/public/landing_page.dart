import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/logo.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Public home page — task-first, editorial, registry style.
class LandingPage extends StatelessWidget {
  const LandingPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(slivers: [
        const SliverToBoxAdapter(child: FlagBand()),
        const SliverToBoxAdapter(child: PublicHeader()),
        SliverToBoxAdapter(child: _Hero()),
        SliverToBoxAdapter(child: _Facts()),
        SliverToBoxAdapter(child: _Protection()),
        SliverToBoxAdapter(child: _Process()),
        SliverToBoxAdapter(child: _ComplianceBand()),
        SliverToBoxAdapter(child: _VerifyBand()),
        const SliverToBoxAdapter(child: PublicFooter()),
      ]),
    );
  }
}

EdgeInsets _gutter(BuildContext c) => EdgeInsets.symmetric(horizontal: isWide(c) ? 40 : 20);

// ===================================================================== header
class PublicHeader extends StatelessWidget {
  const PublicHeader({super.key});
  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final loggedIn = sb.auth.currentSession != null;
    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Brand.line))),
      padding: _gutter(context).copyWith(top: 14, bottom: 14),
      child: Constrained(
        child: Row(children: [
          InkWell(onTap: () => context.go('/'), child: const LogoLockup(size: 34)),
          const Spacer(),
          if (wide) ...[
            const _NavLink('Search the register', '/explore'),
            const _NavLink('IP Gazette', '/gazette'),
            const _NavLink('Help & guidance', '/help'),
            const SizedBox(width: 16),
          ],
          if (loggedIn)
            FilledButton(onPressed: () => context.go('/dashboard'), child: const Text('My account'))
          else ...[
            TextButton(onPressed: () => context.go('/login'), child: const Text('Sign in')),
            const SizedBox(width: 6),
            FilledButton(onPressed: () => context.go('/register'), child: const Text('Create account')),
          ],
        ]),
      ),
    );
  }
}

class _NavLink extends StatefulWidget {
  final String label, path;
  const _NavLink(this.label, this.path);
  @override
  State<_NavLink> createState() => _NavLinkState();
}

class _NavLinkState extends State<_NavLink> {
  bool h = false;
  @override
  Widget build(BuildContext context) {
    final active = GoRouterState.of(context).uri.path == widget.path;
    final on = h || active;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => h = true),
      onExit: (_) => setState(() => h = false),
      child: GestureDetector(
        onTap: () => context.go(widget.path),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: IntrinsicWidth(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: 10),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                style: TextStyle(fontFamily: kSans, fontSize: 15, fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                    color: on ? Brand.navyBrand : Brand.muted, letterSpacing: .1),
                child: Text(widget.label, textAlign: TextAlign.center),
              ),
              const SizedBox(height: 8),
              // Indicator grows from the centre; flag-green on hover, navy for the current page.
              TweenAnimationBuilder<double>(
                tween: Tween(end: on ? 1 : 0),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => Align(
                  child: FractionallySizedBox(
                    widthFactor: v,
                    child: Container(height: 2.5,
                        decoration: BoxDecoration(color: active ? Brand.navyBrand : Brand.flagGreen, borderRadius: BorderRadius.circular(2))),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ===================================================================== hero
class _Hero extends StatefulWidget {
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  final q = TextEditingController();
  void _search() => context.go('/explore?q=${Uri.encodeComponent(q.text.trim())}');

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final wide = isWide(context);
    final left = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Eyebrow('Office of the Administrator and Registrar General'),
      const SizedBox(height: 18),
      Text('Protect your work.\nRegister your rights in Sierra Leone.',
          style: (wide ? t.displayMedium : t.displaySmall)?.copyWith(color: Brand.navyBrand, height: 1.08)),
      const SizedBox(height: 20),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Text('File copyrights, trademarks, patents, industrial designs, software and business names online. '
            'Pay with mobile money, follow every stage of examination and receive a certificate anyone can verify.',
            style: t.bodyLarge?.copyWith(fontSize: 18, color: Brand.muted)),
      ),
      const SizedBox(height: 28),
      Wrap(spacing: 12, runSpacing: 12, children: [
        FilledButton(onPressed: () => context.go(sb.auth.currentSession != null ? '/apply' : '/register'),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [Text('Start an application'), SizedBox(width: 8), Icon(Icons.arrow_forward, size: 18)])),
        OutlinedButton(onPressed: () => context.go('/compliance'), child: const Text('Which protection do I need?')),
      ]),
      const SizedBox(height: 36),
      Text('Search the national IP register', style: t.titleSmall),
      const SizedBox(height: 8),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Row(children: [
          Expanded(child: TextField(controller: q, onSubmitted: (_) => _search(),
              decoration: const InputDecoration(hintText: 'Mark, title, owner or registration number', prefixIcon: Icon(Icons.search)))),
          const SizedBox(width: 8),
          SizedBox(height: 52, child: FilledButton(onPressed: _search, child: const Text('Search'))),
        ]),
      ),
    ]);
    return Container(
      color: Colors.white,
      padding: _gutter(context).copyWith(top: wide ? 72 : 40, bottom: wide ? 72 : 40),
      child: Constrained(
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 6, child: left),
                const SizedBox(width: 56),
                const Expanded(flex: 5, child: _ServicesPanel()),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, const SizedBox(height: 36), const _ServicesPanel()]),
      ),
    );
  }
}

class _ServicesPanel extends StatelessWidget {
  const _ServicesPanel();
  @override
  Widget build(BuildContext context) {
    final rows = <(IconData, String, String, String)>[
      (Icons.verified_outlined, 'Register a trademark', 'Brand names and logos, by Nice class', '/apply?type=trademark'),
      (Icons.menu_book_outlined, 'Record a copyright', 'Books, music, art, film and photographs', '/apply?type=copyright'),
      (Icons.lightbulb_outline, 'Apply for a patent', 'New technical inventions', '/apply?type=patent'),
      (Icons.code_outlined, 'Register software', 'Programs, apps and Digital Public Goods', '/apply?type=software'),
      (Icons.storefront_outlined, 'Register a business name', 'Sole proprietors and partnerships', '/apply?type=business_name'),
      (Icons.qr_code_2_outlined, 'Verify a certificate', 'Check a registration is genuine', '/explore'),
    ];
    return Container(
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Brand.line), borderRadius: BorderRadius.circular(6)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
          decoration: const BoxDecoration(color: Brand.paper, border: Border(bottom: BorderSide(color: Brand.line))),
          child: Text('What would you like to do?', style: Theme.of(context).textTheme.titleMedium),
        ),
        for (final (i, r) in rows.indexed) _ServiceRow(icon: r.$1, title: r.$2, sub: r.$3, path: r.$4, last: i == rows.length - 1),
      ]),
    );
  }
}

class _ServiceRow extends StatefulWidget {
  final IconData icon;
  final String title, sub, path;
  final bool last;
  const _ServiceRow({required this.icon, required this.title, required this.sub, required this.path, required this.last});
  @override
  State<_ServiceRow> createState() => _ServiceRowState();
}

class _ServiceRowState extends State<_ServiceRow> {
  bool h = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => h = true),
        onExit: (_) => setState(() => h = false),
        child: GestureDetector(
          onTap: () => context.go(widget.path),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            decoration: BoxDecoration(
              color: h ? Brand.greenTint : Colors.white,
              border: widget.last ? null : const Border(bottom: BorderSide(color: Brand.line)),
            ),
            child: Row(children: [
              Icon(widget.icon, color: Brand.navyBrand, size: 22),
              const SizedBox(width: 16),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.title, style: TextStyle(fontFamily: kSans, fontSize: 15.5, fontWeight: FontWeight.w600, color: h ? Brand.blue : Brand.navy,
                    decoration: h ? TextDecoration.underline : null, decorationColor: Brand.blue)),
                const SizedBox(height: 2),
                Text(widget.sub, style: const TextStyle(fontFamily: kSans, fontSize: 13.5, color: Brand.muted)),
              ])),
              AnimatedSlide(offset: Offset(h ? .25 : 0, 0), duration: const Duration(milliseconds: 120),
                  child: Icon(Icons.chevron_right, color: h ? Brand.blue : Brand.muted)),
            ]),
          ),
        ),
      );
}

// ===================================================================== facts
class _Facts extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const facts = [
      ('6', 'categories of protection, from copyright to business names'),
      ('60 days', 'public opposition period after publication in the IP Gazette'),
      ('24/7', 'online filing, payment by Orange Money, Afrimoney or card'),
      ('QR', 'every certificate checked live against the register'),
    ];
    final wide = isWide(context);
    return Container(
      decoration: const BoxDecoration(color: Brand.paper, border: Border(top: BorderSide(color: Brand.line), bottom: BorderSide(color: Brand.line))),
      padding: _gutter(context).copyWith(top: 28, bottom: 28),
      child: Constrained(
        child: LayoutBuilder(builder: (context, c) => Wrap(children: [
          for (final (i, f) in facts.indexed)
            SizedBox(
              width: wide ? c.maxWidth / 4 : c.maxWidth,
              child: Container(
                padding: EdgeInsets.fromLTRB(wide && i > 0 ? 24 : 0, 8, 16, 8),
                decoration: BoxDecoration(border: wide && i > 0 ? const Border(left: BorderSide(color: Brand.line)) : null),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(f.$1, style: Theme.of(context).textTheme.headlineLarge?.copyWith(color: Brand.navyBrand)),
                  const SizedBox(height: 4),
                  Text(f.$2, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 14)),
                ]),
              ),
            ),
        ])),
      ),
    );
  }
}

// ===================================================================== protection types
class _Protection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final cols = w > 1100 ? 3 : w > 700 ? 2 : 1;
    final t = Theme.of(context).textTheme;
    return Container(
      color: Colors.white,
      padding: _gutter(context).copyWith(top: 72, bottom: 72),
      child: Constrained(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Eyebrow('Types of protection'),
          const SizedBox(height: 10),
          Text('Find the right protection for your work', style: t.headlineLarge?.copyWith(color: Brand.navyBrand)),
          const SizedBox(height: 8),
          Text('Each category is governed by its own Act of Parliament and lasts for a different term.', style: t.bodyLarge?.copyWith(color: Brand.muted)),
          const SizedBox(height: 32),
          LayoutBuilder(builder: (context, c) {
            final tileW = (c.maxWidth - (cols - 1) * 16) / cols;
            return Wrap(spacing: 16, runSpacing: 16, children: [
              for (final ip in ipTypes) SizedBox(width: tileW, child: _TypeTile(ip)),
            ]);
          }),
        ]),
      ),
    );
  }
}

class _TypeTile extends StatefulWidget {
  final IpTypeInfo ip;
  const _TypeTile(this.ip);
  @override
  State<_TypeTile> createState() => _TypeTileState();
}

class _TypeTileState extends State<_TypeTile> {
  bool h = false;
  @override
  Widget build(BuildContext context) {
    final ip = widget.ip;
    final t = Theme.of(context).textTheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => h = true),
      onExit: (_) => setState(() => h = false),
      child: GestureDetector(
        onTap: () => context.go('/apply?type=${ip.key}'),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 214,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: h ? Brand.navyBrand : Brand.line, width: h ? 1.5 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IpBadge(ip.key, size: 38),
              const Spacer(),
              Flexible(child: Text(ip.protection, style: mono(size: 12, color: Brand.muted), overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 16),
            Text(ip.label, style: t.headlineSmall?.copyWith(color: Brand.navyBrand)),
            const SizedBox(height: 6),
            Expanded(child: Text(ip.blurb, style: t.bodyMedium?.copyWith(color: Brand.muted))),
            Row(children: [
              Text('Start application', style: TextStyle(fontFamily: kSans, fontWeight: FontWeight.w600, color: Brand.blue,
                  decoration: h ? TextDecoration.underline : null, decorationColor: Brand.blue)),
              const SizedBox(width: 4),
              AnimatedSlide(offset: Offset(h ? .3 : 0, 0), duration: const Duration(milliseconds: 140),
                  child: const Icon(Icons.arrow_forward, size: 16, color: Brand.blue)),
            ]),
          ]),
        ),
      ),
    );
  }
}

// ===================================================================== process
class _Process extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final wide = isWide(context);
    const steps = [
      ('Create an account', 'Confirm your email with a six-digit code.'),
      ('Complete the form', 'Guided steps; similar trademarks are flagged as you type.'),
      ('Upload documents', 'Identity and specimens, stored privately.'),
      ('Pay the fee', 'Mobile money or card through Monime, confirmed automatically.'),
      ('Examination', 'An examiner reviews it; trademarks are published for 60 days.'),
      ('Certificate', 'Download a certificate with a QR code anyone can verify.'),
    ];
    Widget step(int i) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 34, height: 34, alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: Brand.navyBrand, width: 1.5)),
              child: Text('${i + 1}', style: mono(size: 14, color: Brand.navyBrand, weight: FontWeight.w600)),
            ),
            if (wide && i < steps.length - 1) const Expanded(child: Divider(color: Brand.line, thickness: 1.5, indent: 8, endIndent: 8)),
          ]),
          const SizedBox(height: 14),
          Text(steps[i].$1, style: t.titleMedium),
          const SizedBox(height: 4),
          Text(steps[i].$2, style: t.bodySmall?.copyWith(fontSize: 14)),
        ]);
    return Container(
      color: Brand.paper,
      padding: _gutter(context).copyWith(top: 72, bottom: 72),
      child: Constrained(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Eyebrow('How registration works'),
          const SizedBox(height: 10),
          Text('From application to certificate', style: t.headlineLarge?.copyWith(color: Brand.navyBrand)),
          const SizedBox(height: 36),
          wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (var i = 0; i < steps.length; i++) Expanded(child: Padding(padding: const EdgeInsets.only(right: 12), child: step(i)))])
              : Column(children: [for (var i = 0; i < steps.length; i++) Padding(padding: const EdgeInsets.only(bottom: 24), child: step(i))]),
        ]),
      ),
    );
  }
}

// ===================================================================== compliance
class _ComplianceBand extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final wide = isWide(context);
    const tools = [
      ('Which protection do I need?', 'Answer one question and get the right category and the Act that governs it.'),
      ('Software licence advisor', 'Choose between MIT, Apache, GPL and others, with your obligations explained.'),
      ('Digital Public Goods check', 'Score your project against the nine indicators of the DPG Standard.'),
    ];
    return Container(
      color: Brand.navyBrand,
      padding: _gutter(context).copyWith(top: 64, bottom: 64),
      child: Constrained(
        child: Flex(direction: wide ? Axis.horizontal : Axis.vertical, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Flexible(
            flex: wide ? 4 : 0,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Eyebrow('Legal compliance hub', color: Color(0xFF8FD3A6)),
              const SizedBox(height: 10),
              Text('Understand the law before you file.', style: t.headlineLarge?.copyWith(color: Colors.white)),
              const SizedBox(height: 12),
              Text('Free guidance on Sierra Leone’s Copyright, Trade Marks, Patents and Industrial Designs, and Registration of Business Acts.',
                  style: t.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: .78))),
              const SizedBox(height: 22),
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white, width: 1.5)),
                onPressed: () => context.go('/compliance'), child: const Text('Open the compliance hub')),
            ]),
          ),
          SizedBox(width: wide ? 56 : 0, height: wide ? 0 : 32),
          Flexible(
            flex: wide ? 6 : 0,
            child: Column(children: [
              for (final (i, tl) in tools.indexed)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: i == 0 ? .25 : .15)))),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('0${i + 1}', style: mono(size: 14, color: const Color(0xFF8FD3A6), weight: FontWeight.w600)),
                    const SizedBox(width: 20),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tl.$1, style: t.titleMedium?.copyWith(color: Colors.white)),
                      const SizedBox(height: 4),
                      Text(tl.$2, style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: .72))),
                    ])),
                  ]),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ===================================================================== verify
class _VerifyBand extends StatefulWidget {
  @override
  State<_VerifyBand> createState() => _VerifyBandState();
}

class _VerifyBandState extends State<_VerifyBand> {
  final c = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    void go() { if (c.text.trim().isNotEmpty) context.go('/explore?q=${Uri.encodeComponent(c.text.trim())}'); }
    return Container(
      color: Colors.white,
      padding: _gutter(context).copyWith(top: 64, bottom: 64),
      child: Constrained(
        maxWidth: 760,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Eyebrow('Certificate verification'),
          const SizedBox(height: 10),
          Text('Received a certificate? Check it is genuine.', style: t.headlineMedium?.copyWith(color: Brand.navyBrand)),
          const SizedBox(height: 8),
          Text('Scan the QR code on the certificate, or enter the registration number below.', style: t.bodyLarge?.copyWith(color: Brand.muted)),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: TextField(controller: c, onSubmitted: (_) => go(), style: mono(size: 15),
                decoration: const InputDecoration(hintText: 'SL-TM-2026-7F3A21', prefixIcon: Icon(Icons.qr_code_2_outlined)))),
            const SizedBox(width: 8),
            SizedBox(height: 52, child: FilledButton(onPressed: go, child: const Text('Verify'))),
          ]),
        ]),
      ),
    );
  }
}

// ===================================================================== footer
class PublicFooter extends StatelessWidget {
  const PublicFooter({super.key});
  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    const head = TextStyle(fontFamily: kSans, color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14);
    final body = TextStyle(fontFamily: kSans, color: Colors.white.withValues(alpha: .7), fontSize: 13.5, height: 1.9);
    Widget col(String title, List<(String, String?)> links) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: head),
          const SizedBox(height: 10),
          for (final l in links)
            l.$2 == null
                ? Text(l.$1, style: body)
                : InkWell(onTap: () => context.go(l.$2!),
                    child: Text(l.$1, style: body.copyWith(decoration: TextDecoration.underline, decorationColor: Colors.white38))),
        ]);
    final cols = [
      SizedBox(width: wide ? 340 : double.infinity, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const LogoLockup(size: 34, light: true),
        const SizedBox(height: 14),
        Text('The official online service of the Office of the Administrator and Registrar General for registering and protecting intellectual property in Sierra Leone.',
            style: body.copyWith(height: 1.6)),
      ])),
      col('Services', [('Start an application', '/register'), ('Search the register', '/explore'), ('IP Gazette', '/gazette'), ('Compliance hub', '/compliance')]),
      col('Legislation', [('Copyright Act, 2011', null), ('Trade Marks Act, 2014', null), ('Patents and Industrial Designs Act, 2012', null), ('Registration of Business Act, 2007', null)]),
      col('Support', [('Help & guidance', '/help'), ('Contact the help desk', '/support'), ('Freetown, Sierra Leone', null)]),
    ];
    return Container(
      color: Brand.greenDeep,
      child: Column(children: [
        Padding(
          padding: _gutter(context).copyWith(top: 48, bottom: 36),
          child: Constrained(child: Wrap(spacing: 56, runSpacing: 32, children: cols)),
        ),
        Container(
          padding: _gutter(context).copyWith(top: 16, bottom: 16),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .12)))),
          child: Constrained(
            child: Wrap(alignment: WrapAlignment.spaceBetween, runSpacing: 8, children: [
              Text('© ${DateTime.now().year} Office of the Administrator and Registrar General, Sierra Leone', style: body.copyWith(height: 1.3, fontSize: 12.5)),
              Text('Open-source Digital Public Good · MIT licence', style: body.copyWith(height: 1.3, fontSize: 12.5)),
            ]),
          ),
        ),
        const FlagBand(height: 4),
      ]),
    );
  }
}
