import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/enums/chart_type.dart';
import 'package:nxtchart/src/presentation/blocs/chart_bloc.dart';
import 'package:nxtchart/src/presentation/widgets/custom_stepper_field.dart';
import 'package:nxtchart/src/presentation/widgets/custom_switch.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// The settings of the four transform chart types -- Renko, Line Break, Kagi
// and Point & Figure:
//   - Picking one of them puts a label on the chart's top-left info tile,
//     such as "Renko [ATR(14), 1]" or "Line Break [3-line]", built from the
//     type's current settings. Tapping the tile opens that type's settings
//     dialog: a "Use ATR" switch, an ATR period (or the manual size while
//     ATR is off), Restore Default and Done; the X closes it unapplied.
//   - Done applies the values to the chart bloc and the tile label follows.
//   - The settings are persisted, so every test starts and ends by putting
//     the chart back on Candle with every type's default settings.
// Pumps are fixed-length: the live chart keeps frames coming.

final _symbolTitle = find.byKey(Key(ChartTestKeys.chartTitleSymbolBtn));
final _stepper = find.byType(CustomStepperField);
final _done = find.text('Done');
final _restore = find.text('Restore Default');
final _close = find.byIcon(Icons.close);

ChartBloc _bloc(PatrolIntegrationTester $) =>
    $.tester.element(_symbolTitle).read<ChartBloc>();

ChartState _state(PatrolIntegrationTester $) => _bloc($).state;

Future<void> _settle(PatrolIntegrationTester $, [int ms = 700]) =>
    $.tester.pump(Duration(milliseconds: ms));

// Back to Candle and every setting at its default.
Future<void> _reset(PatrolIntegrationTester $) async {
  _bloc($)
    ..add(const OnChartTypeChanged(type: ChartType.candle))
    ..add(const UpdateRenkoBrickSize(brickSize: 1))
    ..add(const UpdateRenkoAtrBrickSize(atrPeriod: 14))
    ..add(const UpdateLineBreakLineCount(lineCount: 3))
    ..add(const UpdateKagiReversalAmount(reversalAmount: 1))
    ..add(const UpdateKagiAtrReversalAmount(atrPeriod: 14))
    ..add(
      const UpdatePointFigureSettings(
        useAtr: true,
        atrPeriod: 14,
        boxSize: 1,
        reversal: 3,
      ),
    );
  await _settle($, 1200);
}

Future<void> _openChart(PatrolIntegrationTester $) async {
  await openChartAndAwaitLoad($);
  await _reset($);
}

Future<void> _pickType(PatrolIntegrationTester $, ChartType type) async {
  await openChartTypeMenu($);
  await tapChartTypeRow($, type.name);
  await _settle($, 1000);
  if (find.byKey(Key(ChartTestKeys.menuRailChartTypes)).evaluate().isNotEmpty) {
    await closeMenu($);
  }
  await _settle($);
}

// The info tile's text for [type], e.g. "...· Renko [ATR(14), 25.32]" (in
// ATR mode the number is the brick size the ATR works out, not a setting).
Finder _tile(ChartType type) => find.textContaining('${type.label} [');

String _tileText(PatrolIntegrationTester $, ChartType type) =>
    $.tester.widget<Text>(_tile(type).first).data!;

Future<void> _openSettings(PatrolIntegrationTester $, ChartType type) async {
  await $.tester.tap(_tile(type).first);
  await waitUntilPresent($, _done);
  await _settle($);
}

Future<void> _tapPlus(PatrolIntegrationTester $, {int at = 0}) async {
  await $.tester.tap(
    find
        .descendant(of: _stepper.at(at), matching: find.byIcon(Icons.add))
        .first,
  );
  await _settle($, 400);
}

Future<void> _tapDone(PatrolIntegrationTester $) async {
  await $.tester.tap(_done);
  await _settle($);
}

Future<void> _toggleAtr(PatrolIntegrationTester $) async {
  await $.tester.tap(find.byType(CustomSwitch).first);
  await _settle($, 500);
}

Future<void> _finish(PatrolIntegrationTester $) => _reset($);

void main() {
  ignorePlatformSemanticsChanges();

  group('Chart type settings — info tile', () {
    patrolTest('Candle shows no settings tile', ($) async {
      await _openChart($);

      for (final type in [
        ChartType.renko,
        ChartType.lineBreak,
        ChartType.kagi,
        ChartType.pointFigure,
      ]) {
        expect(_tile(type), findsNothing);
      }
    });

    patrolTest('Renko labels the tile with its method and brick size', (
      $,
    ) async {
      await _openChart($);

      await _pickType($, ChartType.renko);

      expect(
        _tileText($, ChartType.renko),
        matches(RegExp(r'Renko \[ATR\(14\), [\d.]+\]$')),
      );

      await _finish($);
    });

    patrolTest('Line Break labels the tile with its line count', ($) async {
      await _openChart($);

      await _pickType($, ChartType.lineBreak);

      expect(
        _tileText($, ChartType.lineBreak),
        endsWith('Line Break [3-line]'),
      );

      await _finish($);
    });

    patrolTest('Kagi labels the tile with its method and reversal', ($) async {
      await _openChart($);

      await _pickType($, ChartType.kagi);

      expect(
        _tileText($, ChartType.kagi),
        matches(RegExp(r'Kagi \[ATR\(14\), [\d.]+\]$')),
      );

      await _finish($);
    });

    patrolTest('Point & Figure labels the tile with method, box and reversal', (
      $,
    ) async {
      await _openChart($);

      await _pickType($, ChartType.pointFigure);

      expect(
        _tileText($, ChartType.pointFigure),
        matches(RegExp(r'Point & Figure \[ATR\(14\), [\d.]+, 3\]$')),
      );

      await _finish($);
    });

    patrolTest('going back to Candle removes the tile', ($) async {
      await _openChart($);
      await _pickType($, ChartType.renko);
      expect(_tile(ChartType.renko), findsOneWidget);

      await _pickType($, ChartType.candle);

      expect(_tile(ChartType.renko), findsNothing);
    });
  });

  group('Chart type settings — Renko', () {
    patrolTest('tapping the tile opens the brick size dialog', ($) async {
      await _openChart($);
      await _pickType($, ChartType.renko);

      await _openSettings($, ChartType.renko);

      expect(find.text('Brick Size'), findsOneWidget);
      expect(find.text('Use ATR'), findsOneWidget);
      expect(find.text('ATR Period'), findsOneWidget);
      expect(_restore, findsOneWidget);
      expect(_done, findsOneWidget);

      await _tapDone($);
      await _finish($);
    });

    patrolTest('Done applies a longer ATR period to the chart and tile', (
      $,
    ) async {
      await _openChart($);
      await _pickType($, ChartType.renko);
      await _openSettings($, ChartType.renko);

      await _tapPlus($);
      await _tapDone($);

      expect(_state($).renkoAtrPeriod, 15);
      expect(
        _tileText($, ChartType.renko),
        matches(RegExp(r'Renko \[ATR\(15\), [\d.]+\]$')),
      );
      expect(_done, findsNothing);

      await _finish($);
    });

    patrolTest('turning ATR off swaps the period for the brick size', (
      $,
    ) async {
      await _openChart($);
      await _pickType($, ChartType.renko);
      await _openSettings($, ChartType.renko);

      await _toggleAtr($);

      expect(find.text('ATR Period'), findsNothing);
      // The dialog title and the counter row both read "Brick Size".
      expect(find.text('Brick Size'), findsNWidgets(2));

      await _tapDone($);
      await _finish($);
    });

    patrolTest('applying with ATR off labels the tile Traditional', ($) async {
      await _openChart($);
      await _pickType($, ChartType.renko);
      await _openSettings($, ChartType.renko);

      await _toggleAtr($);
      await _tapDone($);

      expect(_state($).renkoUseAtrBrickSize, isFalse);
      expect(_tileText($, ChartType.renko), contains('Traditional'));

      await _finish($);
    });

    patrolTest('Restore Default goes back to ATR at the standard period', (
      $,
    ) async {
      await _openChart($);
      await _pickType($, ChartType.renko);
      await _openSettings($, ChartType.renko);
      await _tapPlus($);
      await _tapPlus($);

      await $.tester.tap(_restore);
      await _settle($, 500);
      await _tapDone($);

      expect(_state($).renkoAtrPeriod, 14);
      expect(_state($).renkoUseAtrBrickSize, isTrue);

      await _finish($);
    });

    patrolTest('the close icon dismisses without applying', ($) async {
      await _openChart($);
      await _pickType($, ChartType.renko);
      await _openSettings($, ChartType.renko);
      await _tapPlus($);

      await $.tester.tap(_close.first);
      await _settle($);

      expect(_done, findsNothing);
      expect(_state($).renkoAtrPeriod, 14);
      expect(
        _tileText($, ChartType.renko),
        matches(RegExp(r'Renko \[ATR\(14\), [\d.]+\]$')),
      );

      await _finish($);
    });
  });

  group('Chart type settings — Line Break', () {
    patrolTest('tapping the tile opens the line count dialog', ($) async {
      await _openChart($);
      await _pickType($, ChartType.lineBreak);

      await _openSettings($, ChartType.lineBreak);

      // The dialog title and the counter row both read "Line Count".
      expect(find.text('Line Count'), findsNWidgets(2));
      expect(_restore, findsOneWidget);
      expect(_done, findsOneWidget);
      expect(find.text('Use ATR'), findsNothing);

      await _tapDone($);
      await _finish($);
    });

    patrolTest('Done applies a higher line count to the chart and tile', (
      $,
    ) async {
      await _openChart($);
      await _pickType($, ChartType.lineBreak);
      await _openSettings($, ChartType.lineBreak);

      await _tapPlus($);
      await _tapDone($);

      expect(_state($).lineBreakLineCount, 4);
      expect(
        _tileText($, ChartType.lineBreak),
        endsWith('Line Break [4-line]'),
      );

      await _finish($);
    });

    patrolTest('Restore Default puts the line count back to 3', ($) async {
      await _openChart($);
      await _pickType($, ChartType.lineBreak);
      await _openSettings($, ChartType.lineBreak);
      await _tapPlus($);
      await _tapPlus($);

      await $.tester.tap(_restore);
      await _settle($, 500);
      await _tapDone($);

      expect(_state($).lineBreakLineCount, 3);

      await _finish($);
    });

    patrolTest('the close icon dismisses without applying', ($) async {
      await _openChart($);
      await _pickType($, ChartType.lineBreak);
      await _openSettings($, ChartType.lineBreak);
      await _tapPlus($);

      await $.tester.tap(_close.first);
      await _settle($);

      expect(_done, findsNothing);
      expect(_state($).lineBreakLineCount, 3);

      await _finish($);
    });
  });

  group('Chart type settings — Kagi', () {
    patrolTest('tapping the tile opens the reversal dialog', ($) async {
      await _openChart($);
      await _pickType($, ChartType.kagi);

      await _openSettings($, ChartType.kagi);

      expect(find.text('Use ATR'), findsOneWidget);
      expect(find.text('ATR Period'), findsOneWidget);
      expect(_restore, findsOneWidget);
      expect(_done, findsOneWidget);

      await _tapDone($);
      await _finish($);
    });

    patrolTest('Done applies a longer ATR period to the chart and tile', (
      $,
    ) async {
      await _openChart($);
      await _pickType($, ChartType.kagi);
      await _openSettings($, ChartType.kagi);

      await _tapPlus($);
      await _tapDone($);

      expect(_state($).kagiAtrPeriod, 15);
      expect(
        _tileText($, ChartType.kagi),
        matches(RegExp(r'Kagi \[ATR\(15\), [\d.]+\]$')),
      );

      await _finish($);
    });

    patrolTest('turning ATR off swaps the period for the reversal amount', (
      $,
    ) async {
      await _openChart($);
      await _pickType($, ChartType.kagi);
      await _openSettings($, ChartType.kagi);

      await _toggleAtr($);

      expect(find.text('ATR Period'), findsNothing);
      expect(find.text('Reversal Amount'), findsWidgets);

      await _tapDone($);
      await _finish($);
    });

    patrolTest('applying with ATR off labels the tile Traditional', ($) async {
      await _openChart($);
      await _pickType($, ChartType.kagi);
      await _openSettings($, ChartType.kagi);

      await _toggleAtr($);
      await _tapDone($);

      expect(_state($).kagiUseAtr, isFalse);
      expect(_tileText($, ChartType.kagi), contains('Traditional'));

      await _finish($);
    });

    patrolTest('Restore Default goes back to ATR at the standard period', (
      $,
    ) async {
      await _openChart($);
      await _pickType($, ChartType.kagi);
      await _openSettings($, ChartType.kagi);
      await _tapPlus($);
      await _tapPlus($);

      await $.tester.tap(_restore);
      await _settle($, 500);
      await _tapDone($);

      expect(_state($).kagiAtrPeriod, 14);
      expect(_state($).kagiUseAtr, isTrue);

      await _finish($);
    });
  });

  group('Chart type settings — Point and Figure', () {
    patrolTest('tapping the tile opens the box size dialog', ($) async {
      await _openChart($);
      await _pickType($, ChartType.pointFigure);

      await _openSettings($, ChartType.pointFigure);

      expect(find.text('Use ATR'), findsOneWidget);
      expect(find.text('ATR Length'), findsOneWidget);
      expect(find.text('Reversal Amount'), findsOneWidget);
      expect(_restore, findsOneWidget);
      expect(_done, findsOneWidget);

      await _tapDone($);
      await _finish($);
    });

    patrolTest('Done applies a longer ATR length to the chart and tile', (
      $,
    ) async {
      await _openChart($);
      await _pickType($, ChartType.pointFigure);
      await _openSettings($, ChartType.pointFigure);

      await _tapPlus($);
      await _tapDone($);

      expect(_state($).pointFigureAtrPeriod, 15);
      expect(
        _tileText($, ChartType.pointFigure),
        matches(RegExp(r'Point & Figure \[ATR\(15\), [\d.]+, 3\]$')),
      );

      await _finish($);
    });

    patrolTest('Done applies a higher reversal to the chart and tile', (
      $,
    ) async {
      await _openChart($);
      await _pickType($, ChartType.pointFigure);
      await _openSettings($, ChartType.pointFigure);

      await _tapPlus($, at: 1);
      await _tapDone($);

      expect(_state($).pointFigureReversal, 4);
      expect(
        _tileText($, ChartType.pointFigure),
        matches(RegExp(r'Point & Figure \[ATR\(14\), [\d.]+, 4\]$')),
      );

      await _finish($);
    });

    patrolTest('turning ATR off swaps the length for the box size', ($) async {
      await _openChart($);
      await _pickType($, ChartType.pointFigure);
      await _openSettings($, ChartType.pointFigure);

      await _toggleAtr($);

      expect(find.text('ATR Length'), findsNothing);
      expect(find.text('Box Size'), findsOneWidget);
      expect(find.text('Reversal Amount'), findsOneWidget);

      await _tapDone($);
      await _finish($);
    });

    patrolTest('applying with ATR off labels the tile Traditional', ($) async {
      await _openChart($);
      await _pickType($, ChartType.pointFigure);
      await _openSettings($, ChartType.pointFigure);

      await _toggleAtr($);
      await _tapDone($);

      expect(_state($).pointFigureUseAtr, isFalse);
      expect(_tileText($, ChartType.pointFigure), contains('Traditional'));

      await _finish($);
    });

    patrolTest('Restore Default puts ATR length and reversal back', ($) async {
      await _openChart($);
      await _pickType($, ChartType.pointFigure);
      await _openSettings($, ChartType.pointFigure);
      await _tapPlus($);
      await _tapPlus($, at: 1);

      await $.tester.tap(_restore);
      await _settle($, 500);
      await _tapDone($);

      expect(_state($).pointFigureAtrPeriod, 14);
      expect(_state($).pointFigureReversal, 3);
      expect(_state($).pointFigureUseAtr, isTrue);

      await _finish($);
    });
  });
}
