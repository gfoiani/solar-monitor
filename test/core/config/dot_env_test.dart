import 'package:flutter_test/flutter_test.dart';
import 'package:solar_monitor/core/config/dot_env.dart';

void main() {
  test('reads values and skips comments and blank lines', () {
    final env = parseDotEnv('# note\n\nA=1\n B = two \nbroken line\n');

    expect(env, {'A': '1', 'B': 'two'});
  });

  test('keeps special characters that passwords often contain', () {
    final env = parseDotEnv(r'P=a#b$c=d"e');

    expect(env['P'], r'a#b$c=d"e');
  });

  test('strips one pair of matching quotes', () {
    final env = parseDotEnv('A="x y"\nB=\'z\'\nC="\n');

    expect(env, {'A': 'x y', 'B': 'z', 'C': '"'});
  });
}
