import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show UserAttributes;
import '../../core/avatar.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(notificationsProvider);
    final wide = isWide(context);
    return ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
      Constrained(
        maxWidth: 820,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageHeader('Notifications', subtitle: 'Live updates on your applications.', actions: [
            OutlinedButton.icon(
              onPressed: () => sb.from('notifications').update({'is_read': true}).eq('user_id', sb.auth.currentUser!.id).eq('is_read', false),
              icon: const Icon(Icons.done_all_outlined), label: const Text('Mark all read')),
          ]),
          notes.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(e),
            data: (list) {
              if (list.isEmpty) return const EmptyState(icon: Icons.notifications_off_outlined, title: 'All caught up', message: 'You have no notifications.');
              final rows = list.reversed.toList();
              return Column(children: [
                for (final (i, n) in rows.indexed)
                  Dismissible(
                    key: ValueKey(n['id']),
                    direction: DismissDirection.endToStart,
                    background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete_outlined, color: Brand.danger)),
                    onDismissed: (_) => sb.from('notifications').delete().eq('id', n['id']),
                    child: Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      color: n['is_read'] == true ? null : Brand.green.withValues(alpha: .06),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor: Brand.green.withValues(alpha: .12),
                          child: Icon(n['is_read'] == true ? Icons.notifications_none_outlined : Icons.notifications_active_outlined, color: Brand.green)),
                        title: Text(n['title'], style: TextStyle(fontWeight: n['is_read'] == true ? FontWeight.w600 : FontWeight.w900)),
                        subtitle: Text('${n['body'] ?? ''}\n${fmtDateTime(n['created_at'])}'),
                        isThreeLine: true,
                        onTap: () async {
                          await sb.from('notifications').update({'is_read': true}).eq('id', n['id']);
                          if (n['link'] != null && context.mounted) context.go(n['link']);
                        },
                      ),
                    ),
                  ).animate().fadeIn(delay: (30 * i).ms),
              ]);
            },
          ),
        ]),
      ),
    ]);
  }
}

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});
  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _form = GlobalKey<FormState>();
  final f = {for (final k in ['full_name', 'phone', 'national_id', 'organization', 'address']) k: TextEditingController()};
  String? district;
  bool loaded = false, busy = false;
  final newPass = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(profileProvider).value;
    if (p == null) return const LoadingView();
    if (!loaded) {
      f.forEach((k, c) => c.text = (p[k] ?? '').toString());
      district = p['district'];
      loaded = true;
    }
    final wide = isWide(context);
    return ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
      Constrained(
        maxWidth: 820,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const PageHeader('My Profile', subtitle: 'Your details appear on applications and certificates.'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Row(children: [
                GestureDetector(
                  onTap: () async {
                    try {
                      final r = await AvatarService.pick();
                      if (r == null) return;
                      await AvatarService.upload(r.$1, r.$2);
                      ref.invalidate(profileProvider);
                      if (context.mounted) toast(context, 'Profile photo updated');
                    } catch (e) {
                      if (context.mounted) toast(context, friendlyError(e), error: true);
                    }
                  },
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Stack(children: [
                      UserAvatar(url: p['avatar_url'], name: p['full_name'], radius: 40),
                      Positioned(right: 0, bottom: 0, child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: Brand.gold, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                        child: const Icon(Icons.photo_camera_outlined, size: 14, color: Brand.navy),
                      )),
                    ]),
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p['full_name'] ?? '', style: Theme.of(context).textTheme.titleLarge),
                  Text(p['email'] ?? ''),
                  const SizedBox(height: 6),
                  Chip(label: Text((p['role'] as String).toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)), visualDensity: VisualDensity.compact),
                ])),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          SectionCard(
            title: 'Personal information',
            child: Form(
              key: _form,
              child: Column(children: [
                TextFormField(controller: f['full_name'], decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.badge_outlined)),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null),
                const SizedBox(height: 14),
                TextFormField(controller: f['phone'], decoration: const InputDecoration(labelText: 'Phone', prefixIcon: Icon(Icons.phone_outlined))),
                const SizedBox(height: 14),
                TextFormField(controller: f['national_id'], decoration: const InputDecoration(labelText: 'National ID number (NIN)', prefixIcon: Icon(Icons.credit_card_outlined))),
                const SizedBox(height: 14),
                TextFormField(controller: f['organization'], decoration: const InputDecoration(labelText: 'Organisation', prefixIcon: Icon(Icons.business_outlined))),
                const SizedBox(height: 14),
                TextFormField(controller: f['address'], decoration: const InputDecoration(labelText: 'Address', prefixIcon: Icon(Icons.home_outlined))),
                const SizedBox(height: 14),
                DropdownButtonFormField(initialValue: district, decoration: const InputDecoration(labelText: 'District', prefixIcon: Icon(Icons.map_outlined)),
                    items: districts.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(), onChanged: (v) => district = v),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: busy ? null : () async {
                      if (!_form.currentState!.validate()) return;
                      setState(() => busy = true);
                      try {
                        await sb.from('profiles').update({...f.map((k, c) => MapEntry(k, c.text.trim())), 'district': district}).eq('id', p['id']);
                        ref.invalidate(profileProvider);
                        if (context.mounted) toast(context, 'Profile saved');
                      } catch (e) {
                        if (context.mounted) toast(context, friendlyError(e), error: true);
                      }
                      if (mounted) setState(() => busy = false);
                    },
                    icon: const Icon(Icons.save_outlined), label: const Text('Save changes')),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          SectionCard(
            title: 'Security',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(controller: newPass, obscureText: true, decoration: const InputDecoration(labelText: 'New password', prefixIcon: Icon(Icons.lock_reset_outlined))),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  onPressed: () async {
                    if (newPass.text.length < 8) return toast(context, 'Password must be at least 8 characters', error: true);
                    try {
                      await sb.auth.updateUser(UserAttributes(password: newPass.text));
                      newPass.clear();
                      if (context.mounted) toast(context, 'Password updated');
                    } catch (e) {
                      if (context.mounted) toast(context, friendlyError(e), error: true);
                    }
                  },
                  child: const Text('Update password')),
              ),
            ]),
          ),
        ]),
      ),
    ]);
  }
}
