import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_constants.dart';

final supabase = Supabase.instance.client;

class RollIdUtils {
  RollIdUtils._();
  static ParsedRollId? parse(String r) {
    if (r.length < 6) return null;
    final s = Repository.sessions[r[2]];
    if (s == null) return null;
    return ParsedRollId(
      year: '20${r.substring(0, 2)}',
      session: s,
      serial: r.substring(3),
    );
  }
}

class ParsedRollId {
  final String year, session, serial;
  const ParsedRollId({
    required this.year,
    required this.session,
    required this.serial,
  });
  String get display => '$session $year · Roll: $serial';
}
