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
}
