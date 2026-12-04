import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/repo.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/avatar.dart';
import '../../core/logo.dart';
import 'staff_dashboard.dart';

final myAppsProvider = FutureProvider.autoDispose((ref) {
  ref.watch(authStateProvider);
  return Repo.myApplications();
});

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    final apps = ref.watch(myAppsProvider);
    final notes = ref.watch(notificationsProvider).value ?? [];
    final first = ((profile?['full_name'] ?? '') as String).split(' ').first;
    final role = profile?['role'] ?? 'applicant';
    final hour = DateTime.now().hour;
    final greet = hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening';
    final wide = isWide(context);
    if (profile != null && role != 'applicant') return StaffDashboard(role: role, name: first);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(myAppsProvider),
      child: ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
        Constrained(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Welcome banner
            Container(
              padding: EdgeInsets.all(wide ? 32 : 22),
              decoration: BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.circular(24)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$greet, $first 👋', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(role == 'applicant'
                        ? 'Protect your next big idea. Start a new application or track your existing ones.'
                        : 'You are signed in as ${role == 'admin' ? 'Registrar (Administrator)' : 'Examiner'}. Review the queue to process pending applications.',
                        style: const TextStyle(color: Colors.white70, height: 1.5)),
                    const SizedBox(height: 18),
                    Wrap(spacing: 10, runSpacing: 10, children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Brand.greenDeep),
                        onPressed: () => context.go(role == 'applicant' ? '/apply' : '/review'),
                        icon: Icon(role == 'applicant' ? Icons.add_rounded : Icons.fact_check_rounded),
                        label: Text(role == 'applicant' ? 'New application' : 'Open review queue')),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                        onPressed: () => context.go('/compliance'),
                        icon: const Icon(Icons.gavel_rounded), label: const Text('Compliance Hub')),
                    ]),
                  ]),
                ),
                if (wide) const Opacity(opacity: .9, child: LogoMark(size: 96)),
              ]),
            ).animate().fadeIn().slideY(begin: .08),
            if (profile != null && (profile['avatar_url'] ?? '').toString().isEmpty) ...[
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: UserAvatar(name: profile['full_name'], radius: 20),
                  title: const Text('Add a profile photo', style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('Help OARG officers recognise you. JPG or PNG, max 2 MB.'),
                  trailing: FilledButton.tonal(
                    onPressed: () async {
                      try {
                        final r = await AvatarService.pick();
                        if (r == null) return;
                        await AvatarService.upload(r.$1, r.$2);
                        ref.invalidate(profileProvider);
                      } catch (e) {
                        if (context.mounted) toast(context, friendlyError(e), error: true);
                      }
                    },
                    child: const Text('Upload')),
                ),
              ),
            ],
            const SizedBox(height: 24),
            apps.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(myAppsProvider)),
              data: (list) {
                final pending = list.where((a) => ['submitted', 'under_examination', 'info_requested', 'published'].contains(a['status'])).length;
                final reg = list.where((a) => a['status'] == 'registered').length;
                final drafts = list.where((a) => a['status'] == 'draft').length;
                final needs = list.where((a) => a['status'] == 'info_requested').toList();
                final stats = [
                  StatCard(label: 'Total applications', value: '${list.length}', icon: Icons.folder_rounded, color: Brand.blue),
                  StatCard(label: 'In progress', value: '$pending', icon: Icons.hourglass_top_rounded, color: Colors.orange),
                  StatCard(label: 'Registered', value: '$reg', icon: Icons.workspace_premium_rounded, color: Brand.green),
                  StatCard(label: 'Drafts', value: '$drafts', icon: Icons.edit_note_rounded, color: Colors.blueGrey),
                ];
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: wide ? 4 : 2,
                    mainAxisSpacing: 16, crossAxisSpacing: 16,
                    childAspectRatio: wide ? 2.3 : 1.35,
                    children: stats,
                  ),
                  if (needs.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    for (final a in needs)
                      Card(
                        color: Colors.orange.withValues(alpha: .1),
                        child: ListTile(
                          leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                          title: Text('Action required: ${a['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: const Text('The examiner requested more information.'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => context.go('/applications/${a['id']}'),
                        ),
                      ),
                  ],
                  const SizedBox(height: 24),
                  Flex(
                    direction: wide ? Axis.horizontal : Axis.vertical,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        flex: wide ? 3 : 0,
                        child: SectionCard(
                          title: 'Recent applications',
                          trailing: TextButton(onPressed: () => context.go('/applications'), child: const Text('View all')),
                          child: list.isEmpty
                              ? EmptyState(icon: Icons.folder_open_rounded, title: 'No applications yet',
                                  message: 'Your filings will appear here.',
                                  action: FilledButton(onPressed: () => context.go('/apply'), child: const Text('Start your first')))
                              : Column(children: [for (final a in list.take(5)) AppTile(a)]),
                        ),
                      ),
                      SizedBox(width: wide ? 20 : 0, height: wide ? 0 : 20),
                      Flexible(
                        flex: wide ? 2 : 0,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          SectionCard(
                            title: 'Quick start',
                            child: Wrap(spacing: 10, runSpacing: 10, children: [
                              for (final ip in ipTypes)
                                ActionChip(
                                  avatar: Icon(ip.icon, size: 18, color: ip.color),
                                  label: Text(ip.label),
                                  onPressed: () => context.go('/apply?type=${ip.key}'),
                                ),
                            ]),
                          ),
                          const SizedBox(height: 20),
                          SectionCard(
                            title: 'Latest updates',
                            trailing: TextButton(onPressed: () => context.go('/notifications'), child: const Text('All')),
                            child: notes.isEmpty
                                ? const Text('No notifications yet.')
                                : Column(children: [
                                    for (final n in notes.reversed.take(4))
                                      ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: CircleAvatar(
                                          backgroundColor: Brand.green.withValues(alpha: .12),
                                          child: Icon(n['is_read'] == true ? Icons.notifications_none_rounded : Icons.notifications_active_rounded, color: Brand.green, size: 20)),
                                        title: Text(n['title'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                        subtitle: Text(fmtDateTime(n['created_at']), style: const TextStyle(fontSize: 12)),
                                        onTap: n['link'] == null ? null : () => context.go(n['link']),
                                      ),
                                  ]),
                          ),
                        ]),
                      ),
                    ],
                  ),
                ]);
              },
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Reusable application row.
class AppTile extends StatelessWidget {
  final Map<String, dynamic> a;
  final String? basePath;
  const AppTile(this.a, {super.key, this.basePath});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ip = ipInfo(a['ip_type']);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => a['status'] == 'draft' && basePath == null
          ? context.go('/apply?type=${a['ip_type']}&draft=${a['id']}')
          : context.go('/applications/${a['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        child: Row(children: [
          IpBadge(a['ip_type'], size: 42),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a['title'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('${ip.label} • ${a['reference_no'] ?? 'Not yet submitted'}',
                  style: t.bodySmall?.copyWith(color: t.bodySmall?.color?.withValues(alpha: .6))),
            ]),
          ),
          const SizedBox(width: 8),
          StatusChip(a['status']),
        ]),
      ),
    );
  }
}
