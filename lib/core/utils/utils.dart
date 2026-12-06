import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_constants.dart';
import '../helper/pmit_batch_helper.dart';

final supabase = Supabase.instance.client;

class RollIdUtils {
  RollIdUtils._();
  static ParsedRollId? parse(String r) {
    final trimmed = r.trim();
    if (trimmed.length < 6) return null;
    final yy = int.tryParse(trimmed.substring(0, 2));
    final sessionCode = int.tryParse(trimmed[2]);
    final s = Repository.sessions[trimmed[2]];
    if (yy == null || sessionCode == null || s == null) return null;

    final fullYear = 2000 + yy;
    final batchNum =
        ((fullYear - PmitBatchHelper.startingYear) *
            PmitBatchHelper.batchesPerYear) +
        sessionCode;
    final String? batch =
        (batchNum >= 1 && batchNum <= PmitBatchHelper.latestBatch)
        ? 'PMIT-$batchNum'
        : null;

    return ParsedRollId(
      year: '$fullYear',
      session: s,
      serial: trimmed.substring(3),
      batch: batch,
    );
  }
}

class ParsedRollId {
  final String year, session, serial;
  final String? batch;
  const ParsedRollId({
    required this.year,
    required this.session,
    required this.serial,
    this.batch,
  });
  String get display => batch != null
      ? '$session $year · $batch · Roll: $serial'
      : '$session $year · Roll: $serial';
}
