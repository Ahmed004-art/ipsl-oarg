import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, OtpType, UserAttributes;
import '../../core/avatar.dart';
import '../../core/logo.dart';
import '../../core/config.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Split-screen auth layout: brand panel left, form right.
class _AuthLayout extends StatelessWidget {
  final String title, subtitle;
  final Widget form;
  const _AuthLayout({required this.title, required this.subtitle, required this.form});
  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final t = Theme.of(context).textTheme;
    final formSide = Container(
      color: Colors.white,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!wide) ...[Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => context.go('/'), child: const BrandLogo(size: 32))), const SizedBox(height: 32)],
              Text(title, style: t.headlineLarge?.copyWith(color: Brand.navyBrand)),
              const SizedBox(height: 8),
              Text(subtitle, style: t.bodyLarge?.copyWith(color: Brand.muted)),
              const SizedBox(height: 28),
              form,
            ]),
          ),
        ),
      ),
    );
    if (!wide) return Scaffold(backgroundColor: Colors.white, body: SafeArea(child: Column(children: [const FlagBand(), Expanded(child: formSide)])));
    return Scaffold(
      body: Column(children: [
        const FlagBand(),
        Expanded(child: Row(children: [
          Expanded(
            flex: 5,
            child: Container(
              color: Brand.navyBrand,
              padding: const EdgeInsets.fromLTRB(56, 48, 56, 40),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(onTap: () => context.go('/'), child: const LogoLockup(size: 36, light: true)),
                const Spacer(),
                const Eyebrow('Republic of Sierra Leone', color: Color(0xFF8FD3A6)),
                const SizedBox(height: 14),
                Text('Your ideas deserve\nlegal protection.', style: t.displaySmall?.copyWith(color: Colors.white, height: 1.12)),
                const SizedBox(height: 18),
                Text('One account to file, pay for and track every intellectual property application with the Registrar General.',
                    style: t.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: .78))),
                const SizedBox(height: 32),
                for (final s in const [
                  ('Secure', 'Encrypted accounts, private documents, audited access'),
                  ('Transparent', 'Every stage of examination tracked and notified'),
                  ('Verifiable', 'Certificates anyone can check with a QR code'),
                ])
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .15)))),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 110, child: Text(s.$1, style: const TextStyle(fontFamily: kSans, color: Colors.white, fontWeight: FontWeight.w600))),
                      Expanded(child: Text(s.$2, style: TextStyle(fontFamily: kSans, color: Colors.white.withValues(alpha: .72)))),
                    ]),
                  ),
                const Spacer(),
                Text('Office of the Administrator and Registrar General · Freetown', style: TextStyle(fontFamily: kSans, fontSize: 12.5, color: Colors.white.withValues(alpha: .55))),
              ]),
            ),
          ),
          Expanded(flex: 6, child: formSide),
        ])),
      ]),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final email = TextEditingController(), pass = TextEditingController();
  bool busy = false, obscure = true, unconfirmed = false;

  Future<void> submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await sb.auth.signInWithPassword(email: email.text.trim(), password: pass.text);
      await AvatarService.flushPending();
      // router redirect handles navigation
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.message.toLowerCase().contains('not confirmed')) {
        setState(() => unconfirmed = true);
      } else {
        toast(context, friendlyError(e), error: true);
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (unconfirmed) {
      return _AuthLayout(
        title: 'Confirm your email',
        subtitle: 'Your account is not activated yet.',
        form: AwaitConfirmation(email: email.text.trim(), password: pass.text, onBack: () => setState(() => unconfirmed = false)),
      );
    }
    return _AuthLayout(
      title: 'Welcome back',
      subtitle: 'Sign in to manage your intellectual property.',
      form: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(
              controller: email,
              autofillHints: const [AutofillHints.email],
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.mail_outlined)),
              validator: (v) => v != null && RegExp(r'^\S+@\S+\.\S+$').hasMatch(v.trim()) ? null : 'Enter a valid email',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: pass,
              obscureText: obscure,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => submit(),
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outlined),
                suffixIcon: IconButton(icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => obscure = !obscure)),
              ),
              validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
            ),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => context.go('/forgot'), child: const Text('Forgot password?'))),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: busy ? null : submit,
              child: busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : const Text('Sign in'),
            ),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text("Don't have an account?"),
              TextButton(onPressed: () => context.go('/register'), child: const Text('Create one')),
            ]),
          ]),
        ),
      ),
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final name = TextEditingController(), email = TextEditingController(), phone = TextEditingController(),
      org = TextEditingController(), pass = TextEditingController(), pass2 = TextEditingController();
  bool busy = false, agreed = false, obscure = true;
  Uint8List? photo;
  bool awaiting = false;
  String? photoExt;

  double get strength {
    final p = pass.text;
    var s = 0.0;
    if (p.length >= 8) s += .25;
    if (RegExp(r'[A-Z]').hasMatch(p)) s += .25;
    if (RegExp(r'[0-9]').hasMatch(p)) s += .25;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) s += .25;
    return s;
  }

  Future<void> submit() async {
    if (!_form.currentState!.validate()) return;
    if (!agreed) return toast(context, 'Please accept the terms and privacy notice', error: true);
    setState(() => busy = true);
    try {
      if (photo != null) {
        PendingAvatar.bytes = photo;
        PendingAvatar.ext = photoExt;
        PendingAvatar.email = email.text.trim();
      }
      final res = await sb.auth.signUp(
        email: email.text.trim(),
        password: pass.text,
        data: {'full_name': name.text.trim(), 'phone': phone.text.trim(), 'organization': org.text.trim()},
        emailRedirectTo: '${AppConfig.publicWebUrl}/dashboard',
      );
      if (res.session != null) await AvatarService.flushPending();
      if (!mounted) return;
      if (res.session == null) setState(() => awaiting = true); // show "confirm your email" screen
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (awaiting) {
      return _AuthLayout(
        title: 'Confirm your email',
        subtitle: 'One last step to activate your account.',
        form: AwaitConfirmation(email: email.text.trim(), password: pass.text, onBack: () => setState(() => awaiting = false)),
      );
    }
    final s = strength;
    final sc = s <= .25 ? Brand.danger : s <= .5 ? Colors.orange : s <= .75 ? Colors.amber : Brand.green;
    return _AuthLayout(
      title: 'Create your account',
      subtitle: 'It takes less than a minute. Free for all Sierra Leoneans.',
      form: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Column(children: [
              GestureDetector(
                onTap: () async {
                  try {
                    final r = await AvatarService.pick();
                    if (r != null) setState(() { photo = r.$1; photoExt = r.$2; });
                  } catch (e) {
                    if (context.mounted) toast(context, friendlyError(e), error: true);
                  }
                },
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Stack(children: [
                    UserAvatar(bytes: photo, name: name.text.isEmpty ? '+' : name.text, radius: 46),
                    Positioned(right: 0, bottom: 0, child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(color: Brand.gold, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                      child: const Icon(Icons.photo_camera_outlined, size: 16, color: Brand.navy),
                    )),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
              Text(photo == null ? 'Add a profile photo (optional)' : 'Looking good! Tap to change',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
            ]),
          ),
          const SizedBox(height: 18),
          TextFormField(controller: name, textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Full legal name', prefixIcon: Icon(Icons.badge_outlined)),
              validator: (v) => (v ?? '').trim().split(' ').length < 2 ? 'Enter first and last name' : null),
          const SizedBox(height: 14),
          TextFormField(controller: email, keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.mail_outlined)),
              validator: (v) => v != null && RegExp(r'^\S+@\S+\.\S+$').hasMatch(v.trim()) ? null : 'Enter a valid email'),
          const SizedBox(height: 14),
          TextFormField(controller: phone, keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone number', hintText: '+232 76 123456', prefixIcon: Icon(Icons.phone_outlined)),
              validator: (v) => RegExp(r'^\+?[0-9 ]{8,15}$').hasMatch((v ?? '').trim()) ? null : 'Enter a valid phone number'),
          const SizedBox(height: 14),
          TextFormField(controller: org,
              decoration: const InputDecoration(labelText: 'Organisation (optional)', prefixIcon: Icon(Icons.business_outlined))),
          const SizedBox(height: 14),
          TextFormField(
            controller: pass,
            obscureText: obscure,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outlined),
              suffixIcon: IconButton(icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => obscure = !obscure)),
            ),
            validator: (v) => strength < .75 ? 'Use 8+ chars with upper-case, number & symbol' : null,
          ),
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: s, minHeight: 6, color: sc, backgroundColor: sc.withValues(alpha: .15))),
          const SizedBox(height: 14),
          TextFormField(controller: pass2, obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm password', prefixIcon: Icon(Icons.lock_outline)),
              validator: (v) => v != pass.text ? 'Passwords do not match' : null),
          const SizedBox(height: 10),
          CheckboxListTile(
            value: agreed,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (v) => setState(() => agreed = v ?? false),
            title: const Text('I agree to the Terms of Use and consent to processing of my personal data for IP registration, '
                'in line with Sierra Leone data protection principles.', style: TextStyle(fontSize: 13)),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: busy ? null : submit,
            child: busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : const Text('Create account'),
          ),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text('Already registered?'),
            TextButton(onPressed: () => context.go('/login'), child: const Text('Sign in')),
          ]),
        ]),
      ),
    );
  }
}

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});
  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final email = TextEditingController(), code = TextEditingController(), pass = TextEditingController(), pass2 = TextEditingController();
  bool busy = false, sent = false;

  Future<void> send() async {
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email.text.trim())) return toast(context, 'Enter a valid email', error: true);
    setState(() => busy = true);
    try {
      await sb.auth.resetPasswordForEmail(email.text.trim(), redirectTo: '${AppConfig.publicWebUrl}/profile');
      setState(() => sent = true);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> reset() async {
    final p = pass.text;
    if (p.length < 8 || !RegExp(r'[A-Z]').hasMatch(p) || !RegExp(r'[0-9]').hasMatch(p)) {
      return toast(context, 'Use 8+ characters with an upper-case letter and a number', error: true);
    }
    if (p != pass2.text) return toast(context, 'Passwords do not match', error: true);
    setState(() => busy = true);
    try {
      await sb.auth.verifyOTP(type: OtpType.recovery, email: email.text.trim(), token: code.text.replaceAll(RegExp(r'\D'), ''));
      await sb.auth.updateUser(UserAttributes(password: p));
      if (mounted) {
        toast(context, 'Password changed. Welcome back!');
        context.go('/dashboard');
      }
    } catch (e) {
      if (mounted) toast(context, e is AuthException ? 'Invalid or expired code. Request a new one.' : friendlyError(e), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return _AuthLayout(
      title: sent ? 'Enter your reset code' : 'Reset your password',
      subtitle: sent ? 'We emailed a 6-digit code to ${email.text.trim()}.' : "We'll email you a secure code to set a new password.",
      form: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!sent) ...[
          TextField(controller: email, keyboardType: TextInputType.emailAddress, onSubmitted: (_) => send(),
              decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.mail_outlined))),
          const SizedBox(height: 18),
          FilledButton(onPressed: busy ? null : send, child: const Text('Send reset code')),
        ] else ...[
          TextField(controller: code, textAlign: TextAlign.center, keyboardType: TextInputType.number, maxLength: 8,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 10),
              decoration: const InputDecoration(counterText: '', labelText: 'Reset code', hintText: '••••••')),
          const SizedBox(height: 12),
          TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'New password', prefixIcon: Icon(Icons.lock_outlined))),
          const SizedBox(height: 12),
          TextField(controller: pass2, obscureText: true, onSubmitted: (_) => reset(),
              decoration: const InputDecoration(labelText: 'Confirm new password', prefixIcon: Icon(Icons.lock_outline))),
          const SizedBox(height: 18),
          FilledButton(onPressed: busy ? null : reset, child: const Text('Set new password')),
          TextButton(onPressed: busy ? null : send, child: const Text('Resend code')),
        ],
        TextButton(onPressed: () => context.go('/login'), child: const Text('Back to sign in')),
      ]),
    );
  }
}

/// Waits for the user to confirm their email on ANY device (e.g. their phone).
/// Polls sign-in in the background; the moment the address is confirmed this
/// browser signs in and the router sends the user to their dashboard.
class AwaitConfirmation extends StatefulWidget {
  final String email, password;
  final VoidCallback onBack;
  const AwaitConfirmation({super.key, required this.email, required this.password, required this.onBack});
  @override
  State<AwaitConfirmation> createState() => _AwaitConfirmationState();
}

class _AwaitConfirmationState extends State<AwaitConfirmation> {
  Timer? timer;
  final code = TextEditingController();
  bool checking = false, resending = false, verifying = false;
  int cooldown = 0;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 12), (_) => check());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> check({bool manual = false}) async {
    if (checking || sb.auth.currentSession != null) return;
    setState(() => checking = true);
    try {
      await sb.auth.signInWithPassword(email: widget.email, password: widget.password);
      timer?.cancel();
      await AvatarService.flushPending();
      if (mounted) context.go('/dashboard');
    } on AuthException catch (e) {
      if (manual && mounted) {
        toast(context, e.message.toLowerCase().contains('not confirmed') ? 'Not confirmed yet — tap the link in your email.' : e.message);
      }
    } catch (_) {}
    if (mounted) setState(() => checking = false);
  }

  Future<void> verifyCode() async {
    final c = code.text.replaceAll(RegExp(r'\D'), '');
    if (c.length < 6) return toast(context, 'Enter the 6-digit code from the email', error: true);
    setState(() => verifying = true);
    try {
      await sb.auth.verifyOTP(type: OtpType.signup, email: widget.email, token: c);
      timer?.cancel();
      await AvatarService.flushPending();
      if (mounted) context.go('/dashboard');
    } catch (e) {
      if (mounted) toast(context, 'That code is invalid or expired. Check the latest email or resend.', error: true);
    }
    if (mounted) setState(() => verifying = false);
  }

  Future<void> resend() async {
    setState(() => resending = true);
    try {
      await sb.auth.resend(type: OtpType.signup, email: widget.email, emailRedirectTo: '${AppConfig.publicWebUrl}/dashboard');
      if (mounted) toast(context, 'Confirmation email sent again');
      setState(() => cooldown = 60);
      Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || cooldown <= 1) { t.cancel(); if (mounted) setState(() => cooldown = 0); return; }
        setState(() => cooldown--);
      });
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
    if (mounted) setState(() => resending = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: Container(
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(color: Brand.green.withValues(alpha: .1), shape: BoxShape.circle),
          child: const Icon(Icons.mark_email_unread_outlined, size: 56, color: Brand.green),
        ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(begin: const Offset(.94, .94), end: const Offset(1.04, 1.04), duration: 1200.ms),
      ),
      const SizedBox(height: 22),
      Text('We sent a confirmation link to', textAlign: TextAlign.center, style: t.bodyMedium),
      Text(widget.email, textAlign: TextAlign.center, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w900, color: Brand.green)),
      const SizedBox(height: 20),
      TextField(
        controller: code,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        maxLength: 8,
        onSubmitted: (_) => verifyCode(),
        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 10),
        decoration: const InputDecoration(counterText: '', hintText: '••••••', labelText: 'Confirmation code'),
      ),
      const SizedBox(height: 10),
      FilledButton.icon(onPressed: verifying ? null : verifyCode, icon: const Icon(Icons.verified_outlined), label: const Text('Verify code')),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Brand.blue.withValues(alpha: .07), borderRadius: BorderRadius.circular(6)),
        child: const Row(children: [
          Icon(Icons.devices_outlined, color: Brand.blue),
          SizedBox(width: 12),
          Expanded(child: Text('Type the code above, or tap "Confirm my email" in the message on any device — even your phone. '
              'Keep this page open: it continues to your dashboard automatically.')),
        ]),
      ),
      const SizedBox(height: 20),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4)),
        const SizedBox(width: 12),
        Text('Waiting for confirmation…', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 22),
      OutlinedButton.icon(onPressed: checking ? null : () => check(manual: true), icon: const Icon(Icons.refresh_outlined), label: const Text("I tapped the link — continue")),
      const SizedBox(height: 10),
      OutlinedButton(onPressed: resending || cooldown > 0 ? null : resend,
          child: Text(cooldown > 0 ? 'Resend email in ${cooldown}s' : 'Resend confirmation email')),
      TextButton(onPressed: widget.onBack, child: const Text('Use a different email')),
      const SizedBox(height: 6),
      Text("Can't find it? Check Spam or Promotions.", textAlign: TextAlign.center, style: t.bodySmall?.copyWith(color: Colors.grey)),
    ]);
  }
}
