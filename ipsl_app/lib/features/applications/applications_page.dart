import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/domain.dart';
import '../../core/widgets.dart';
import '../dashboard/dashboard_page.dart';

class ApplicationsPage extends ConsumerStatefulWidget {
  const ApplicationsPage({super.key});
  @override
  ConsumerState<ApplicationsPage> createState() => _ApplicationsPageState();
}

class _ApplicationsPageState extends ConsumerState<ApplicationsPage> {
  String filter = 'all';
  String q = '';

  @override
  Widget build(BuildContext context) {
    final apps = ref.watch(myAppsProvider);
    final wide = isWide(context);
    return ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
      Constrained(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageHeader('My Applications', subtitle: 'Track every filing from draft to certificate.', actions: [
            FilledButton.icon(onPressed: () => context.go('/apply'), icon: const Icon(Icons.add_outlined), label: const Text('New application')),
          ]),
          TextField(
            onChanged: (v) => setState(() => q = v.toLowerCase()),
            decoration: const InputDecoration(hintText: 'Search by title or reference…', prefixIcon: Icon(Icons.search_outlined)),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final f in ['all', 'draft', 'submitted', 'under_examination', 'info_requested', 'published', 'registered', 'rejected'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f == 'all' ? 'All' : statusInfo(f).label),
                    selected: filter == f,
                    onSelected: (_) => setState(() => filter = f),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 18),
          apps.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(myAppsProvider)),
            data: (list) {
              final rows = list.where((a) =>
                  (filter == 'all' || a['status'] == filter) &&
                  (q.isEmpty || '${a['title']} ${a['reference_no']}'.toLowerCase().contains(q))).toList();
              if (rows.isEmpty) {
                return const EmptyState(icon: Icons.inbox_outlined, title: 'Nothing here', message: 'No applications match this filter.');
              }
              return SectionCard(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  for (final (i, a) in rows.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    AppTile(a),
                  ],
                ]),
              );
            },
          ),
        ]),
      ),
    ]);
  }
}
