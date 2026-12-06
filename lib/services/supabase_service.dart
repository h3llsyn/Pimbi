import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class PimbiSupabase {
  PimbiSupabase._();

  static SupabaseClient get client => Supabase.instance.client;
  static User? get user => client.auth.currentUser;
  static bool get isSignedIn => user != null;

  static Future<AuthResponse> signUp({
    required String name,
    required String email,
    required String password,
  }) {
    return client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': name.trim()},
      emailRedirectTo: 'pimbi://login-callback/',
    );
  }

  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> signOut() => client.auth.signOut();

  static Future<void> sendPasswordReset(String email) {
    return client.auth.resetPasswordForEmail(email.trim());
  }

  static Future<Map<String, dynamic>?> getProfile() async {
    final current = user;
    if (current == null) return null;

    Map<String, dynamic> profile = {};
    try {
      final row = await client.from('profiles')
          .select().eq('id', current.id).maybeSingle();
      if (row != null) profile = Map<String, dynamic>.from(row);
    } catch (_) {
      // Use Auth metadata if the profiles table is unavailable or restricted.
    }

    final authName = current.userMetadata?['full_name']?.toString().trim() ?? '';
    final savedName = profile['display_name']?.toString().trim() ?? '';
    if (savedName.isEmpty && authName.isNotEmpty) {
      profile['display_name'] = authName;
    }

    final metadataAvatar = current.userMetadata?['avatar_url']?.toString() ?? '';
    final savedAvatar = profile['avatar_url']?.toString() ?? '';
    final path = metadataAvatar.isNotEmpty ? metadataAvatar : savedAvatar;
    if (path != null && path.isNotEmpty) {
      try {
        profile['avatar_signed_url'] = await client.storage
            .from('profile-photos').createSignedUrl(path, 60 * 60);
      } catch (_) {
        profile['avatar_signed_url'] = null;
      }
    }
    return profile;
  }

  static Future<void> updateProfile({required String displayName}) async {
    final current = user;
    if (current == null) throw const AuthException('Faça login novamente.');
    final name = displayName.trim();

    await client.auth.updateUser(
      UserAttributes(data: {'full_name': name}),
    );

    try {
      await client.from('profiles').upsert({
        'id': current.id,
        'display_name': name,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {
      // Auth metadata remains saved and is used as the profile fallback.
    }
  }

  static Future<String> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    final current = user;
    if (current == null) throw const AuthException('Faça login para enviar uma foto.');
    final safeExtension = fileExtension.toLowerCase().replaceAll('.', '');
    if (!['jpg', 'jpeg', 'png', 'webp'].contains(safeExtension)) {
      throw const FormatException('Formato de imagem não suportado.');
    }
    final path = '${current.id}/avatar.$safeExtension';
    final contentType = safeExtension == 'png'
        ? 'image/png'
        : safeExtension == 'webp'
            ? 'image/webp'
            : 'image/jpeg';
    await client.storage.from('profile-photos').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(upsert: true, contentType: contentType),
    );
    final url = await client.storage.from('profile-photos').createSignedUrl(path, 60 * 60);
    // Keep the storage path in Auth metadata as a fallback when the
    // profiles row cannot be read because of table policies.
    try {
      await client.auth.updateUser(
        UserAttributes(data: {'avatar_url': path}),
      );
    } catch (_) {
      // The profile table remains the fallback if Auth metadata cannot update.
    }
    try {
      await client.from('profiles').upsert({
        'id': current.id,
        'avatar_url': path,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {
      // Auth metadata keeps the avatar path available to the app.
    }
    return url;
  }

  static Future<List<Map<String, dynamic>>> history() async {
    if (!isSignedIn) return [];
    final rows = await client
        .from('focus_sessions')
        .select('session_type,duration_minutes,completed_at')
        .order('completed_at', ascending: false)
        .limit(300);
    return rows.map((row) => {
      'type': row['session_type'],
      'minutes': row['duration_minutes'],
      'date': row['completed_at'],
    }).toList();
  }

  static Future<void> recordSession(String type, int minutes) async {
    final current = user;
    if (current == null || minutes < 1) return;
    await client.from('focus_sessions').insert({
      'user_id': current.id,
      'session_type': type,
      'duration_minutes': minutes,
      'completed_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  static Future<int?> getTimerMinutes(String key) async {
    final current = user;
    if (current == null) return null;
    final row = await client.from('user_settings')
        .select().eq('user_id', current.id).maybeSingle();
    if (row == null) return null;
    switch (key) {
      case 'pomodoro': return row['pomodoro_minutes'] as int?;
      case 'short': return row['short_break_minutes'] as int?;
      case 'long': return row['long_break_minutes'] as int?;
      default: return null;
    }
  }

  static Future<void> setTimerMinutes(String key, int value) async {
    final current = user;
    if (current == null) return;
    final column = switch (key) {
      'pomodoro' => 'pomodoro_minutes',
      'short' => 'short_break_minutes',
      'long' => 'long_break_minutes',
      _ => throw ArgumentError.value(key, 'key'),
    };
    await client.from('user_settings').upsert({
      'user_id': current.id,
      column: value,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }
}
