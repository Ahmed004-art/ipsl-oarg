import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/config.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Public certificate verification (target of the QR code on certificates).
class VerifyPage extends StatelessWidget {
  final String id;
  const VerifyPage({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final valid = RegExp(r'^[0-9a-f-]{36}$').hasMatch(id);
    return Scaffold(
      appBar: AppBar(title: GestureDetector(onTap: () => context.go('/'), child: const BrandLogo(size: 32))),
      body: FutureBuilder(
        future: valid ? sb.from('public_register').select().eq('id', id).maybeSingle() : Future.value(null),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          final r = snap.data as Map<String, dynamic>?;
          if (r == null) {
            return const EmptyState(icon: Icons.gpp_bad_rounded, title: 'Record not found',
                message: 'This certificate could not be verified. It may be invalid, revoked, or not yet published.');
          }
          final registered = r['status'] == 'registered';
          final ip = ipInfo(r['ip_type']);
          final t = Theme.of(context).textTheme;
          return ListView(padding: const EdgeInsets.all(20), children: [
            Constrained(
              maxWidth: 640,
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(gradient: registered ? Brand.heroGradient : const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFF4F46E5)])),
                    child: Column(children: [
                      Icon(registered ? Icons.verified_rounded : Icons.campaign_rounded, size: 72, color: Colors.white)
                          .animate().scale(curve: Curves.elasticOut, duration: 900.ms),
                      const SizedBox(height: 10),
                      Text(registered ? 'Authentic & Registered' : 'Published — pending registration',
                          style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      const Text('Verified against the official OARG register', style: TextStyle(color: Colors.white70)),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        IpBadge(r['ip_type'], size: 48),
                        const SizedBox(width: 14),
                        Expanded(child: Text(r['title'], style: t.titleLarge)),
                      ]),
                      const Divider(height: 30),
                      InfoRow('Type', ip.label),
                      InfoRow('Registration No.', r['registration_no']),
                      InfoRow('Reference No.', r['reference_no']),
                      InfoRow('Owner', r['owner_name']),
                      if ((r['organization'] ?? '').toString().isNotEmpty) InfoRow('Organisation', r['organization']),
                      InfoRow('Filed', fmtDate(r['submitted_at'])),
                      InfoRow('Registered', fmtDate(r['decided_at'])),
                      InfoRow('Valid until', fmtDate(r['expires_at'])),
                      const SizedBox(height: 16),
                      Center(child: QrImageView(data: AppConfig.verifyUrl(id), size: 120,
                          eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.circle, color: Brand.navy),
                          dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.circle, color: Brand.navy))),
                      const SizedBox(height: 8),
                      Text('Checked ${fmtDateTime(DateTime.now().toIso8601String())}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ]),
                  ),
                ]),
              ),
            ).animate().fadeIn().slideY(begin: .05),
          ]);
        },
      ),
    );
  }
}
