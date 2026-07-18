class PostModel {
  final String id;
  final String authorId;
  final String authorName;
  final String authorBatch;
  final String? authorAvatarUrl;
  final int authorColorIndex;
  final String? content;
  final String? imageUrl;
  final int likeCount;
  final int commentCount;
  final bool isLikedByMe;       // set at query time
  final DateTime createdAt;

  const PostModel({
    required this.id, required this.authorId,
    required this.authorName, required this.authorBatch,
    this.authorAvatarUrl, this.authorColorIndex = 3,
    this.content, this.imageUrl,
    this.likeCount = 0, this.commentCount = 0,
    this.isLikedByMe = false, required this.createdAt,
  });

  PostModel copyWith({
    String? id,
    String? authorId,
    String? authorName,
    String? authorBatch,
    String? authorAvatarUrl,
    int? authorColorIndex,
    String? content,
    String? imageUrl,
    int? likeCount,
    int? commentCount,
    bool? isLikedByMe,
    DateTime? createdAt,
  }) {
    return PostModel(
      id: id ?? this.id,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      authorBatch: authorBatch ?? this.authorBatch,
      authorAvatarUrl: authorAvatarUrl ?? this.authorAvatarUrl,
      authorColorIndex: authorColorIndex ?? this.authorColorIndex,
      content: content ?? this.content,
      imageUrl: imageUrl ?? this.imageUrl,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLikedByMe: isLikedByMe ?? this.isLikedByMe,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory PostModel.fromMap(Map<String, dynamic> m, {bool liked = false}) => PostModel(
    id:                m['id']               as String,
    authorId:          m['author_id']        as String,
    authorName:        (m['author_name']     as String?) ?? 'Unknown',
    authorBatch:       (m['author_batch']    as String?) ?? '',
    authorAvatarUrl:   m['author_avatar_url'] as String?,
    authorColorIndex:  (m['author_color_index'] as int?) ?? 3,
    content:           m['content']          as String?,
    imageUrl:          m['image_url']        as String?,
    likeCount:         (m['like_count']      as int?) ?? 0,
    commentCount:      (m['comment_count']   as int?) ?? 0,
    isLikedByMe:       liked,
    createdAt:         DateTime.parse(m['created_at'] as String),
  );
}

class CommentModel {
  final String id;
  final String postId;
  final String authorId;
  final String authorName;
  final String authorBatch;
  final String? authorAvatarUrl;
  final int authorColorIndex;
  final String content;
  final DateTime createdAt;

  const CommentModel({
    required this.id, required this.postId,
    required this.authorId, required this.authorName,
    required this.authorBatch, this.authorAvatarUrl,
    this.authorColorIndex = 3,
    required this.content, required this.createdAt,
  });

  factory CommentModel.fromMap(Map<String, dynamic> m) => CommentModel(
    id:               m['id']               as String,
    postId:           m['post_id']          as String,
    authorId:         m['author_id']        as String,
    authorName:       (m['author_name']     as String?) ?? 'Unknown',
    authorBatch:      (m['author_batch']    as String?) ?? '',
    authorAvatarUrl:  m['author_avatar_url'] as String?,
    authorColorIndex: (m['author_color_index'] as int?) ?? 3,
    content:          m['content']          as String,
    createdAt:        DateTime.parse(m['created_at'] as String),
  );
}
