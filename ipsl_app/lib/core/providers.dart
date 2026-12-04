import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

SupabaseClient get sb => Supabase.instance.client;

/// Emits on every auth change.
final authStateProvider = StreamProvider<AuthState>((ref) => sb.auth.onAuthStateChange);

/// Current user's profile row (null when signed out).
final profileProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  ref.watch(authStateProvider);
  final uid = sb.auth.currentUser?.id;
  if (uid == null) return null;
  return await sb.from('profiles').select().eq('id', uid).maybeSingle();
});

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.light;
  void toggle() => state = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
}
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

/// Live unread notification count via Realtime.
final notificationsProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  ref.watch(authStateProvider);
  final uid = sb.auth.currentUser?.id;
  if (uid == null) return Stream.value([]);
  return sb.from('notifications').stream(primaryKey: ['id']).eq('user_id', uid).order('created_at');
});

/// Bridges a stream to go_router's refreshListenable.
class StreamListenable extends ChangeNotifier {
  late final StreamSubscription _sub;
  StreamListenable(Stream s) { _sub = s.listen((_) => notifyListeners()); }
  @override
  void dispose() { _sub.cancel(); super.dispose(); }
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? const Color(0xFFDC3545) : const Color(0xFF0B1E3A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      width: 420,
    ));
}

String friendlyError(Object e) {
  if (e is AuthException) return e.message;
  if (e is PostgrestException) return e.message;
  if (e is StorageException) return e.message;
  return e.toString().replaceFirst('Exception: ', '');
}
