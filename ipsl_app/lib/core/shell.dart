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
          NavItem('Overview', '/dashboard', Icons.space_dashboard_rounded),
          NavItem('Users & Fees', '/admin', Icons.admin_panel_settings_rounded),
          NavItem('Payments', '/payments', Icons.receipt_long_rounded),
          NavItem('Reports', '/reports', Icons.insights_rounded),
          NavItem('Audit Logs', '/audit', Icons.history_edu_rounded),
          NavItem('Help Desk', '/support', Icons.support_agent_rounded),
          NavItem('IP Gazette', '/gazette', Icons.newspaper_rounded),
          NavItem('IP Register', '/search', Icons.travel_explore_rounded),
        ],
      // Examiner: examination workflow
      'examiner' => const [
          NavItem('Overview', '/dashboard', Icons.space_dashboard_rounded),
          NavItem('Examination', '/review', Icons.fact_check_rounded),
          NavItem('Payments', '/payments', Icons.receipt_long_rounded),
          NavItem('IP Gazette', '/gazette', Icons.newspaper_rounded),
          NavItem('Help Desk', '/support', Icons.support_agent_rounded),
          NavItem('IP Register', '/search', Icons.travel_explore_rounded),
          NavItem('Compliance Hub', '/compliance', Icons.gavel_rounded),
        ],
      // Applicant (public user)
      _ => const [
          NavItem('Dashboard', '/dashboard', Icons.space_dashboard_rounded),
          NavItem('My Applications', '/applications', Icons.folder_copy_rounded),
          NavItem('New Application', '/apply', Icons.add_circle_rounded),
          NavItem('Compliance Hub', '/compliance', Icons.gavel_rounded),
          NavItem('IP Register', '/search', Icons.travel_explore_rounded),
          NavItem('IP Gazette', '/gazette', Icons.newspaper_rounded),
          NavItem('Help Desk', '/support', Icons.support_agent_rounded),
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
      return Scaffold(body: EmptyState(icon: Icons.block_rounded, title: 'Account suspended',
          message: 'Your account has been suspended by the Registrar General. Contact OARG for assistance.',
          action: FilledButton(onPressed: () async { await sb.auth.signOut(); if (context.mounted) context.go('/'); }, child: const Text('Sign out'))));
    }
    final guarded = profile == null || canAccess(role, loc)
        ? child
        : EmptyState(icon: Icons.lock_rounded, title: 'Access restricted',
            message: 'This area is not available for your role.',
            action: FilledButton(onPressed: () => context.go('/dashboard'), child: const Text('Go to dashboard')));

    if (wide) {
      return Scaffold(
        body: Row(children: [
          _Sidebar(items: items, loc: loc, role: role),
          Expanded(child: Column(children: [topBar, Expanded(child: guarded)])),
        ]),
      );
    }
    // Mobile: bottom bar shows the first 4 + "More" drawer.
    final primary = items.take(4).toList();
    var idx = primary.indexWhere((i) => loc.startsWith(i.path));
    return Scaffold(
      drawer: Drawer(child: SafeArea(child: _NavList(items: items, loc: loc, role: role, closeOnTap: true))),
      body: SafeArea(child: Column(children: [topBar, Expanded(child: guarded)])),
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
    return Container(
      width: 268,
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF052E25), Brand.navy]),
      ),
      child: SafeArea(child: _NavList(items: items, loc: loc, role: role, dark: true)),
    );
  }
}

class _NavList extends StatelessWidget {
  final List<NavItem> items;
  final String loc, role;
  final bool dark, closeOnTap;
  const _NavList({required this.items, required this.loc, required this.role, this.dark = false, this.closeOnTap = false});
  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : Theme.of(context).colorScheme.onSurface;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(22, 26, 22, 8), child: BrandLogo(light: dark)),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: Brand.gold.withValues(alpha: .18), borderRadius: BorderRadius.circular(8)),
          child: Text('${role[0].toUpperCase()}${role.substring(1)} portal',
              style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w800, fontSize: 12)),
        ),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), children: [
          for (final i in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: _NavTile(item: i, selected: loc == i.path || (i.path != '/dashboard' && loc.startsWith(i.path)), fg: fg, dark: dark, onTap: () {
                if (closeOnTap) Navigator.of(context).pop();
                context.go(i.path);
              }),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.all(18),
        child: Text('© ${DateTime.now().year} OARG Sierra Leone\nDigital Public Good • Open Source',
            style: TextStyle(color: fg.withValues(alpha: .45), fontSize: 11)),
      ),
    ]);
  }
}

class _NavTile extends StatefulWidget {
  final NavItem item;
  final bool selected, dark;
  final Color fg;
  final VoidCallback onTap;
  const _NavTile({required this.item, required this.selected, required this.fg, required this.dark, required this.onTap});
  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    final accent = widget.dark ? Colors.white : Brand.green;
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: sel ? accent.withValues(alpha: widget.dark ? .14 : .1) : hover ? accent.withValues(alpha: .06) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: sel && widget.dark ? Border.all(color: Colors.white12) : null,
          ),
          child: Row(children: [
            Icon(widget.item.icon, size: 20, color: sel ? (widget.dark ? Brand.gold : Brand.green) : widget.fg.withValues(alpha: .7)),
            const SizedBox(width: 14),
            Text(widget.item.label,
                style: TextStyle(color: sel ? (widget.dark ? Colors.white : Brand.green) : widget.fg.withValues(alpha: .8),
                    fontWeight: sel ? FontWeight.w800 : FontWeight.w600)),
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
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerTheme.color!)),
      ),
      child: Row(children: [
        if (showMenu) Builder(builder: (c) => IconButton(icon: const Icon(Icons.menu_rounded), onPressed: () => Scaffold.of(c).openDrawer())),
        if (showMenu) const BrandLogo(size: 30),
        const Spacer(),
        IconButton(
          tooltip: 'Toggle theme',
          icon: Icon(dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
          onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
        ),
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => context.go('/notifications'),
          icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_rounded)),
        ),
        const SizedBox(width: 6),
        PopupMenuButton<String>(
          offset: const Offset(0, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          onSelected: (v) async {
            if (v == 'profile') context.go('/profile');
            if (v == 'logout') {
              await sb.auth.signOut();
              if (context.mounted) context.go('/');
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'profile', child: ListTile(leading: Icon(Icons.person_rounded), title: Text('My profile'))),
            PopupMenuItem(value: 'logout', child: ListTile(leading: Icon(Icons.logout_rounded), title: Text('Sign out'))),
          ],
          child: Row(children: [
            UserAvatar(url: profile?['avatar_url'], name: name, radius: 18),
            if (!showMenu) ...[
              const SizedBox(width: 10),
              Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(profile?['email'] ?? '', style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
              ]),
              const Icon(Icons.expand_more_rounded),
            ],
          ]),
        ),
      ]),
    );
  }
}
