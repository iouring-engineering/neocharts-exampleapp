import 'dart:convert';
import 'dart:math';

import 'package:nxtchart/interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The demo's saved scripts, kept in SharedPreferences. When nothing is
/// stored yet it seeds the web example's 3 samples. No save limit: the
/// mobile SDK never saves.
class ScriptsStore {
  /// The same key the web example uses in localStorage.
  static const storageKey = 'neocharts.example.scripts';

  final _random = Random();

  Future<List<SavedScript>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw != null) {
      try {
        return [
          for (final json in jsonDecode(raw) as List)
            SavedScript.fromMap(json as Map<String, dynamic>),
        ];
      } on FormatException {
        // Corrupt storage: start again from the seed.
      }
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final seeded = [
      for (final (name, source) in _samples)
        SavedScript(id: _newId(), name: name, source: source, updatedAt: now),
    ];
    await _write(seeded);

    return seeded;
  }

  Future<SavedScript> save(SavedScript script) async {
    final saved = SavedScript(
      id: script.id ?? _newId(),
      name: script.name,
      source: script.source,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    final scripts = await load();
    await _write([
      for (final existing in scripts)
        if (existing.id != saved.id) existing,
      saved,
    ]);

    return saved;
  }

  Future<void> delete(String scriptId) async {
    final scripts = await load();
    await _write([
      for (final script in scripts)
        if (script.id != scriptId) script,
    ]);
  }

  Future<void> _write(List<SavedScript> scripts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      storageKey,
      jsonEncode([for (final script in scripts) script.toJson()]),
    );
  }

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${_random.nextInt(1 << 32).toRadixString(36)}';
}

/// The web example's samples (`example_web/src/neoChartsHost.ts`).
const _samples = [
  ('MA Cross', _maCross),
  ('RSI Bands', _rsiBands),
  ('MACD Histogram', _macdHistogram),
];

const _maCross = r'''//@version=6
indicator("MA Cross", overlay = true)
fastLength = input.int(9, "Fast", minval = 1)
slowLength = input.int(21, "Slow", minval = 1)
fast = ta.sma(close, fastLength)
slow = ta.sma(close, slowLength)
plot(fast, "Fast", color = color.blue)
plot(slow, "Slow", color = color.orange)
plotshape(ta.crossover(fast, slow), "Cross", shape.triangleup, location.belowbar, color.green)
''';

const _rsiBands = r'''//@version=6
indicator("RSI Bands", overlay = false, precision = 2)
len = input.int(14, "Length", minval = 1)
src = input.source(close, "Source")
r = ta.rsi(src, len)
plot(r, "RSI", color = color.purple)
h70 = hline(70, "Upper", color = color.red)
h30 = hline(30, "Lower", color = color.green)
fill(h70, h30, #9C27B01A, "Band")
''';

const _macdHistogram = r'''//@version=6
indicator("MACD Histogram", "MACD", overlay = false)
fast = input.int(12, "Fast", minval = 1)
slow = input.int(26, "Slow", minval = 1)
signalLength = input.int(9, "Signal", minval = 1)
[macdLine, signalLine, hist] = ta.macd(close, fast, slow, signalLength)
histColor = hist >= 0 ? (hist > hist[1] ? #26A69A : #B2DFDB) : (hist < hist[1] ? #FF5252 : #FFCDD2)
plot(hist, "Histogram", color = histColor, style = plot.style_columns)
plot(macdLine, "MACD", color = #2962FF)
plot(signalLine, "Signal", color = #FF6D00)
hline(0, "Zero", color = #787B86)
''';
