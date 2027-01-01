/// Parses simple `KEY=VALUE` lines.
///
/// Values are taken literally, with no `$` expansion and no inline comments, because
/// passwords often contain `$` and `#`.
Map<String, String> parseDotEnv(String content) => Map.unmodifiable({
      for (final line in content.split('\n').map((l) => l.trim()))
        if (line.isNotEmpty && !line.startsWith('#') && line.indexOf('=') > 0)
          line.substring(0, line.indexOf('=')).trim(): _unquote(line.substring(line.indexOf('=') + 1).trim()),
    });

String _unquote(String value) {
  if (value.length < 2) return value;
  final first = value[0];
  final isQuoted = (first == '"' || first == "'") && value.endsWith(first);
  return isQuoted ? value.substring(1, value.length - 1) : value;
}
