import 'dart:developer';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/message_model.dart';
import '../models/post_model.dart';
import '../models/user_model.dart';
import '../repositories/auth_repository.dart';
import '../repositories/chat_repository.dart';
import '../repositories/post_repository.dart';
import '../repositories/user_repository.dart';

// ── Repos ─────────────────────────────────────────────────────────

final authRepoProvider = Provider((_) => AuthRepository());
final userRepoProvider = Provider((_) => UserRepository());
final postRepoProvider = Provider((_) => PostRepository());
final chatRepoProvider = Provider((_) => ChatRepository());

// ── Current user (in-memory) ──────────────────────────────────────

final meProvider = StateProvider<UserModel?>((ref) => null);

// ── Admin convenience provider ────────────────────────────────────

final isAdminProvider = Provider<bool>((ref) {
  return ref.watch(meProvider)?.isAdmin ?? false;
});

// ── Supabase auth state ───────────────────────────────────────────

final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.read(authRepoProvider).authState,
);

// ── Alumni stream ─────────────────────────────────────────────────

final alumniStreamProvider = StreamProvider.family<List<UserModel>, String>(
  (ref, excludeId) => ref.read(userRepoProvider).streamAll(excludeId: excludeId),
);

// ── Feed / Posts stream ───────────────────────────────────────────

final postsProvider = StreamProvider.family<List<PostModel>, String>(
  (ref, myUid) => ref.read(postRepoProvider).streamPosts(myUid),
);

// ── Comments stream ───────────────────────────────────────────────

final commentsProvider = StreamProvider.family<List<CommentModel>, String>(
  (ref, postId) => ref.read(postRepoProvider).streamComments(postId),
);

// ── Messages stream ───────────────────────────────────────────────

final messagesProvider = StreamProvider.family<List<MessageModel>, String>(
  (ref, chatId) => ref.read(chatRepoProvider).streamMessages(chatId),
);

// ── Chat threads stream ───────────────────────────────────────────

final threadsProvider = StreamProvider.family<List<ChatThread>, String>(
  (ref, uid) => ref.read(chatRepoProvider).streamThreads(uid),
);

// ── Search query ──────────────────────────────────────────────────

final searchQueryProvider = StateProvider<String>((_) => '');

final searchResultsProvider =
    FutureProvider.autoDispose.family<List<UserModel>, String>((ref, q) async {
  final me = ref.read(meProvider);
  if (q.trim().isEmpty) {
    return ref.read(userRepoProvider).fetchAll(excludeId: me?.id);
  }
  return ref.read(userRepoProvider).search(q, excludeId: me?.id);
});

// ── Admin: Pending users stream ───────────────────────────────────

final pendingUsersProvider = StreamProvider<List<UserModel>>(
  (ref) => ref.read(userRepoProvider).streamPendingUsers(),
);

// ── Admin: All general users stream ──────────────────────────────

final allGeneralUsersProvider = StreamProvider<List<UserModel>>(
  (ref) => ref.read(userRepoProvider).streamAllGeneralUsers(),
);

// ── Auth notifier ─────────────────────────────────────────────────

class AuthNotifier extends StateNotifier<AsyncValue<UserModel?>> {
  final AuthRepository _repo;
  final Ref _ref;

  AuthNotifier(this._repo, this._ref) : super(const AsyncValue.loading()) {
    _init();
  }

  Future<void> _init() async {
    final u = await _repo.fetchProfile();
    _ref.read(meProvider.notifier).state = u;
    state = AsyncValue.data(u);
  }

  Future<String?> signUp({
    required String name, required String email,
    required String password, required String batch,
    String? rollId, String? mobile,
  }) async {
    log('AuthNotifier.signUp called with name=$name, email=$email, batch=$batch, rollId=$rollId, mobile=$mobile');
    state = const AsyncValue.loading();
    try {
      await _repo.signUp(
        name: name, email: email, password: password,
        batch: batch, rollId: rollId, mobile: mobile,
      );
      log('AuthNotifier.signUp succeeded — user is pending approval');
      // Stay logged out; user must wait for admin approval
      state = const AsyncValue.data(null);
      return 'SIGNUP_PENDING'; // special signal for signup screen
    } on AuthException catch (e, st) {
      log('AuthNotifier.signUp AuthException: ${e.message}', stackTrace: st);
      state = const AsyncValue.data(null);
      return _parse(e.message);
    } catch (e, st) {
      log('AuthNotifier.signUp unknown error: $e', stackTrace: st);
      state = const AsyncValue.data(null);
      return 'Something went wrong. Please try again.';
    }
  }

  Future<String?> signIn({required String email, required String password}) async {
    state = const AsyncValue.loading();
    try {
      final u = await _repo.signIn(email: email, password: password);
      _ref.read(meProvider.notifier).state = u;
      state = AsyncValue.data(u);
      return null;
    } on AuthException catch (e) {
      state = const AsyncValue.data(null);
      return _parse(e.message);
    } catch (e) {
      state = const AsyncValue.data(null);
      final msg = e.toString().replaceFirst('Exception: ', '');
      return _parse(msg);
    }
  }

  Future<void> signOut() async {
    await _repo.signOut();
    _ref.read(meProvider.notifier).state = null;
    state = const AsyncValue.data(null);
  }

  String _parse(String m) {
    if (m.contains('PENDING_APPROVAL'))   return 'PENDING_APPROVAL';
    if (m.contains('ACCOUNT_REJECTED'))   return 'Your account has been rejected by the admin.';
    if (m.contains('already registered')) return 'Email already registered.';
    if (m.contains('Invalid login'))      return 'Incorrect email or password.';
    if (m.contains('Email not confirmed')) return 'Please confirm your email.';
    if (m.contains('Password should'))    return 'Password must be at least 6 characters.';
    return m;
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AsyncValue<UserModel?>>(
  (ref) => AuthNotifier(ref.read(authRepoProvider), ref),
);
