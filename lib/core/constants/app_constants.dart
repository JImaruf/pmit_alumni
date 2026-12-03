class Repository {
  Repository._();
  // Tables
  static const String profiles = 'profiles';
  static const String posts = 'posts';
  static const String likes = 'post_likes';
  static const String comments = 'post_comments';
  static const String chats = 'chats';
  static const String messages = 'messages';
  static const String batchGroups = 'batch_groups';
  static const String batchGroupMessages = 'batch_group_messages';
  static const String batchGroupReads = 'batch_group_reads';

  // Storage buckets
  static const String avatarsBucket = 'avatars';
  static const String postImagesBucket = 'post-images';
  static const String chatImagesBucket = 'chat-images';

  // App data
  // static const List<String> batches = [
  //   'PMIT-34',
  //   'PMIT-33',
  //   'PMIT-32',
  //   'PMIT-31',
  //   'PMIT-30',
  //   'PMIT-29',
  //   'PMIT-28',
  //   'PMIT-27',
  // ];
  static const Map<String, String> sessions = {
    '1': 'Spring',
    '2': 'Summer',
    '3': 'Fall',
  };
}
