/// Turns text read from a photo (a course list, registration slip or
/// timetable) into courses. Pure Dart, no Flutter, easy to test.
///
/// How it works:
///  1. Each line is searched for a course code: 2–5 capital letters and
///     3–4 digits, e.g. "ACS 114", "MAT-121", "ICS112". Common OCR slips in
///     the digits (O for 0, I or l for 1) are corrected.
///  2. The rest of the line becomes the course name, after removing times,
///     day names, credit numbers and separators.
///  3. A lecturer is taken from a title such as "Dr.", "Prof.", "Mr.", "Ms."
///     and everything after it on the line.
///  4. If the name is empty, the next line is used when it has no code of
///     its own (lists often put the name under the code).
///  5. The same code twice is kept once.
class ParsedCourse {
  const ParsedCourse({
    required this.code,
    this.name = '',
    this.lecturer = '',
    this.creditHours,
  });

  /// Normalised as "ACS 114".
  final String code;
  final String name;
  final String lecturer;
  final int? creditHours;
}

final _codeRe = RegExp(r'\b([A-Z]{2,5})\s?[-–]?\s?([0-9OIl]{3,4})([A-Z]?)\b');

/// Words that look like codes but are not courses ("ROOM 101").
const _notCourses = {
  'ROOM',
  'LAB',
  'HALL',
  'BLOCK',
  'TEL',
  'YEAR',
  'SEM',
  'PAGE',
  'NO',
  'TIME',
  'DATE',
  'UNIT',
  'BOX',
  'FLOOR',
  'GATE',
  'CODE',
  'REG',
  'ADM',
  'ID',
};

final _titleRe = RegExp(
  r'\b(Dr|Prof|Mr|Mrs|Ms|Miss|Eng)\b\.?\s',
  caseSensitive: false,
);
final _timeRe = RegExp(
  r'\b\d{1,2}[:.]\d{2}\s*(am|pm)?(\s*[-–]\s*\d{1,2}[:.]\d{2}\s*(am|pm)?)?',
  caseSensitive: false,
);
final _dayRe = RegExp(
  r'\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|tues|wed|thu|thur|thurs|fri|sat|sun)\b',
  caseSensitive: false,
);

String _fixDigits(String s) =>
    s.replaceAll('O', '0').replaceAll('I', '1').replaceAll('l', '1');

/// Finds a course code in [line]; returns (code, start, end) or null.
(String, int, int)? _findCode(String line) {
  for (final m in _codeRe.allMatches(line)) {
    final letters = m.group(1)!;
    final rawDigits = m.group(2)!;
    if (_notCourses.contains(letters)) continue;
    if (!RegExp(r'\d').hasMatch(rawDigits)) continue;
    return ('$letters ${_fixDigits(rawDigits)}${m.group(3)!}', m.start, m.end);
  }
  return null;
}

String _clean(String s) {
  var t = s
      .replaceAll(_timeRe, ' ')
      .replaceAll(_dayRe, ' ')
      .replaceAll(RegExp(r'[|•·:;_]+'), ' ')
      .replaceAll(RegExp(r'^\s*[-–.,)]+'), ' ')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();
  t = t.replaceAll(RegExp(r'[-–.,(]+$'), '').trim();
  return t;
}

List<ParsedCourse> parseCourses(String text) {
  final lines = text
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  final byCode = <String, ParsedCourse>{};

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final found = _findCode(line);
    if (found == null) continue;
    final (code, start, end) = found;

    var rest = '${line.substring(0, start)} ${line.substring(end)}';

    // A lone number 1–6 is usually the credit hours.
    int? credits;
    final creditMatch = RegExp(
      r'(?:^|\s)([1-6])(?:\s*(?:cr|credits?|ch|hrs?))?\s*$',
      caseSensitive: false,
    ).firstMatch(rest.trim());
    if (creditMatch != null) {
      credits = int.parse(creditMatch.group(1)!);
      rest = rest.trim().substring(0, creditMatch.start);
    }

    // Lecturer: "Dr. Joshua Okemwa" to the end of the line.
    var lecturer = '';
    final title = _titleRe.firstMatch(rest);
    if (title != null) {
      lecturer = _clean(rest.substring(title.start));
      rest = rest.substring(0, title.start);
    }

    var name = _clean(rest);
    // Drop leftover short noise like "A12" or "B4" (rooms).
    name = name
        .split(' ')
        .where((w) => !RegExp(r'^[A-Z]{0,3}\d+[A-Z]?$').hasMatch(w))
        .join(' ')
        .trim();

    if (name.isEmpty &&
        i + 1 < lines.length &&
        _findCode(lines[i + 1]) == null) {
      final next = _clean(lines[i + 1]);
      if (RegExp(r'[A-Za-z]{3}').hasMatch(next)) {
        name = next;
        i++;
      }
    }

    final existing = byCode[code];
    if (existing == null || (existing.name.isEmpty && name.isNotEmpty)) {
      byCode[code] = ParsedCourse(
        code: code,
        name: name,
        lecturer: lecturer.isNotEmpty ? lecturer : (existing?.lecturer ?? ''),
        creditHours: credits ?? existing?.creditHours,
      );
    }
  }
  return byCode.values.toList();
}

/// Picks a course icon key from the name.
String guessCourseIcon(String name) {
  final n = name.toLowerCase();
  bool any(List<String> w) => w.any(n.contains);
  if (any([
    'calculus',
    'math',
    'algebra',
    'statistic',
    'probability',
    'discrete',
  ])) {
    return 'math';
  }
  if (any([
    'program',
    'computer',
    'software',
    'data',
    'network',
    'web',
    'object',
    'system',
  ])) {
    return 'code';
  }
  if (any(['communication', 'english', 'writing', 'language', 'literature'])) {
    return 'chat';
  }
  if (any(['physics', 'chemistry', 'biology', 'science', 'lab'])) {
    return 'science';
  }
  if (any(['economics', 'account', 'finance', 'business'])) return 'chart';
  if (any(['design', 'art', 'graphic'])) return 'design';
  return 'book';
}
