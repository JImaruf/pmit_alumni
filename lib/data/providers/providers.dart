import 'dart:async';
import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pmit_alumni/core/services/session_service.dart';
import 'package:pmit_alumni/core/utils/toast_utils.dart';
import 'package:pmit_alumni/data/models/message_model.dart';
import 'package:pmit_alumni/data/models/post_model.dart';
import 'package:pmit_alumni/data/models/user_model.dart';
import 'package:pmit_alumni/data/repositories/auth_repository.dart';
import 'package:pmit_alumni/data/repositories/chat_repository.dart';
import 'package:pmit_alumni/data/repositories/post_repository.dart';
import 'package:pmit_alumni/data/repositories/user_repository.dart';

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

// ── Batch Group Messaging Providers ───────────────────────────────

final batchGroupStreamProvider = StreamProvider.family<BatchGroup?, String>(
  (ref, batch) => ref.read(chatRepoProvider).streamBatchGroup(batch),
);

final ensuredBatchGroupProvider = FutureProvider.family<
    BatchGroup?,
    ({String uid, String batch})>((ref, key) {
  return ref.read(chatRepoProvider).ensureMyBatchGroup(key.batch);
});

final batchGroupMessagesStreamProvider =
    StreamProvider.family<List<BatchGroupMessage>, String>(
  (ref, groupId) =>
      ref.read(chatRepoProvider).streamLatestBatchMessages(groupId),
);

final batchGroupLastReadProvider = StreamProvider.family<
    DateTime?,
    ({String groupId, String userId})>((ref, arg) {
  return ref
      .read(chatRepoProvider)
      .streamBatchGroupLastRead(arg.groupId, arg.userId);
});

final batchGroupUnreadCountProvider = FutureProvider.family<
    int,
    ({
      String groupId,
      String userId,
      DateTime? lastMessageAt,
      String? lastSenderId,
    })>((ref, arg) async {
  if (arg.lastMessageAt == null) return 0;

  final lastReadAsync = ref.watch(
    batchGroupLastReadProvider((groupId: arg.groupId, userId: arg.userId)),
  );
  final DateTime? lastReadAt = lastReadAsync.hasValue
      ? lastReadAsync.value
      : await ref.watch(
          batchGroupLastReadProvider((
            groupId: arg.groupId,
            userId: arg.userId,
          )).future,
        );

  if (lastReadAt != null && !arg.lastMessageAt!.isAfter(lastReadAt)) {
    return 0;
  }

  return ref.read(chatRepoProvider).fetchBatchGroupUnreadCount(
        groupId: arg.groupId,
        myUid: arg.userId,
        lastReadAt: lastReadAt,
      );
});

final batchMembersProvider = FutureProvider.family<List<UserModel>, String>(
  (ref, batch) => ref.read(chatRepoProvider).fetchBatchMembers(batch),
);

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
    state = AdminUsersPaginatedState(isLoading: true, query: state.query);
    await _load(page: 0, query: state.query);
  }

  void search(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      state = AdminUsersPaginatedState(isLoading: true, query: query);
      _load(page: 0, query: query);
    });
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true);
    final nextPage = state.currentPage + 1;
    try {
      final items = await _repo.fetchAllGeneralUsersPaged(
        page: nextPage,
        pageSize: _pageSize,
        query: state.query.isEmpty ? null : state.query,
      );
      state = state.copyWith(
        items: [...state.items, ...items],
        hasMore: items.length == _pageSize,
        isLoadingMore: false,
        currentPage: nextPage,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  /// Removes a user from the local list immediately after deletion.
  void removeUser(String id) {
    print("lskdjflksa");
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
      state = AdminUsersPaginatedState(
        items: items,
        hasMore: items.length == _pageSize,
        isLoading: false,
        currentPage: page,
        query: query,
      );
    } catch (e) {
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
    state = FeedPaginatedState(isLoading: true, query: state.query);
    await _load(page: 0, query: state.query);
  }

  void search(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      state = FeedPaginatedState(isLoading: true, query: query);
      _load(page: 0, query: query);
    });
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true);
    final nextPage = state.currentPage + 1;
    try {
      final items = await _repo.fetchPostsPaged(
        myUid: _myUid,
        page: nextPage,
        pageSize: _pageSize,
        query: state.query.isEmpty ? null : state.query,
      );
      state = state.copyWith(
        items: [...state.items, ...items],
        hasMore: items.length == _pageSize,
        isLoadingMore: false,
        currentPage: nextPage,
      );
    } catch (_) {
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
      state = FeedPaginatedState(
        items: items,
        hasMore: items.length == _pageSize,
        isLoading: false,
        currentPage: page,
        query: query,
      );
    } catch (e) {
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
      if (errMsg != 'PENDING_APPROVAL') AppToast.error(errMsg);
      return errMsg;
    } catch (e) {
      state = const AsyncValue.data(null);
      final raw = e.toString().replaceFirst('Exception: ', '');
      final errMsg = _parse(raw);
      if (errMsg != 'PENDING_APPROVAL') AppToast.error(errMsg);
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

  String _parse(String m) {
    if (m.contains('PENDING_APPROVAL')) return 'PENDING_APPROVAL';
    if (m.contains('ACCOUNT_REJECTED')) {
      return 'Your account has been rejected by the admin.';
    }
    if (m.contains('already registered')) return 'Email is already registered.';
    if (m.contains('Invalid login')) return 'Incorrect email or password.';
    if (m.contains('invalid_credentials')) {
      return 'Incorrect email or password.';
    }
    if (m.contains('Email not confirmed')) {
      return 'Please confirm your email first.';
    }
    if (m.contains('Password should')) {
      return 'Password must be at least 6 characters.';
    }
    if (m.contains('network')) {
      return 'Network error. Please check your connection.';
    }
    if (m.contains('user not found') || m.contains('User not found')) {
      return 'No account found with this email.';
    }
    if (m.toLowerCase().contains('invalid email') ||
        m.toLowerCase().contains('email address is invalid') ||
        m.toLowerCase().contains('email format')) {
      return 'Invalid email address.';
    }
    return m;
  }
}

final authProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<UserModel?>>(
      (ref) => AuthNotifier(ref.read(authRepoProvider), ref),
    );
