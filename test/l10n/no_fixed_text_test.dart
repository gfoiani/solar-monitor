import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Names and units, the same in every language.
const _allowed = {'SolarEdge', 'FoxESS', 'Solar Monitor', 'kWh', 'kW', '/kWh', '(kWh)', 'kg'};

/// Codes that nobody reads on screen.
const _codes = {
  'lib/shared/format.dart': {'en', 'en_GB', 'LLLL', 'LLLLL', 'HH:mm'},
  'lib/shared/reading_notices.dart': {'hour', 'day', 'month'},
};

final _comment = RegExp(r'^\s*//.*$', multiLine: true);
final _directive = RegExp(r'^(import|export|part) .*$', multiLine: true);
final _literal = RegExp(r"'((?:\\.|[^'\\\n])*)'");
final _inserted = RegExp(r'\$\{[^}]*\}|\$\w+|\\.');
final _word = RegExp(r'\p{L}{2,}', unicode: true);

Iterable<File> _screens() sync* {
  yield File('lib/app.dart');
  for (final folder in ['lib/features', 'lib/shared']) {
    yield* Directory(folder).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
  }
}

void main() {
  test('every text on screen comes from the translations', () {
    final found = [
      for (final file in _screens())
        for (final match in _literal.allMatches(
          file.readAsStringSync().replaceAll(_comment, '').replaceAll(_directive, ''),
        ))
          if (!(_codes[file.path]?.contains(match[1]) ?? false) &&
              !_allowed.contains(match[1]!.replaceAll(_inserted, '').trim()) &&
              _word.hasMatch(match[1]!.replaceAll(_inserted, '')))
            '${file.path}: ${match[1]}',
    ];
    expect(found, isEmpty);
  });

  test('no screen shows an exception as it is', () {
    final raw = RegExp(r"Text\('\$(e|error)'\)|'\$(e|error)\b|\.toString\(\)");
    expect([
      for (final file in _screens())
        if (raw.hasMatch(file.readAsStringSync())) file.path,
    ], isEmpty);
  });
}
