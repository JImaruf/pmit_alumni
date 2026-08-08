import 'package:hive_flutter/hive_flutter.dart';

/// Hive-backed session service for persistent login (Remember Me).
///
/// Stores whether the user opted to be remembered and their role
/// so the app can route directly to the correct shell on restart.
///
/// Keys stored in Hive box [_boxName]:
///   - [_kRememberMe]  bool   — did the user tick "Remember Me"?
///   - [kUserRole]    String — 'admin' | 'alumni'
///   - [_kUserId]      String — Supabase user UUID
///   - [_kSavedEmail]  String — remembered email address
class SessionService {
  SessionService._();

  static const String _boxName = 'auth_session';
  static const String _kRememberMe = 'remember_me';
  static const String kUserRole = 'user_role';
  static const String _kUserId = 'user_id';
  static const String _kSavedEmail = 'saved_email';

  // Role constants
  static const String roleAdmin = 'admin';
  static const String roleAlumni = 'alumni';

  static late Box _box;

  /// Must be called once during [main()] after [Hive.initFlutter()].
  static Future<void> init() async {
    _box = await Hive.openBox(_boxName);
  }

  // ── Reads ────────────────────────────────────────────────────────

  /// Whether the user chose "Remember Me" on their last login.
  static bool get rememberMe =>
      _box.get(_kRememberMe, defaultValue: false) as bool;

  /// The saved user role, or null if no session is persisted.
  static String? get savedRole => _box.get(kUserRole) as String?;

  /// The saved user ID, or null if no session is persisted.
  static String? get savedUserId => _box.get(_kUserId) as String?;

  /// The saved email address, or null if not remembered.
  static String? get savedEmail => _box.get(_kSavedEmail) as String?;

  /// Returns true if a valid remembered session exists.
  static bool get hasSession =>
      rememberMe && savedRole != null && savedUserId != null;

  // ── Writes ───────────────────────────────────────────────────────

  /// Persists the user session locally.
  ///
  /// Call this after a successful login when [rememberMe] is true.
  static Future<void> saveSession({
    required bool rememberMe,
    required String userId,
    required String email,
  }) async {
    await _box.put(_kRememberMe, rememberMe);
    // await _box.put(kUserRole, role);
    await _box.put(_kUserId, userId);
    if (rememberMe) {
      await _box.put(_kSavedEmail, email);
    } else {
      await _box.delete(_kSavedEmail);
    }
  }

  static Future<void> updateRole(String role) async {
    await _box.put(kUserRole, role);
  }

  /// Clears all locally stored session data.
  ///
  /// Call this on logout.
  static Future<void> clearSession() async {
    // Clear active session identifiers so they cannot auto-login
    await _box.delete(kUserRole);
    await _box.delete(_kUserId);

    // If rememberMe is false, clear the saved credentials completely
    if (!rememberMe) {
      await _box.delete(_kRememberMe);
      await _box.delete(_kSavedEmail);
    }
  }
}
