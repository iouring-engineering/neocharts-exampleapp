import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/enums/chart_indicator.dart';
import 'package:nxtchart/src/presentation/widgets/custom_stepper_field.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Settings dialogs of three indicators that differ from SMA (see
// indicator_settings_test.dart for the shared open / Done / dismiss / delete
// behaviour, checked on SMA):
//   - RSI, a sub-chart indicator: Source, Length, Smoothing Type and Smoothing
//     length, with the legend naming it by its Length -- RSI(14).
//   - MACD, a sub-chart indicator with three lengths (Fast, Slow, Signal); its
//     legend name carries the fast length only -- MACD(12).
//   - Bollinger Bands, an overlay: Length, a decimal Mult in steps of 0.1 and
//     an Offset that may go negative -- BB(20).
//   - Every dialog has an Inputs and a Style tab; Done applies, dismissing
//     abandons, and the bin deletes the indicator.
// Added indicators are persisted and outlive a test, so each test starts by
// removing its indicator and ends the same way. Pumps are fixed-length: the
// plotted indicator keeps frames coming.

final _done = find.text('Done');
final _deleteBtn = find.byKey(Key(ChartTestKeys.indicatorSettingsDeleteBtn));
final _stepper = find.byType(CustomStepperField);

Future<void> _settle(PatrolIntegrationTester $, [int ms = 600]) =>
    $.tester.pump(Duration(milliseconds: ms));

Future<void> _tap(PatrolIntegrationTester $, Finder finder) async {
  await $.tester.ensureVisible(finder.first);
  await _settle($);
  await $.tester.tap(finder.first);
  await _settle($);
}

Finder _row(ChartIndicator i) =>
    find.byKey(Key(ChartTestKeys.legendRow(i.key)));

Finder _gear(ChartIndicator i) => find.descendant(
  of: _row(i),
  matching: find.byIcon(Icons.settings_outlined),
);

// A tap on an expanded legend row folds it, so only expand a folded one.
Future<void> _expandLegend(PatrolIntegrationTester $, ChartIndicator i) async {
  if (find
      .byKey(Key(ChartTestKeys.legendToggleBtn(i.key)))
      .evaluate()
      .isEmpty) {
    await _tap($, _row(i));
  }
}

Future<void> _removeIfPresent(
  PatrolIntegrationTester $,
  ChartIndicator i,
) async {
  if (_row(i).evaluate().isEmpty) return;
  await _expandLegend($, i);
  await _tap($, find.byKey(Key(ChartTestKeys.legendDeleteBtn(i.key))));
}

Future<void> _add(
  PatrolIntegrationTester $,
  ChartIndicator i, {
  required String tabKey,
}) async {
  await openIndicatorMenu($);
  await $(Key(tabKey)).tap();
  await _settle($);
  await tapIndicatorRow($, i);
  await closeMenu($);
}

Future<void> _openFresh(
  PatrolIntegrationTester $,
  ChartIndicator i, {
  required String tabKey,
}) async {
  await openChartAndAwaitLoad($);
  await _removeIfPresent($, i);
  await _add($, i, tabKey: tabKey);
}

Future<void> _openSettings(PatrolIntegrationTester $, ChartIndicator i) async {
  await _expandLegend($, i);
  await _tap($, _gear(i));
  await waitUntilPresent($, _done);
}

Future<void> _dismiss(PatrolIntegrationTester $) async {
  await $.tester.tapAt(const Offset(10, 10));
  await _settle($);
}

// A stepper low in a tall dialog can sit under the Done button in landscape,
// where a tap at its position would press Done instead: scroll it into view.
Future<void> _plus(PatrolIntegrationTester $, int at) async {
  final button = find
      .descendant(of: _stepper.at(at), matching: find.byIcon(Icons.add))
      .first;
  await $.tester.ensureVisible(button);
  await _settle($, 300);
  await $.tester.tap(button);
  await _settle($, 400);
}

Future<void> _minus(PatrolIntegrationTester $, int at) async {
  final button = find
      .descendant(of: _stepper.at(at), matching: find.byIcon(Icons.remove))
      .first;
  await $.tester.ensureVisible(button);
  await _settle($, 300);
  await $.tester.tap(button);
  await _settle($, 400);
}

String _value(PatrolIntegrationTester $, int at) =>
    $.tester.widget<CustomStepperField>(_stepper.at(at)).controller.text;

Future<void> _finish(PatrolIntegrationTester $, ChartIndicator i) =>
    _removeIfPresent($, i);

const _panel = ChartTestKeys.indicatorTabPanel;
const _overlay = ChartTestKeys.indicatorTabOverlay;

void main() {
  ignorePlatformSemanticsChanges();

  group('RSI dialog', () {
    const rsi = ChartIndicator.rsi;

    patrolTest('is named by its length in the legend', ($) async {
      await _openFresh($, rsi, tabKey: _panel);

      expect(find.text('RSI(14)'), findsOneWidget);

      await _finish($, rsi);
    });

    patrolTest('opens with Source, Length and the smoothing inputs', ($) async {
      await _openFresh($, rsi, tabKey: _panel);

      await _openSettings($, rsi);

      expect(find.text('Source'), findsOneWidget);
      expect(find.text('Length'), findsOneWidget);
      expect(find.text('Smoothing Type'), findsOneWidget);
      expect(_done, findsOneWidget);
      expect(_deleteBtn, findsOneWidget);

      await _dismiss($);
      await _finish($, rsi);
    });

    patrolTest('has an Inputs and a Style tab', ($) async {
      await _openFresh($, rsi, tabKey: _panel);

      await _openSettings($, rsi);

      expect(find.text('Inputs'), findsOneWidget);
      expect(find.text('Style'), findsOneWidget);

      await _dismiss($);
      await _finish($, rsi);
    });

    patrolTest('the Style tab shows the colour rows', ($) async {
      await _openFresh($, rsi, tabKey: _panel);
      await _openSettings($, rsi);

      await _tap($, find.text('Style'));

      expect(find.text('Color'), findsWidgets);
      expect(find.text('Length'), findsNothing);

      await _dismiss($);
      await _finish($, rsi);
    });

    patrolTest('Done applies a longer length to the legend name', ($) async {
      await _openFresh($, rsi, tabKey: _panel);
      await _openSettings($, rsi);
      expect(_value($, 0), '14');

      await _plus($, 0);
      await _tap($, _done);

      expect(find.text('RSI(15)'), findsOneWidget);
      expect(find.text('RSI(14)'), findsNothing);

      // Put the default back before the indicator is removed.
      await _finish($, rsi);
    });

    patrolTest('dismissing without Done keeps the length', ($) async {
      await _openFresh($, rsi, tabKey: _panel);
      await _openSettings($, rsi);

      await _plus($, 0);
      await _dismiss($);

      expect(find.text('RSI(14)'), findsOneWidget);

      await _finish($, rsi);
    });

    patrolTest('the bin removes the indicator', ($) async {
      await _openFresh($, rsi, tabKey: _panel);
      await _openSettings($, rsi);

      await _tap($, _deleteBtn);

      expect(_row(rsi), findsNothing);
    });
  });

  group('MACD dialog', () {
    const macd = ChartIndicator.macd;

    patrolTest('is named by its fast length in the legend', ($) async {
      await _openFresh($, macd, tabKey: _panel);

      expect(find.text('MACD(12)'), findsOneWidget);

      await _finish($, macd);
    });

    patrolTest('opens with Fast, Slow and Signal lengths', ($) async {
      await _openFresh($, macd, tabKey: _panel);

      await _openSettings($, macd);

      expect(find.text('Fast Length'), findsOneWidget);
      expect(find.text('Slow Length'), findsOneWidget);
      expect(find.text('Signal Length'), findsOneWidget);
      expect(find.text('Source'), findsOneWidget);

      await _dismiss($);
      await _finish($, macd);
    });

    patrolTest('the lengths start at 12, 26 and 9', ($) async {
      await _openFresh($, macd, tabKey: _panel);

      await _openSettings($, macd);

      expect([_value($, 0), _value($, 1), _value($, 2)], ['12', '26', '9']);

      await _dismiss($);
      await _finish($, macd);
    });

    patrolTest('a longer fast length shows in the legend name', ($) async {
      await _openFresh($, macd, tabKey: _panel);
      await _openSettings($, macd);

      await _plus($, 0);
      await _tap($, _done);

      expect(find.text('MACD(13)'), findsOneWidget);

      await _finish($, macd);
    });

    patrolTest('the slow length is not part of the legend name', ($) async {
      await _openFresh($, macd, tabKey: _panel);
      await _openSettings($, macd);

      await _plus($, 1);
      await _tap($, _done);

      expect(find.text('MACD(12)'), findsOneWidget);

      await _finish($, macd);
    });

    patrolTest('dismissing without Done keeps every length', ($) async {
      await _openFresh($, macd, tabKey: _panel);
      await _openSettings($, macd);

      await _plus($, 0);
      await _plus($, 2);
      await _dismiss($);
      // Two edits make a taller dialog; let it finish closing and the legend
      // rebuild before reading the name.
      await _settle($, 1500);

      expect(find.text('MACD(13)'), findsNothing);
      expect(find.text('MACD(12)'), findsOneWidget);

      await _finish($, macd);
    });
  });

  group('Bollinger Bands dialog', () {
    const bb = ChartIndicator.bb;

    patrolTest('is named by its length in the legend', ($) async {
      await _openFresh($, bb, tabKey: _overlay);

      expect(find.text('BB(20)'), findsOneWidget);

      await _finish($, bb);
    });

    patrolTest('opens with Length, Mult and Offset', ($) async {
      await _openFresh($, bb, tabKey: _overlay);

      await _openSettings($, bb);

      expect(find.text('Length'), findsOneWidget);
      expect(find.text('Mult'), findsOneWidget);
      expect(find.text('Offset'), findsOneWidget);

      await _dismiss($);
      await _finish($, bb);
    });

    patrolTest('a longer length shows in the legend name', ($) async {
      await _openFresh($, bb, tabKey: _overlay);
      await _openSettings($, bb);

      await _plus($, 0);
      await _tap($, _done);

      expect(find.text('BB(21)'), findsOneWidget);

      await _finish($, bb);
    });

    patrolTest('Mult steps by a tenth', ($) async {
      await _openFresh($, bb, tabKey: _overlay);
      await _openSettings($, bb);
      final before = double.parse(_value($, 1));

      await _plus($, 1);

      expect(double.parse(_value($, 1)), closeTo(before + 0.1, 0.001));

      await _dismiss($);
      await _finish($, bb);
    });

    patrolTest('Mult cannot go below a tenth', ($) async {
      await _openFresh($, bb, tabKey: _overlay);
      await _openSettings($, bb);

      for (var n = 0; n < 40; n++) {
        await _minus($, 1);
      }

      expect(double.parse(_value($, 1)), closeTo(0.1, 0.001));

      await _dismiss($);
      await _finish($, bb);
    });

    patrolTest('Offset can go negative', ($) async {
      await _openFresh($, bb, tabKey: _overlay);
      await _openSettings($, bb);
      expect(_value($, 2), '0');

      await _minus($, 2);

      expect(_value($, 2), '-1');

      await _dismiss($);
      await _finish($, bb);
    });

    patrolTest('the Style tab shows the band colour rows', ($) async {
      await _openFresh($, bb, tabKey: _overlay);
      await _openSettings($, bb);

      await _tap($, find.text('Style'));

      expect(find.text('Upper'), findsWidgets);
      expect(find.text('Lower'), findsWidgets);
      expect(find.text('Length'), findsNothing);

      await _dismiss($);
      await _finish($, bb);
    });

    patrolTest('the bin removes the indicator', ($) async {
      await _openFresh($, bb, tabKey: _overlay);
      await _openSettings($, bb);

      await _tap($, _deleteBtn);

      expect(_row(bb), findsNothing);
    });
  });
}
