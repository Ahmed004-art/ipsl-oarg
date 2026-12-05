import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'providers.dart';
import 'theme.dart';

/// Photo chosen on the sign-up form, kept until the user has a session
/// (e.g. after confirming their email and signing in from this browser).
class PendingAvatar {
  static Uint8List? bytes;
  static String? ext;
  static String? email;
}

class AvatarService {
  /// Photos uploaded in this session, shown instantly instead of re-downloading.
  static final recent = <String, Uint8List>{};

  static const _types = {'png': 'image/png', 'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'webp': 'image/webp'};

  /// Opens the picker; returns bytes + extension or null.
  static Future<(Uint8List, String)?> pick() async {
    final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: _types.keys.toList());
    if (res.isEmpty) return null;
    final f = res.first;
    final ext = f.name.split('.').last.toLowerCase();
    final bytes = await f.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) throw Exception('Photo must be smaller than 2 MB');
    return (bytes, ext);
  }

  /// Uploads to avatars/{uid}/..., saves the public URL on the profile.
  static Future<String> upload(Uint8List bytes, String ext) async {
    final uid = sb.auth.currentUser!.id;
    final path = '$uid/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await sb.storage.from('avatars').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: _types[ext], upsert: true));
    final url = sb.storage.from('avatars').getPublicUrl(path);
    recent[url] = bytes;
    await sb.from('profiles').update({'avatar_url': url}).eq('id', uid);
    return url;
  }

  /// Uploads a photo picked during sign-up once the user is signed in.
  static Future<bool> flushPending() async {
    final u = sb.auth.currentUser;
    if (PendingAvatar.bytes == null || u == null) return false;
    if (PendingAvatar.email != null && PendingAvatar.email!.toLowerCase() != (u.email ?? '').toLowerCase()) return false;
    try {
      await upload(PendingAvatar.bytes!, PendingAvatar.ext!);
      PendingAvatar.bytes = null;
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Circular avatar with photo or coloured initials.
class UserAvatar extends StatelessWidget {
  final String? url, name;
  final double radius;
  final Uint8List? bytes;
  const UserAvatar({super.key, this.url, this.name, this.radius = 18, this.bytes});

  @override
  Widget build(BuildContext context) {
    final n = (name ?? '?').trim();
    final initials = n.isEmpty ? '?' : n.split(RegExp(r'\s+')).take(2).map((w) => w[0].toUpperCase()).join();
    final palette = [Brand.green, Brand.blue, const Color(0xFF7C3AED), const Color(0xFFEA580C), const Color(0xFF0891B2)];
    final color = palette[n.codeUnits.fold<int>(0, (a, b) => a + b) % palette.length];
    ImageProvider? img;
    if (bytes != null) {
      img = MemoryImage(bytes!);
    } else if (url != null && AvatarService.recent.containsKey(url)) {
      img = MemoryImage(AvatarService.recent[url]!);
    } else if (url != null && url!.isNotEmpty) {
      img = NetworkImage(url!);
    }
    return Container(
      padding: EdgeInsets.all(radius > 30 ? 3 : 0),
      decoration: radius > 30 ? const BoxDecoration(shape: BoxShape.circle, gradient: Brand.heroGradient) : null,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: color,
        foregroundImage: img,
        child: Text(initials, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: radius * .75)),
      ),
    );
  }
}
