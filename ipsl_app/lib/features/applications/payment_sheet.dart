import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;
import 'package:url_launcher/url_launcher.dart';
import '../../core/config.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';

/// Live payment via Monime Checkout (Orange Money, Afrimoney, cards, banks).
/// The fee is computed and the session created server-side (Edge Function);
/// confirmation arrives by webhook or by status polling.
Future<Map<String, dynamic>?> showPaymentSheet(BuildContext context, {required String appId, required double amount, required String title, String purpose = 'filing'}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: _PaySheet(appId: appId, amount: amount, title: title, purpose: purpose)),
    ),
  );
}

class _PaySheet extends StatefulWidget {
  final String appId, title, purpose;
  final double amount;
  const _PaySheet({required this.appId, required this.amount, required this.title, this.purpose = 'filing'});
  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> with WidgetsBindingObserver {
  int stage = 0; // 0 intro, 1 creating, 2 waiting, 3 done, 4 not completed
  Map<String, dynamic>? session;
  Timer? poll, tick;
  String? error;
  Duration left = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    poll?.cancel();
    tick?.cancel();
    super.dispose();
  }

  /// On mobile the user leaves the app for the Monime page / mobile-money prompt;
  /// check the result the moment they come back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && stage == 2) check(quiet: true);
  }

  void _startCountdown() {
    final exp = DateTime.tryParse('${session?['expires_at']}');
    tick?.cancel();
    if (exp == null) return;
    void upd() {
      final d = exp.difference(DateTime.now());
      if (!mounted) return;
      setState(() => left = d.isNegative ? Duration.zero : d);
      if (d.isNegative) check(quiet: true);
    }
    upd();
    tick = Timer.periodic(const Duration(seconds: 1), (_) => upd());
  }

  Future<void> start() async {
    setState(() { stage = 1; error = null; });
    try {
      final res = await sb.functions.invoke('monime-checkout', body: {
        'application_id': widget.appId,
        'purpose': widget.purpose,
        'return_url': kIsWeb ? Uri.base.origin : AppConfig.publicWebUrl,
      });
      session = Map<String, dynamic>.from(res.data as Map);
      if (session!['checkout_url'] == null) throw Exception(session!['error'] ?? 'Could not start checkout');
      await _open();
      setState(() => stage = 2);
      _startCountdown();
      poll?.cancel();
      poll = Timer.periodic(const Duration(seconds: 5), (_) => check(quiet: true));
      if (session!['reused'] == true && mounted) toast(context, 'Your existing payment link is still valid — reopened it.');
    } catch (e) {
      final msg = e is FunctionException ? '${(e.details as Map?)?['error'] ?? e.reasonPhrase}' : friendlyError(e);
      if (e is FunctionException && (e.details as Map?)?['status'] == 'verified') {
        setState(() => stage = 3);
        return;
      }
      setState(() { stage = 4; error = msg; });
    }
  }

  Future<void> _open() => launchUrl(Uri.parse(session!['checkout_url']),
      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication, webOnlyWindowName: '_blank');

  Future<void> check({bool quiet = false}) async {
    if (session == null) return;
    try {
      final res = await sb.functions.invoke('monime-checkout', body: {'action': 'status', 'payment_id': session!['payment_id']});
      final m = Map<String, dynamic>.from(res.data as Map);
      final s = m['status'];
      if (!mounted) return;
      if (s == 'verified') {
        poll?.cancel(); tick?.cancel();
        setState(() => stage = 3);
      } else if (s == 'expired' || s == 'cancelled' || s == 'failed') {
        poll?.cancel(); tick?.cancel();
        setState(() { stage = 4; error = '${m['reason'] ?? 'The payment was not completed.'} No money was taken.'; });
      } else if (!quiet) {
        toast(context, 'Not paid yet — complete the payment on the Monime page.');
      }
    } catch (e) {
      if (!quiet && mounted) toast(context, friendlyError(e), error: true);
    }
  }

  String get _left => '${left.inMinutes.toString().padLeft(2, '0')}:${(left.inSeconds % 60).toString().padLeft(2, '0')}';

  Map<String, dynamic> get _result => {
        'id': session?['payment_id'],
        'transaction_ref': 'Monime',
        'status': stage == 3 ? 'verified' : 'pending',
      };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(26),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: switch (stage) {
          1 => Column(key: const ValueKey(1), mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 20),
              const SizedBox(width: 56, height: 56, child: CircularProgressIndicator(strokeWidth: 5)),
              const SizedBox(height: 20),
              Text('Creating secure checkout…', style: t.titleMedium),
              const SizedBox(height: 20),
            ]),
          2 => Column(key: const ValueKey(2), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Icon(Icons.phonelink_ring_rounded, size: 64, color: Brand.blue).animate(onPlay: (c) => c.repeat()).shake(hz: 2, duration: 1200.ms),
              const SizedBox(height: 14),
              Text('Complete payment on Monime', style: t.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(kIsWeb
                      ? 'A secure Monime page opened in a new tab. Pay with Orange Money, Afrimoney or card — this window updates automatically.'
                      : 'Complete the payment on the Monime page, then come back to the app — it confirms automatically.',
                  textAlign: TextAlign.center, style: t.bodyMedium),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                decoration: BoxDecoration(color: (left.inMinutes < 5 ? Colors.orange : Brand.green).withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.timer_rounded, size: 18, color: left.inMinutes < 5 ? Colors.orange : Brand.green),
                  const SizedBox(width: 8),
                  Text('Payment link expires in $_left', style: TextStyle(fontWeight: FontWeight.w800, color: left.inMinutes < 5 ? Colors.orange : Brand.green)),
                ]),
              ),
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
              const SizedBox(height: 18),
              OutlinedButton.icon(onPressed: _open,
                  icon: const Icon(Icons.open_in_new_rounded), label: const Text('Re-open payment page')),
              const SizedBox(height: 8),
              FilledButton(onPressed: () => check(), child: const Text("I've paid — check status")),
              TextButton(onPressed: () => Navigator.pop(context, _result), child: const Text('Close (keeps checking in background)')),
            ]),
          3 => Column(key: const ValueKey(3), mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.check_circle_rounded, color: Brand.green, size: 80).animate().scale(curve: Curves.elasticOut, duration: 800.ms),
              const SizedBox(height: 12),
              Text('Payment confirmed', style: t.headlineSmall),
              const SizedBox(height: 8),
              Text('${money(session?['amount'] ?? widget.amount)} received via Monime. Confirmed automatically — a receipt is now available.', textAlign: TextAlign.center),
              const SizedBox(height: 20),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context, _result), child: const Text('Continue'))),
            ]),
          4 => Column(key: const ValueKey(4), mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.error_rounded, color: Brand.danger, size: 64),
              const SizedBox(height: 12),
              Text('Payment not completed', style: t.titleLarge),
              const SizedBox(height: 4),
              const Text('You can safely start a new payment.', style: TextStyle(color: Colors.grey)),
              const SizedBox(height: 8),
              Text(error ?? '', textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Row(children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
                const Spacer(),
                FilledButton(onPressed: start, child: const Text('Start new payment')),
              ]),
            ]),
          _ => Column(key: const ValueKey(0), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(widget.purpose == 'renewal' ? 'Pay renewal fee' : 'Pay application fee', style: t.titleLarge),
              const SizedBox(height: 4),
              Text(widget.title, style: t.bodySmall),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  const Text('Official fee', style: TextStyle(color: Colors.white70)),
                  const Spacer(),
                  Text(money(widget.amount), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                ]),
              ),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: const [
                _Method('Orange Money', Color(0xFFFF7900)),
                _Method('Afrimoney', Color(0xFFE30613)),
                _Method('Visa / Mastercard', Brand.navy),
                _Method('Bank', Brand.blue),
              ]),
              const SizedBox(height: 14),
              const Row(children: [
                Icon(Icons.lock_rounded, size: 16, color: Brand.green),
                SizedBox(width: 6),
                Expanded(child: Text('Secured by Monime. Your payment details are never stored by OARG.', style: TextStyle(fontSize: 12))),
              ]),
              const SizedBox(height: 20),
              Row(children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                const Spacer(),
                FilledButton.icon(onPressed: start, icon: const Icon(Icons.payments_rounded), label: const Text('Pay with Monime')),
              ]),
            ]),
        },
      ),
    );
  }
}

class _Method extends StatelessWidget {
  final String label;
  final Color color;
  const _Method(this.label, this.color);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withValues(alpha: .3))),
        child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
      );
}
