class PmitBatchHelper {
  /// PMIT-1 started in 2014 Spring.
  /// There are 3 batches every year:
  /// Spring, Summer, Fall.
  static const int startingYear = 2014;
  static const int batchesPerYear = 3;

  /// Returns the latest PMIT batch number based on the current year.
  static int get latestBatch {
    final currentYear = DateTime.now().year;

    return ((currentYear - startingYear) * batchesPerYear) + 3;
  }

  /// Returns all batches from the latest batch down to PMIT-1.
  static List<String> get batches {
    return List.generate(latestBatch, (index) => 'PMIT-${latestBatch - index}');
  }

  /// Formats a stored batch string (e.g. 'PMIT-34') as a friendly group name ('Batch 34').
  static String formatGroupName(String batch) {
    final trimmed = batch.trim();
    if (trimmed.isEmpty) return 'Batch Group';

    final pmitMatch = RegExp(r'^PMIT-(\d+)$', caseSensitive: false).firstMatch(trimmed);
    if (pmitMatch != null) {
      return 'Batch ${pmitMatch.group(1)}';
    }

    if (RegExp(r'^Batch\s+', caseSensitive: false).hasMatch(trimmed)) {
      return trimmed;
    }

    if (RegExp(r'^\d+$').hasMatch(trimmed)) {
      return 'Batch $trimmed';
    }

    return 'Batch $trimmed';
  }

  /// Extracts a short label (e.g. '34') for group avatars.
  static String shortLabel(String batch) {
    final match = RegExp(r'(\d+)$').firstMatch(batch.trim());
    if (match != null) return match.group(1)!;
    final trimmed = batch.trim();
    return trimmed.length <= 3 ? trimmed.toUpperCase() : trimmed.substring(0, 2).toUpperCase();
  }
}
