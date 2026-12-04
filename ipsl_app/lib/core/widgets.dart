import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'domain.dart';
import 'logo.dart';
import 'theme.dart';

bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width >= 1000;

class StatusChip extends StatelessWidget {
  final String status;
  final bool large;
  const StatusChip(this.status, {super.key, this.large = false});
  @override
  Widget build(BuildContext context) {
    final s = statusInfo(status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 14 : 10, vertical: large ? 8 : 5),
      decoration: BoxDecoration(color: s.color.withValues(alpha: .12), borderRadius: BorderRadius.circular(30)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(s.icon, size: large ? 18 : 14, color: s.color),
        const SizedBox(width: 6),
        Text(s.label, style: TextStyle(color: s.color, fontWeight: FontWeight.w700, fontSize: large ? 14 : 12)),
      ]),
    );
  }
}

class IpBadge extends StatelessWidget {
  final String type;
  final double size;
  const IpBadge(this.type, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final i = ipInfo(type);
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [i.color, i.color.withValues(alpha: .7)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(size * .3),
        boxShadow: [BoxShadow(color: i.color.withValues(alpha: .35), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Icon(i.icon, color: Colors.white, size: size * .5),
    );
  }
}

class StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  final String? caption;
  const StatCard({super.key, required this.label, required this.value, required this.icon, required this.color, this.caption});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: t.bodySmall?.copyWith(color: t.bodySmall?.color?.withValues(alpha: .7))),
              const SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                  child: Text(value, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
              if (caption != null) Text(caption!, style: t.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: .15, curve: Curves.easeOutCubic);
  }
}

class SectionCard extends StatelessWidget {
  final String? title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsets padding;
  const SectionCard({super.key, this.title, required this.child, this.trailing, this.padding = const EdgeInsets.all(22)});
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: padding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null) ...[
            Row(children: [
              Expanded(child: Text(title!, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              if (trailing != null) trailing!,
            ]),
            const SizedBox(height: 16),
          ],
          child,
        ]),
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  const PageHeader(this.title, {super.key, this.subtitle, this.actions = const []});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final head = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: t.headlineMedium),
      if (subtitle != null) ...[
        const SizedBox(height: 4),
        Text(subtitle!, style: t.bodyMedium?.copyWith(color: t.bodyMedium?.color?.withValues(alpha: .65))),
      ],
    ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: isWide(context)
          ? Row(children: [Expanded(child: head), ...actions.map((a) => Padding(padding: const EdgeInsets.only(left: 10), child: a))])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [head, if (actions.isNotEmpty) ...[const SizedBox(height: 12), Wrap(spacing: 10, runSpacing: 10, children: actions)]]),
    ).animate().fadeIn(duration: 350.ms);
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, message;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.action});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: Brand.green.withValues(alpha: .1), shape: BoxShape.circle),
            child: Icon(icon, size: 40, color: Brand.green),
          ),
          const SizedBox(height: 18),
          Text(title, style: t.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: t.bodyMedium?.color?.withValues(alpha: .6))),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ]),
      ),
    ).animate().fadeIn().scale(begin: const Offset(.95, .95));
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
}

class ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;
  const ErrorView(this.error, {super.key, this.onRetry});
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Something went wrong',
        message: error.toString(),
        action: onRetry == null ? null : OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Retry')),
      );
}

/// Key/value row used on detail pages.
class InfoRow extends StatelessWidget {
  final String label;
  final String? value;
  const InfoRow(this.label, this.value, {super.key});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 170, child: Text(label, style: t.bodyMedium?.copyWith(color: t.bodyMedium?.color?.withValues(alpha: .6)))),
        Expanded(child: SelectableText((value == null || value!.isEmpty) ? '—' : value!, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

class BrandLogo extends StatelessWidget {
  final bool light;
  final double size;
  const BrandLogo({super.key, this.light = false, this.size = 38});
  @override
  Widget build(BuildContext context) => LogoLockup(size: size, light: light);
}

/// Max-width centered content area.
class Constrained extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const Constrained({super.key, required this.child, this.maxWidth = 1240});
  @override
  Widget build(BuildContext context) =>
      Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child));
}
