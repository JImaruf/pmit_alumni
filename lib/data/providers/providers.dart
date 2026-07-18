import 'dart:async';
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

// ── Admin: Pending search (server-side ilike) ─────────────────────

final pendingSearchProvider =
    FutureProvider.autoDispose.family<List<UserModel>, String>((ref, query) {
  return ref.read(userRepoProvider).fetchPendingUsersSearch(query);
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
  }) =>
      AdminUsersPaginatedState(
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
  }) =>
      FeedPaginatedState(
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

  FeedNotifier(this._repo, this._myUid)
      : super(const FeedPaginatedState()) {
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

final feedProvider = StateNotifierProvider.family<FeedNotifier,
    FeedPaginatedState, String>(
  (ref, myUid) => FeedNotifier(ref.read(postRepoProvider), myUid),
);

final adminFeedProvider = StateNotifierProvider.family<FeedNotifier,
    FeedPaginatedState, String>(
  (ref, myUid) => FeedNotifier(ref.read(postRepoProvider), myUid),
);

// ── Alumni List FutureProvider (For Companies/Dashboard) ──────────

final alumniListProvider = FutureProvider.family<List<UserModel>, String>((ref, excludeId) async {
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
