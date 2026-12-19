import 'dart:async';
import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pmit_alumni/core/services/chat_read_service.dart';
import 'package:pmit_alumni/core/services/session_service.dart';
import 'package:pmit_alumni/core/utils/toast_utils.dart';
import 'package:pmit_alumni/data/models/event_model.dart';
import 'package:pmit_alumni/data/models/message_model.dart';
import 'package:pmit_alumni/data/models/post_model.dart';
import 'package:pmit_alumni/data/models/user_model.dart';
import 'package:pmit_alumni/data/repositories/auth_repository.dart';
import 'package:pmit_alumni/data/repositories/chat_repository.dart';
import 'package:pmit_alumni/data/repositories/event_repository.dart';
import 'package:pmit_alumni/data/repositories/post_repository.dart';
import 'package:pmit_alumni/data/repositories/user_repository.dart';

// ── Repos ─────────────────────────────────────────────────────────

final authRepoProvider = Provider((_) => AuthRepository());
final userRepoProvider = Provider((_) => UserRepository());
final postRepoProvider = Provider((_) => PostRepository());
final chatRepoProvider = Provider((_) => ChatRepository());
final eventRepoProvider = Provider((_) => EventRepository());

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

// ── Comments stream ───────────────────────────────────────────────

final commentsProvider =
    StreamProvider.autoDispose.family<List<CommentModel>, String>(
  (ref, postId) => ref.read(postRepoProvider).streamComments(postId),
);

// ── Events & Registrations streams ────────────────────────────────

final eventsStreamProvider = StreamProvider<List<EventModel>>(
  (ref) => ref.read(eventRepoProvider).streamEvents(),
);

final myEventRegistrationsProvider =
    StreamProvider.family<List<EventRegistration>, String>(
  (ref, uid) => ref.read(eventRepoProvider).streamMyRegistrations(uid),
);

final eventRegistrationsProvider =
    StreamProvider.family<List<EventRegistration>, String>(
  (ref, eventId) =>
      ref.read(eventRepoProvider).streamEventRegistrations(eventId),
);

final allEventRegistrationsAdminProvider =
    StreamProvider<List<EventRegistration>>(
  (ref) => ref.read(eventRepoProvider).streamAllRegistrationsAdmin(),
);

// ── Messages stream ───────────────────────────────────────────────

final messagesProvider = StreamProvider.family<List<MessageModel>, String>(
  (ref, chatId) => ref.read(chatRepoProvider).streamMessages(chatId),
);

// ── Chat threads stream ───────────────────────────────────────────

final threadsProvider = StreamProvider.family<List<ChatThread>, String>(
  (ref, uid) => ref.read(chatRepoProvider).streamThreads(uid),
);

// ── Chat Seen / Unread State ──────────────────────────────────────

class ChatReadNotifier extends StateNotifier<Map<String, DateTime>> {
  final String _myUid;

  ChatReadNotifier(this._myUid)
      : super(ChatReadService.loadForUser(_myUid));

  Future<void> markSeen(String chatId, {DateTime? messageTime}) async {
    final effective = await ChatReadService.markSeen(
      _myUid,
      chatId,
      messageTime: messageTime,
    );
    if (!mounted) return;
    final prev = state[chatId];
    if (prev == null || effective.isAfter(prev)) {
      state = {...state, chatId: effective};
    }
  }
}

final chatReadProvider =
    StateNotifierProvider.family<ChatReadNotifier, Map<String, DateTime>, String>(
  (ref, myUid) => ChatReadNotifier(myUid),
);

// ── Inbox Conversations Provider ──────────────────────────────────

class InboxItem {
  final ChatThread thread;
  final UserModel otherUser;

  const InboxItem({
    required this.thread,
    required this.otherUser,
  });
}

final inboxConversationsProvider =
    FutureProvider.family<List<InboxItem>, String>((ref, myUid) async {
  // Watch real-time threads stream
  final threadsAsync = ref.watch(threadsProvider(myUid));
  final List<ChatThread> threads;
  if (threadsAsync.isLoading && !threadsAsync.hasValue) {
    threads = await ref.watch(threadsProvider(myUid).future);
  } else {
    threads = threadsAsync.value ?? [];
  }

  // 1. Only include threads where messages have actually been exchanged
  final activeThreads = threads.where((t) {
    return t.lastMessage != null || t.lastMessageAt != null;
  }).toList();

  if (activeThreads.isEmpty) return [];

  // 2. Deduplicate by other participant ID, picking the most recent thread
  final Map<String, ChatThread> threadMap = {};
  for (final t in activeThreads) {
    final otherId = t.participantIds.firstWhere(
      (id) => id != myUid,
      orElse: () => '',
    );
    if (otherId.isEmpty) continue;
    final existing = threadMap[otherId];
    if (existing == null) {
      threadMap[otherId] = t;
    } else if (t.lastMessageAt != null) {
      if (existing.lastMessageAt == null ||
          t.lastMessageAt!.isAfter(existing.lastMessageAt!)) {
        threadMap[otherId] = t;
      }
    }
  }

  // 3. Sort by lastMessageAt descending (latest activity first)
  final sortedThreads = threadMap.values.toList()
    ..sort((a, b) {
      if (a.lastMessageAt == null && b.lastMessageAt == null) return 0;
      if (a.lastMessageAt == null) return 1;
      if (b.lastMessageAt == null) return -1;
      return b.lastMessageAt!.compareTo(a.lastMessageAt!);
    });

  final otherIds = sortedThreads
      .map((t) => t.participantIds.firstWhere((id) => id != myUid, orElse: () => ''))
      .where((id) => id.isNotEmpty)
      .toList();

  // 4. Batch-fetch user profiles for only these conversation participants (cached)
  final userMap = await ref.read(userRepoProvider).getUsersMap(otherIds);

  // 5. Construct InboxItem list in order (only approved alumni)
  final List<InboxItem> items = [];
  for (final t in sortedThreads) {
    final otherId = t.participantIds.firstWhere((id) => id != myUid, orElse: () => '');
    final user = userMap[otherId];
    if (user != null && user.isApproved) {
      items.add(InboxItem(thread: t, otherUser: user));
    }
  }
  return items;
});

// ── Search query ──────────────────────────────────────────────────

final searchQueryProvider = StateProvider<String>((_) => '');

final searchResultsProvider = FutureProvider.autoDispose
    .family<List<UserModel>, String>((ref, q) async {
      final me = ref.read(meProvider);
      final query = q.trim();
      if (query.isEmpty) {
        return ref.read(userRepoProvider).fetchAll(excludeId: me?.id);
      }
      return ref.read(userRepoProvider).searchUsersServerSide(query, excludeId: me?.id);
    });

// ── Admin: Pending users stream ───────────────────────────────────

final pendingUsersProvider = StreamProvider<List<UserModel>>(
  (ref) => ref.read(userRepoProvider).streamPendingUsers(),
);

// ── Admin: All general users stream ──────────────────────────────

final allGeneralUsersProvider = StreamProvider<List<UserModel>>(
  (ref) => ref.read(userRepoProvider).streamAllGeneralUsers(),
);

// ── Admin: Pending search (server-side ilike) ─────────────────────

final pendingSearchProvider = FutureProvider.autoDispose
    .family<List<UserModel>, String>((ref, query) {
      return ref.read(userRepoProvider).fetchPendingUsersSearch(query);
    });

// ── Single User Provider ──────────────────────────────────────────

final userByIdProvider = FutureProvider.family<UserModel?, String>((ref, uid) {
  return ref.read(userRepoProvider).fetchUserById(uid);
});

final userStreamByIdProvider = StreamProvider.family<UserModel?, String>((ref, uid) {
  return ref.read(userRepoProvider).streamUserById(uid);
});

// ── Admin: Paginated Users state & notifier ───────────────────────

class AdminUsersPaginatedState {
  final List<UserModel> items;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? error;
  final int currentPage;
  final String query;

  const AdminUsersPaginatedState({
    this.items = const [],
    this.isLoading = true,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
    this.currentPage = 0,
    this.query = '',
  });

  AdminUsersPaginatedState copyWith({
    List<UserModel>? items,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
    int? currentPage,
    String? query,
  }) => AdminUsersPaginatedState(
    items: items ?? this.items,
    isLoading: isLoading ?? this.isLoading,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    hasMore: hasMore ?? this.hasMore,
    error: error ?? this.error,
    currentPage: currentPage ?? this.currentPage,
    query: query ?? this.query,
  );
}

class AdminUsersNotifier extends StateNotifier<AdminUsersPaginatedState> {
  final UserRepository _repo;
  static const int _pageSize = 20;
  Timer? _debounce;

  AdminUsersNotifier(this._repo) : super(const AdminUsersPaginatedState()) {
    _load(page: 0, query: '');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (!mounted) return;
    state = AdminUsersPaginatedState(isLoading: true, query: state.query);
    await _load(page: 0, query: state.query);
  }

  void search(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      state = AdminUsersPaginatedState(isLoading: true, query: query);
      _load(page: 0, query: query);
    });
  }

  Future<void> loadMore() async {
    if (!mounted || state.isLoadingMore || !state.hasMore || state.isLoading) {
      return;
    }
    state = state.copyWith(isLoadingMore: true);
    final nextPage = state.currentPage + 1;
    try {
      final items = await _repo.fetchAllGeneralUsersPaged(
        page: nextPage,
        pageSize: _pageSize,
        query: state.query.isEmpty ? null : state.query,
      );
      if (!mounted) return;
      state = state.copyWith(
        items: [...state.items, ...items],
        hasMore: items.length == _pageSize,
        isLoadingMore: false,
        currentPage: nextPage,
      );
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  /// Removes a user from the local list immediately after deletion.
  void removeUser(String id) {
    if (!mounted) return;
    state = state.copyWith(
      items: state.items.where((u) => u.id != id).toList(),
    );
  }

  Future<void> _load({required int page, required String query}) async {
    try {
      final items = await _repo.fetchAllGeneralUsersPaged(
        page: page,
        pageSize: _pageSize,
        query: query.isEmpty ? null : query,
      );
      if (!mounted) return;
      state = AdminUsersPaginatedState(
        items: items,
        hasMore: items.length == _pageSize,
        isLoading: false,
        currentPage: page,
        query: query,
      );
    } catch (e) {
      if (!mounted) return;
      state = AdminUsersPaginatedState(
        isLoading: false,
        error: e.toString(),
        query: query,
      );
    }
  }
}

final adminUsersProvider =
    StateNotifierProvider<AdminUsersNotifier, AdminUsersPaginatedState>(
      (ref) => AdminUsersNotifier(ref.read(userRepoProvider)),
    );

// ── Paginated Feed state & notifier (Used by Public & Admin) ──────

class FeedPaginatedState {
  final List<PostModel> items;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? error;
  final int currentPage;
  final String query;

  const FeedPaginatedState({
    this.items = const [],
    this.isLoading = true,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
    this.currentPage = 0,
    this.query = '',
  });

  FeedPaginatedState copyWith({
    List<PostModel>? items,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
    int? currentPage,
    String? query,
  }) => FeedPaginatedState(
    items: items ?? this.items,
    isLoading: isLoading ?? this.isLoading,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    hasMore: hasMore ?? this.hasMore,
    error: error ?? this.error,
    currentPage: currentPage ?? this.currentPage,
    query: query ?? this.query,
  );
}

class FeedNotifier extends StateNotifier<FeedPaginatedState> {
  final PostRepository _repo;
  final String _myUid;
  static const int _pageSize = 20;
  Timer? _debounce;

  FeedNotifier(this._repo, this._myUid) : super(const FeedPaginatedState()) {
    _load(page: 0, query: '');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (!mounted) return;
    state = FeedPaginatedState(isLoading: true, query: state.query);
    await _load(page: 0, query: state.query);
  }

  void search(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      state = FeedPaginatedState(isLoading: true, query: query);
      _load(page: 0, query: query);
    });
  }

  Future<void> loadMore() async {
    if (!mounted || state.isLoadingMore || !state.hasMore || state.isLoading) {
      return;
    }
    state = state.copyWith(isLoadingMore: true);
    final nextPage = state.currentPage + 1;
    try {
      final items = await _repo.fetchPostsPaged(
        myUid: _myUid,
        page: nextPage,
        pageSize: _pageSize,
        query: state.query.isEmpty ? null : state.query,
      );
      if (!mounted) return;
      state = state.copyWith(
        items: [...state.items, ...items],
        hasMore: items.length == _pageSize,
        isLoadingMore: false,
        currentPage: nextPage,
      );
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  /// Removes a post from the local list immediately after deletion.
  void removePost(String postId) {
    state = state.copyWith(
      items: state.items.where((p) => p.id != postId).toList(),
    );
  }

  /// Optimistically toggles like status on a post without reloading the feed.
  void toggleLikeOptimistically(String postId) {
    final idx = state.items.indexWhere((p) => p.id == postId);
    if (idx == -1) return;

    final post = state.items[idx];
    final isLiked = post.isLikedByMe;

    final updated = post.copyWith(
      likeCount: post.likeCount + (isLiked ? -1 : 1),
      isLikedByMe: !isLiked,
    );

    final newItems = List<PostModel>.from(state.items);
    newItems[idx] = updated;
    state = state.copyWith(items: newItems);
  }

  /// Optimistically increments the comment count.
  void incrementCommentCountOptimistically(String postId) {
    final idx = state.items.indexWhere((p) => p.id == postId);
    if (idx == -1) return;

    final post = state.items[idx];
    final updated = post.copyWith(commentCount: post.commentCount + 1);

    final newItems = List<PostModel>.from(state.items);
    newItems[idx] = updated;
    state = state.copyWith(items: newItems);
  }

  Future<void> _load({required int page, required String query}) async {
    try {
      final items = await _repo.fetchPostsPaged(
        myUid: _myUid,
        page: page,
        pageSize: _pageSize,
        query: query.isEmpty ? null : query,
      );
      if (!mounted) return;
      state = FeedPaginatedState(
        items: items,
        hasMore: items.length == _pageSize,
        isLoading: false,
        currentPage: page,
        query: query,
      );
    } catch (e) {
      if (!mounted) return;
      state = FeedPaginatedState(
        isLoading: false,
        error: e.toString(),
        query: query,
      );
    }
  }
}

final feedProvider =
    StateNotifierProvider.family<FeedNotifier, FeedPaginatedState, String>(
      (ref, myUid) => FeedNotifier(ref.read(postRepoProvider), myUid),
    );

final adminFeedProvider =
    StateNotifierProvider.family<FeedNotifier, FeedPaginatedState, String>(
      (ref, myUid) => FeedNotifier(ref.read(postRepoProvider), myUid),
    );

// ── Alumni List FutureProvider (For Companies/Dashboard) ──────────

final alumniListProvider = FutureProvider.family<List<UserModel>, String>((
  ref,
  excludeId,
) async {
  return ref.read(userRepoProvider).fetchAll(excludeId: excludeId);
});

// ── Auth notifier ─────────────────────────────────────────────────

class AuthNotifier extends StateNotifier<AsyncValue<UserModel?>> {
  final AuthRepository _repo;
  final Ref _ref;

  AuthNotifier(this._repo, this._ref) : super(const AsyncValue.loading()) {
    _init();
  }

  Future<void> _init() async {
    // ── Remember Me gate ────────────────────────────────────────────
    // If the user did NOT tick "Remember Me" on their last login,
    // sign out any lingering Supabase session so the login screen shows.
    if (!SessionService.rememberMe) {
      try {
        await _repo.signOut();
      } catch (_) {
        // Ignore errors if there is nothing to sign out
      }
      _ref.read(meProvider.notifier).state = null;
      state = const AsyncValue.data(null);
      return;
    }

    // "Remember Me" is set — try to restore the session
    final u = await _repo.fetchProfile();
    _ref.read(meProvider.notifier).state = u;
    if (u == null) {
      // Session token expired or revoked — clear stored data
      await SessionService.clearSession();
    }
    state = AsyncValue.data(u);
  }

  Future<String?> signUp({
    required String name,
    required String email,
    required String password,
    required String batch,
    String? rollId,
    String? mobile,
  }) async {
    log(
      'AuthNotifier.signUp called with name=$name, email=$email, batch=$batch, rollId=$rollId, mobile=$mobile',
    );
    state = const AsyncValue.loading();
    try {
      await _repo.signUp(
        name: name,
        email: email,
        password: password,
        batch: batch,
        rollId: rollId,
        mobile: mobile,
      );
      log('AuthNotifier.signUp succeeded — user is pending approval');
      // Stay logged out; user must wait for admin approval
      state = const AsyncValue.data(null);
      return 'SIGNUP_PENDING'; // special signal for signup screen
    } on AuthException catch (e, st) {
      log('AuthNotifier.signUp AuthException: ${e.message}', stackTrace: st);
      state = const AsyncValue.data(null);
      final errMsg = _parse(e.message);
      AppToast.error(errMsg);
      return errMsg;
    } catch (e, st) {
      log('AuthNotifier.signUp unknown error: $e', stackTrace: st);
      state = const AsyncValue.data(null);
      const msg = 'Something went wrong. Please try again.';
      AppToast.error(msg);
      return msg;
    }
  }

  /// Signs the user in.
  ///
  /// [rememberMe] controls whether the session is persisted locally
  /// via [SessionService]. Returns null on success, or an error string.
  Future<String?> signIn({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    state = const AsyncValue.loading();
    try {
      final u = await _repo.signIn(email: email, password: password);

      // Save session to Hive based on Remember Me preference
      await SessionService.saveSession(
        rememberMe: rememberMe,
        // role: u.isAdmin ? SessionService.roleAdmin : SessionService.roleAlumni,
        userId: u.id,
        email: email,
      );

      _ref.read(meProvider.notifier).state = u;
      state = AsyncValue.data(u);
      AppToast.success('Welcome back, ${u.name.split(' ').first}! 👋');
      return null;
    } on AuthException catch (e) {
      state = const AsyncValue.data(null);
      final errMsg = _parse(e.message);
      if (errMsg == 'PENDING_APPROVAL') {
        AppToast.warning('Not approved yet. Contact with admin.');
      } else {
        AppToast.error(errMsg);
      }
      return errMsg;
    } on PostgrestException catch (e) {
      state = const AsyncValue.data(null);
      log('AuthNotifier.signIn PostgrestException: ${e.code} ${e.message}');
      final errMsg = _parse('${e.code ?? ''} ${e.message}');
      AppToast.error(errMsg);
      return errMsg;
    } catch (e) {
      state = const AsyncValue.data(null);
      final raw = e.toString().replaceFirst('Exception: ', '');
      log('AuthNotifier.signIn error: $raw');
      final errMsg = _parse(raw);
      if (errMsg == 'PENDING_APPROVAL') {
        AppToast.warning('Not approved yet. Contact with admin.');
      } else {
        AppToast.error(errMsg);
      }
      return errMsg;
    }
  }

  Future<void> signOut() async {
    // Clear the Hive session first so the Remember Me gate resets
    await _repo.signOut();
    await SessionService.clearSession();
    _ref.read(meProvider.notifier).state = null;
    _ref.invalidate(adminUsersProvider);
    _ref.invalidate(pendingUsersProvider);
    _ref.invalidate(adminFeedProvider);
    state = const AsyncValue.data(null);
    AppToast.logout();
  }

  Future<String?> sendPasswordResetOtp(String email) async {
    try {
      await _repo.sendPasswordResetOtp(email);
      return null;
    } on AuthException catch (e) {
      return _parse(e.message);
    } catch (e) {
      return _parse(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<String?> verifyRecoveryOtp({
    required String email,
    required String otp,
  }) async {
    try {
      await _repo.verifyRecoveryOtp(email: email, otp: otp);
      return null;
    } on AuthException catch (e) {
      return _parse(e.message);
    } catch (e) {
      return _parse(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<String?> updateRecoveredPassword(String newPassword) async {
    try {
      await _repo.updateRecoveredPassword(newPassword);
      return null;
    } on AuthException catch (e) {
      return _parse(e.message);
    } catch (e) {
      return _parse(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> clearRecoverySessionIfAny() async {
    if (_repo.currentSession != null) {
      try {
        await _repo.signOut();
      } catch (_) {}
    }
  }

  String _parse(String m) {
    final ml = m.toLowerCase();
    if (m.contains('PENDING_APPROVAL')) return 'PENDING_APPROVAL';
    if (m.contains('ACCOUNT_REJECTED')) {
      return 'Account rejected. Contact with admin.';
    }
    if (ml.contains('already registered')) return 'Email is already registered.';
    if (ml.contains('invalid login') ||
        ml.contains('invalid_credentials') ||
        ml.contains('invalid_grant')) {
      return 'Wrong email or password.';
    }
    if (ml.contains('email not confirmed') ||
        ml.contains('email_not_confirmed')) {
      return 'Please verify your email first.';
    }
    if (ml.contains('password should')) {
      return 'Password must be at least 6 characters.';
    }
    if (ml.contains('new password should be different')) {
      return 'New password must be different from your current password.';
    }
    if (ml.contains('token has expired') ||
        ml.contains('otp_expired') ||
        ml.contains('invalid token')) {
      return 'Verification code is invalid or expired. Please request a new one.';
    }
    if (ml.contains('rate limit') ||
        ml.contains('too many requests') ||
        ml.contains('for security purposes') ||
        ml.contains('over_email_send_rate_limit')) {
      return 'Too many attempts. Please wait a moment.';
    }
    if (ml.contains('pgrst116') || ml.contains('0 rows')) {
      return 'Account profile not found. Contact with admin.';
    }
    if (ml.contains('network') ||
        ml.contains('socketexception') ||
        ml.contains('failed host lookup') ||
        ml.contains('clientexception') ||
        ml.contains('connection') ||
        ml.contains('timed out') ||
        ml.contains('timeout')) {
      return 'No internet connection. Please try again.';
    }
    if (ml.contains('user not found')) {
      return 'Wrong email or password.';
    }
    if (ml.contains('invalid email') ||
        ml.contains('email address is invalid') ||
        ml.contains('email format') ||
        ml.contains('unable to validate email')) {
      return 'Invalid email address.';
    }
    if (m.length > 90) {
      return 'Login failed. Please try again.';
    }
    return m;
  }
}

final authProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<UserModel?>>(
      (ref) => AuthNotifier(ref.read(authRepoProvider), ref),
    );
