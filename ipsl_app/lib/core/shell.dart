import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'avatar.dart';
import 'providers.dart';
import 'theme.dart';
import 'widgets.dart';

class NavItem {
  final String label, path;
  final IconData icon;
  const NavItem(this.label, this.path, this.icon);
}

List<NavItem> navFor(String role) => switch (role) {
      // Registrar / Administrator: oversight & administration only
      'admin' => const [
          NavItem('Overview', '/dashboard', Icons.space_dashboard_outlined),
          NavItem('Users & Fees', '/admin', Icons.admin_panel_settings_outlined),
          NavItem('Payments', '/payments', Icons.receipt_long_outlined),
          NavItem('Reports', '/reports', Icons.insights_outlined),
          NavItem('Audit Logs', '/audit', Icons.history_edu_outlined),
          NavItem('Help Desk', '/support', Icons.support_agent_outlined),
          NavItem('IP Gazette', '/gazette', Icons.newspaper_outlined),
          NavItem('IP Register', '/search', Icons.travel_explore_outlined),
        ],
      // Examiner: examination workflow
      'examiner' => const [
          NavItem('Overview', '/dashboard', Icons.space_dashboard_outlined),
          NavItem('Examination', '/review', Icons.fact_check_outlined),
          NavItem('Payments', '/payments', Icons.receipt_long_outlined),
          NavItem('IP Gazette', '/gazette', Icons.newspaper_outlined),
          NavItem('Help Desk', '/support', Icons.support_agent_outlined),
          NavItem('IP Register', '/search', Icons.travel_explore_outlined),
          NavItem('Compliance Hub', '/compliance', Icons.gavel_outlined),
        ],
      // Applicant (public user)
      _ => const [
          NavItem('Dashboard', '/dashboard', Icons.space_dashboard_outlined),
          NavItem('My Applications', '/applications', Icons.folder_copy_outlined),
          NavItem('New Application', '/apply', Icons.add_circle_outlined),
          NavItem('Compliance Hub', '/compliance', Icons.gavel_outlined),
          NavItem('IP Register', '/search', Icons.travel_explore_outlined),
          NavItem('IP Gazette', '/gazette', Icons.newspaper_outlined),
          NavItem('Help Desk', '/support', Icons.support_agent_outlined),
        ],
    };

/// Server-side RLS is the real guard; this keeps each role inside its own workspace.
bool canAccess(String role, String path) {
  const common = ['/dashboard', '/notifications', '/profile', '/support', '/search', '/gazette', '/compliance'];
  if (common.contains(path)) return true;
  if (path.startsWith('/applications/')) return true; // RLS limits rows to owner/staff
  return navFor(role).any((n) => n.path == path);
}

class AppShell extends ConsumerWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    final role = profile?['role'] ?? 'applicant';
    final items = navFor(role);
    final loc = GoRouterState.of(context).uri.path;
    final unread = (ref.watch(notificationsProvider).value ?? []).where((n) => n['is_read'] == false).length;
    final wide = isWide(context);

    final topBar = _TopBar(profile: profile, unread: unread, showMenu: !wide);
    if (profile != null && profile['is_active'] == false) {
      return Scaffold(body: EmptyState(icon: Icons.block_outlined, title: 'Account suspended',
          message: 'Your account has been suspended by the Registrar General. Contact OARG for assistance.',
          action: FilledButton(onPressed: () async { await sb.auth.signOut(); if (context.mounted) context.go('/'); }, child: const Text('Sign out'))));
    }
    final guarded = profile == null || canAccess(role, loc)
        ? child
        : EmptyState(icon: Icons.lock_outlined, title: 'Access restricted',
            message: 'This area is not available for your role.',
            action: FilledButton(onPressed: () => context.go('/dashboard'), child: const Text('Go to dashboard')));

    if (wide) {
      return Scaffold(
        body: Column(children: [
          const FlagBand(),
          Expanded(child: Row(children: [
            _Sidebar(items: items, loc: loc, role: role),
            Expanded(child: Column(children: [topBar, Expanded(child: guarded)])),
          ])),
        ]),
      );
    }
    // Mobile: bottom bar shows the first 4 + "More" drawer.
    final primary = items.take(4).toList();
    var idx = primary.indexWhere((i) => loc.startsWith(i.path));
    return Scaffold(
      drawer: Drawer(child: SafeArea(child: _NavList(items: items, loc: loc, role: role, closeOnTap: true))),
      body: SafeArea(child: Column(children: [const FlagBand(), topBar, Expanded(child: guarded)])),
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx < 0 ? 0 : idx,
        onDestinationSelected: (i) => context.go(primary[i].path),
        destinations: primary.map((i) => NavigationDestination(icon: Icon(i.icon), label: i.label.split(' ').last)).toList(),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final List<NavItem> items;
  final String loc, role;
  const _Sidebar({required this.items, required this.loc, required this.role});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      width: 264,
      decoration: BoxDecoration(color: t.colorScheme.surface, border: Border(right: BorderSide(color: t.dividerTheme.color!))),
      child: SafeArea(child: _NavList(items: items, loc: loc, role: role)),
    );
  }
}

class _NavList extends StatelessWidget {
  final List<NavItem> items;
  final String loc, role;
  final bool closeOnTap;
  const _NavList({required this.items, required this.loc, required this.role, this.closeOnTap = false});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    const roleNames = {'admin': 'Registrar · Administration', 'examiner': 'Examination Division', 'applicant': 'Applicant account'};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(20, 22, 20, 18), child: GestureDetector(onTap: () => context.go('/'), child: const BrandLogo(size: 34))),
      const Divider(),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
        child: Eyebrow(roleNames[role] ?? 'Account', color: t.textTheme.bodySmall?.color),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(10, 4, 10, 8), children: [
          for (final i in items)
            _NavTile(item: i, selected: loc == i.path || (i.path != '/dashboard' && loc.startsWith(i.path)), onTap: () {
              if (closeOnTap) Navigator.of(context).pop();
              context.go(i.path);
            }),
        ]),
      ),
      const Divider(),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        child: Text('Office of the Administrator and Registrar General · Freetown', style: t.textTheme.bodySmall?.copyWith(fontSize: 11.5)),
      ),
    ]);
  }
}

class _NavTile extends StatefulWidget {
  final NavItem item;
  final bool selected;
  final VoidCallback onTap;
  const _NavTile({required this.item, required this.selected, required this.onTap});
  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final sel = widget.selected;
    final primary = t.colorScheme.primary;
    final fg = sel ? primary : t.colorScheme.onSurface.withValues(alpha: .82);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: sel ? t.chipTheme.selectedColor : hover ? t.colorScheme.onSurface.withValues(alpha: .04) : null,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(children: [
            Icon(widget.item.icon, size: 19, color: fg),
            const SizedBox(width: 12),
            Expanded(child: Text(widget.item.label, style: TextStyle(fontFamily: kSans, fontSize: 14.5, color: fg, fontWeight: sel ? FontWeight.w600 : FontWeight.w500))),
          ]),
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  final Map<String, dynamic>? profile;
  final int unread;
  final bool showMenu;
  const _TopBar({required this.profile, required this.unread, required this.showMenu});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = (profile?['full_name'] ?? 'User') as String;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerTheme.color!)),
      ),
      child: Row(children: [
        if (showMenu) Builder(builder: (c) => IconButton(icon: const Icon(Icons.menu), onPressed: () => Scaffold.of(c).openDrawer())),
        if (showMenu) const BrandLogo(size: 28),
        const Spacer(),
        IconButton(
          tooltip: 'Toggle theme',
          icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
          onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
        ),
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => context.go('/notifications'),
          icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_none_outlined)),
        ),
        const SizedBox(width: 6),
        PopupMenuButton<String>(
          offset: const Offset(0, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          onSelected: (v) async {
            if (v == 'profile') context.go('/profile');
            if (v == 'logout') {
              await sb.auth.signOut();
              if (context.mounted) context.go('/');
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'profile', child: ListTile(leading: Icon(Icons.person_outlined), title: Text('My profile'))),
            PopupMenuItem(value: 'logout', child: ListTile(leading: Icon(Icons.logout_outlined), title: Text('Sign out'))),
          ],
          child: Row(children: [
            UserAvatar(url: profile?['avatar_url'], name: name, radius: 18),
            if (!showMenu) ...[
              const SizedBox(width: 10),
              Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(profile?['email'] ?? '', style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
              ]),
              const Icon(Icons.expand_more_outlined),
            ],
          ]),
        ),
      ]),
    );
  }
}
