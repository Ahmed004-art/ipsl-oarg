import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class LandingPage extends StatelessWidget {
  const LandingPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _Hero()),
        SliverToBoxAdapter(child: _IpTypesSection()),
        SliverToBoxAdapter(child: _HowItWorks()),
        SliverToBoxAdapter(child: _ComplianceBand()),
        SliverToBoxAdapter(child: _VerifyBand()),
        SliverToBoxAdapter(child: _Footer()),
      ]),
    );
  }
}

class _Hero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final loggedIn = sb.auth.currentSession != null;
    final t = Theme.of(context).textTheme;
    return Container(
      decoration: const BoxDecoration(gradient: Brand.heroGradient),
      child: Stack(children: [
        // decorative blobs
        Positioned(right: -120, top: -80, child: _blob(360, Colors.white.withValues(alpha: .07))),
        Positioned(left: -60, bottom: -140, child: _blob(300, Brand.gold.withValues(alpha: .10))),
        Constrained(
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, 18, 24, wide ? 110 : 64),
            child: Column(children: [
              Row(children: [
                const BrandLogo(light: true),
                const Spacer(),
                if (wide) ...[
                  _navLink(context, 'Search Register', '/explore'),
                  _navLink(context, 'IP Gazette', '/gazette'),
                  _navLink(context, 'Help', '/help'),
                  const SizedBox(width: 12),
                ],
                if (loggedIn)
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Brand.greenDeep),
                    onPressed: () => context.go('/dashboard'), child: const Text('Open dashboard'))
                else ...[
                  TextButton(onPressed: () => context.go('/login'),
                      child: const Text('Sign in', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Brand.greenDeep),
                    onPressed: () => context.go('/register'), child: const Text('Get started')),
                ],
              ]),
              SizedBox(height: wide ? 90 : 48),
              Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    flex: wide ? 6 : 0,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: Colors.white24)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.bolt_rounded, color: Brand.gold, size: 18),
                          SizedBox(width: 6),
                          Text('Office of the Administrator & Registrar General', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                        ]),
                      ).animate().fadeIn().slideY(begin: -.3),
                      const SizedBox(height: 24),
                      Text('Protect your ideas.\nRegister online in minutes.',
                          style: (wide ? t.displayMedium : t.displaySmall)?.copyWith(color: Colors.white, fontWeight: FontWeight.w900, height: 1.08, letterSpacing: -1.5))
                          .animate().fadeIn(delay: 100.ms, duration: 600.ms).slideY(begin: .2),
                      const SizedBox(height: 20),
                      Text('File copyrights, trademarks, patents, industrial designs, software and business names with '
                          'Sierra Leone\'s Registrar General — track every step, pay securely, and get a verifiable digital certificate. '
                          'Built as an open Digital Public Good.',
                          style: t.titleMedium?.copyWith(color: Colors.white.withValues(alpha: .85), height: 1.6, fontWeight: FontWeight.w500))
                          .animate().fadeIn(delay: 250.ms, duration: 600.ms),
                      const SizedBox(height: 32),
                      Wrap(spacing: 14, runSpacing: 12, children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: Brand.gold, foregroundColor: Brand.navy),
                          onPressed: () => context.go(loggedIn ? '/apply' : '/register'),
                          icon: const Icon(Icons.rocket_launch_rounded), label: const Text('Start an application')),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                          onPressed: () => context.go('/explore'),
                          icon: const Icon(Icons.search_rounded), label: const Text('Search the IP register')),
                      ]).animate().fadeIn(delay: 400.ms),
                      const SizedBox(height: 36),
                      Wrap(spacing: 28, runSpacing: 12, children: const [
                        _HeroStat('6', 'IP categories'),
                        _HeroStat('24/7', 'Online filing'),
                        _HeroStat('100%', 'Digital tracking'),
                      ]).animate().fadeIn(delay: 550.ms),
                    ]),
                  ),
                  if (wide) const SizedBox(width: 60) else const SizedBox(height: 48),
                  Flexible(flex: wide ? 5 : 0, child: const _HeroMockCard()),
                ],
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _blob(double s, Color c) => Container(width: s, height: s, decoration: BoxDecoration(shape: BoxShape.circle, color: c));
  Widget _navLink(BuildContext c, String l, String p) => TextButton(
      onPressed: () => c.go(p), child: Text(l, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)));
}

class _HeroStat extends StatelessWidget {
  final String v, l;
  const _HeroStat(this.v, this.l);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(v, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
        Text(l, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
      ]);
}

/// A glassy "application tracker" mock that illustrates the product.
class _HeroMockCard extends StatelessWidget {
  const _HeroMockCard();
  @override
  Widget build(BuildContext context) {
    Widget step(String label, bool done, bool active) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Container(
              width: 26, height: 26,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? Brand.gold : Colors.white.withValues(alpha: active ? .3 : .1),
                  border: active ? Border.all(color: Brand.gold, width: 2) : null),
              child: done ? const Icon(Icons.check_rounded, size: 16, color: Brand.navy) : null,
            ),
            const SizedBox(width: 12),
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: done || active ? 1 : .55), fontWeight: FontWeight.w600)),
          ]),
        );
    return Container(
      constraints: const BoxConstraints(maxWidth: 440),
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white24),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 40, offset: const Offset(0, 20))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const IpBadge('trademark', size: 46),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('SALONE CASSAVA CO.', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
              Text('OARG/TM/2026/001024', style: TextStyle(color: Colors.white60, fontSize: 12)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: Brand.gold, borderRadius: BorderRadius.circular(20)),
            child: const Text('Class 30', style: TextStyle(color: Brand.navy, fontWeight: FontWeight.w800, fontSize: 12)),
          ),
        ]),
        const SizedBox(height: 18),
        const Divider(color: Colors.white24),
        const SizedBox(height: 8),
        step('Application submitted', true, false),
        step('Fee payment verified', true, false),
        step('Under examination', false, true),
        step('Published for opposition', false, false),
        step('Certificate issued', false, false),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: const LinearProgressIndicator(value: .55, minHeight: 8, backgroundColor: Colors.white12, color: Brand.gold),
        ),
      ]),
    ).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: -6, end: 6, duration: 3.seconds, curve: Curves.easeInOut)
        .animate().fadeIn(delay: 300.ms, duration: 700.ms).scale(begin: const Offset(.92, .92));
  }
}

class _IpTypesSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final w = MediaQuery.sizeOf(context).width;
    final cols = w > 1100 ? 3 : w > 700 ? 2 : 1;
    return Constrained(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 80, 24, 40),
        child: Column(children: [
          _eyebrow('WHAT YOU CAN REGISTER'),
          const SizedBox(height: 10),
          Text('Every kind of intellectual property, one portal', style: t.headlineMedium, textAlign: TextAlign.center),
          const SizedBox(height: 40),
          GridView.count(
            crossAxisCount: cols,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 20,
            mainAxisSpacing: 20,
            childAspectRatio: cols == 1 ? 1.9 : 1.45,
            children: [
              for (final (i, ip) in ipTypes.indexed)
                _HoverCard(
                  onTap: () => context.go('/apply?type=${ip.key}'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    IpBadge(ip.key, size: 52),
                    const SizedBox(height: 18),
                    Text(ip.label, style: t.titleLarge),
                    const SizedBox(height: 8),
                    Expanded(child: Text(ip.blurb, style: t.bodyMedium?.copyWith(color: t.bodyMedium?.color?.withValues(alpha: .65), height: 1.5))),
                    Row(children: [
                      Icon(Icons.schedule_rounded, size: 16, color: ip.color),
                      const SizedBox(width: 6),
                      Text(ip.protection, style: TextStyle(color: ip.color, fontWeight: FontWeight.w700, fontSize: 13)),
                    ]),
                  ]),
                ).animate().fadeIn(delay: (80 * i).ms, duration: 500.ms).slideY(begin: .15),
            ],
          ),
        ]),
      ),
    );
  }
}

Widget _eyebrow(String s) => Text(s, style: const TextStyle(color: Brand.green, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 13));

class _HoverCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _HoverCard({required this.child, this.onTap});
  @override
  State<_HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<_HoverCard> {
  bool h = false;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => h = true),
      onExit: (_) => setState(() => h = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, h ? -6 : 0, 0),
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: h ? Brand.green.withValues(alpha: .5) : (dark ? Colors.white10 : const Color(0xFFE6EBF2))),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: h ? .10 : .03), blurRadius: h ? 30 : 10, offset: Offset(0, h ? 16 : 4))],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    const steps = [
      (Icons.person_add_alt_1_rounded, 'Create an account', 'Sign up with your email and verify your identity details.'),
      (Icons.edit_document, 'Fill the smart form', 'Guided steps with instant checks, e.g. similar trademark warnings.'),
      (Icons.payments_rounded, 'Upload & pay', 'Attach documents and pay via Orange Money, Afrimoney or bank.'),
      (Icons.workspace_premium_rounded, 'Get certified', 'Track examination live and download a QR-verifiable certificate.'),
    ];
    return Container(
      color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF0B1324) : const Color(0xFFEAF5EF),
      child: Constrained(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 80),
          child: Column(children: [
            _eyebrow('HOW IT WORKS'),
            const SizedBox(height: 10),
            Text('From idea to certificate in four steps', style: t.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 44),
            Wrap(spacing: 22, runSpacing: 22, alignment: WrapAlignment.center, children: [
              for (final (i, s) in steps.indexed)
                SizedBox(
                  width: 270,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      CircleAvatar(radius: 26, backgroundColor: Brand.green, child: Icon(s.$1, color: Colors.white)),
                      const SizedBox(width: 12),
                      Text('0${i + 1}', style: t.headlineMedium?.copyWith(color: Brand.green.withValues(alpha: .25), fontWeight: FontWeight.w900)),
                    ]),
                    const SizedBox(height: 16),
                    Text(s.$2, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(s.$3, style: t.bodyMedium?.copyWith(height: 1.5, color: t.bodyMedium?.color?.withValues(alpha: .7))),
                  ]),
                ).animate().fadeIn(delay: (120 * i).ms).slideX(begin: .1),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _ComplianceBand extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final wide = isWide(context);
    return Constrained(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 80),
        child: Container(
          padding: EdgeInsets.all(wide ? 56 : 28),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: const LinearGradient(colors: [Brand.navy, Color(0xFF13325E)]),
          ),
          child: Flex(direction: wide ? Axis.horizontal : Axis.vertical, children: [
            Flexible(
              flex: wide ? 1 : 0,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('LEGAL COMPLIANCE HUB', style: TextStyle(color: Brand.gold, fontWeight: FontWeight.w800, letterSpacing: 2)),
                const SizedBox(height: 12),
                Text('Not sure which licence or protection you need?', style: t.headlineMedium?.copyWith(color: Colors.white)),
                const SizedBox(height: 14),
                Text('Answer a few questions and get a recommended open-source licence, step-by-step guidance on copyright, '
                    'patents and trademarks under Sierra Leone law, and a Digital Public Goods Standard readiness score.',
                    style: t.bodyLarge?.copyWith(color: Colors.white70, height: 1.6)),
                const SizedBox(height: 26),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Brand.gold, foregroundColor: Brand.navy),
                  onPressed: () => context.go('/compliance'),
                  icon: const Icon(Icons.gavel_rounded), label: const Text('Open the Compliance Hub')),
              ]),
            ),
            SizedBox(width: wide ? 50 : 0, height: wide ? 0 : 30),
            Flexible(
              flex: wide ? 1 : 0,
              child: Wrap(spacing: 12, runSpacing: 12, children: const [
                _Pill(Icons.balance_rounded, 'Licence advisor'),
                _Pill(Icons.public_rounded, 'DPG Standard check'),
                _Pill(Icons.copyright_rounded, 'Copyright guide'),
                _Pill(Icons.lightbulb_outline_rounded, 'Patentability test'),
                _Pill(Icons.verified_outlined, 'Trademark clearance'),
                _Pill(Icons.privacy_tip_outlined, 'Data protection tips'),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData i;
  final String l;
  const _Pill(this.i, this.l);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, color: Brand.gold, size: 20),
          const SizedBox(width: 10),
          Text(l, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ]),
      );
}

class _VerifyBand extends StatefulWidget {
  @override
  State<_VerifyBand> createState() => _VerifyBandState();
}

class _VerifyBandState extends State<_VerifyBand> {
  final c = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    void go() {
      if (c.text.trim().isNotEmpty) context.go('/explore?q=${Uri.encodeComponent(c.text.trim())}');
    }
    return Constrained(
      maxWidth: 760,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 80),
        child: Column(children: [
          _eyebrow('PUBLIC REGISTER'),
          const SizedBox(height: 10),
          Text('Verify any registered IP or certificate', style: t.headlineMedium, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          TextField(
            controller: c,
            onSubmitted: (_) => go(),
            decoration: InputDecoration(
              hintText: 'Search by title, owner, reference or registration number…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: Padding(padding: const EdgeInsets.all(6), child: FilledButton(onPressed: go, child: const Text('Search'))),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        color: Brand.navy,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Constrained(
          child: Wrap(spacing: 40, runSpacing: 20, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const BrandLogo(light: true),
            const Text('Office of the Administrator & Registrar General  •  Freetown, Sierra Leone',
                style: TextStyle(color: Colors.white60)),
            Text('© ${DateTime.now().year} OARG Sierra Leone — Open-source Digital Public Good (MIT)',
                style: const TextStyle(color: Colors.white38)),
          ]),
        ),
      );
}
