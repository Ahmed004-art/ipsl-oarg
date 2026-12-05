import 'package:flutter/material.dart';
import 'domain.dart';
import 'logo.dart';
import 'theme.dart';

bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width >= 1000;

/// Registry-style status tag: small, square, upper-case.
class StatusChip extends StatelessWidget {
  final String status;
  final bool large;
  const StatusChip(this.status, {super.key, this.large = false});
  @override
  Widget build(BuildContext context) {
    final s = statusInfo(status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 10 : 7, vertical: large ? 5 : 3),
      decoration: BoxDecoration(
        color: s.color.withValues(alpha: .10),
        border: Border.all(color: s.color.withValues(alpha: .35)),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(s.label.toUpperCase(),
          style: TextStyle(fontFamily: kSans, color: s.color, fontWeight: FontWeight.w700, fontSize: large ? 12.5 : 11, letterSpacing: .6)),
    );
  }
}

/// Square icon tile for an IP type — flat, tinted, no glow.
class IpBadge extends StatelessWidget {
  final String type;
  final double size;
  const IpBadge(this.type, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final i = ipInfo(type);
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(color: i.color.withValues(alpha: .10), borderRadius: BorderRadius.circular(size * .14),
          border: Border.all(color: i.color.withValues(alpha: .25))),
      child: Icon(i.icon, color: i.color, size: size * .5),
    );
  }
}

/// Figure + label, set like a statistical table cell.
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
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Row(children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: t.bodySmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: .6, fontSize: 11.5))),
          ]),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
              child: Text(value, style: t.headlineLarge?.copyWith(fontSize: 34, height: 1.1))),
          if (caption != null) Text(caption!, style: t.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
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
              Expanded(child: Text(title!, style: Theme.of(context).textTheme.titleLarge)),
              if (trailing != null) trailing!,
            ]),
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 14),
          ],
          child,
        ]),
      ),
    );
  }
}

/// Page title in the serif, optional eyebrow and lead text.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle, eyebrow;
  final List<Widget> actions;
  const PageHeader(this.title, {super.key, this.subtitle, this.eyebrow, this.actions = const []});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final head = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (eyebrow != null) ...[Eyebrow(eyebrow!), const SizedBox(height: 8)],
      Text(title, style: t.headlineLarge),
      if (subtitle != null) ...[
        const SizedBox(height: 8),
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680),
            child: Text(subtitle!, style: t.bodyLarge?.copyWith(color: t.bodySmall?.color))),
      ],
    ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: isWide(context)
          ? Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: head), ...actions.map((a) => Padding(padding: const EdgeInsets.only(left: 10), child: a))])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [head, if (actions.isNotEmpty) ...[const SizedBox(height: 14), Wrap(spacing: 10, runSpacing: 10, children: actions)]]),
    );
  }
}

/// Small upper-case label above headings.
class Eyebrow extends StatelessWidget {
  final String text;
  final Color? color;
  const Eyebrow(this.text, {super.key, this.color});
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: TextStyle(fontFamily: kSans, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.4,
          color: color ?? Theme.of(context).colorScheme.primary));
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
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 34, color: t.bodySmall?.color),
          const SizedBox(height: 14),
          Text(title, style: t.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420),
              child: Text(message, textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: t.bodySmall?.color))),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ]),
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(40),
      child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5))));
}

class ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;
  const ErrorView(this.error, {super.key, this.onRetry});
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Something went wrong',
        message: error.toString(),
        action: onRetry == null ? null : OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
      );
}

/// Key/value row used on detail pages (ruled, like a register extract).
class InfoRow extends StatelessWidget {
  final String label;
  final String? value;
  final bool monoValue;
  const InfoRow(this.label, this.value, {super.key, this.monoValue = false});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final v = (value == null || value!.isEmpty) ? '—' : value!;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Theme.of(context).dividerTheme.color!))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 180, child: Text(label, style: t.bodyMedium?.copyWith(color: t.bodySmall?.color))),
        Expanded(child: SelectableText(v, style: monoValue || RegExp(r'^(OARG/|SL-)').hasMatch(v)
            ? mono(size: 14, color: t.bodyMedium?.color, weight: FontWeight.w600)
            : t.bodyMedium?.copyWith(fontWeight: FontWeight.w500))),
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
  const Constrained({super.key, required this.child, this.maxWidth = 1200});
  @override
  Widget build(BuildContext context) =>
      Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child));
}
