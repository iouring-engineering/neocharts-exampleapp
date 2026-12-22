import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/presentation/blocs/orders/orders_bloc.dart';
import 'package:nxtchart/src/presentation/widgets/chart_body.dart';
import 'package:nxtchart/src/presentation/widgets/custom_checkbox.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:nxtchart/widgets.dart';
import 'package:patrol/patrol.dart';

import '../../helpers.dart';
import 'oco_test_helpers.dart' hide openChartWithMockPosition;

// The stop-loss / target (GTT, OCO) pad's legs -- what the pad shows and how
// its two legs behave, beyond the create / modify / cancel flows in the
// other oco_* files:
//   - The pad opens from dragging a position's SL or TP handle. The dragged
//     leg starts selected and the other starts read-only until its checkbox
//     is ticked; at least one leg always stays selected.
//   - A selected leg has a price and a trigger field; a target with no stop
//     loss beside it is just a limit order, so it shows "Same as limit
//     price" instead of a trigger field.
//   - Apply with both legs places a linked OCO pair; with one leg it places
//     a single plain order. The result is read from the orders bloc rather
//     than the drawer's orders list.
// The chart is pumped directly in portrait with live data on: the position's
// on-chart tag (and its SL / TP handles) only appears with a live price, which
// the shared helper's live-data-off setup never gives it. A stop loss dragged
// down and a target dragged up from a long position are both valid against
// the live price, so the pad's price check passes.

// Opens the chart with one long NIFTY position (id NIFTY_normal, the id the
// shared drag helper looks for).
Future<void> openChartWithMockPosition(PatrolIntegrationTester $) async {
  grantAllFeatures();
  final host = NeoChartsRepository();
  await $.pumpWidget(
    MaterialApp(
      home: NeoChartPage(
        host: host,
        oco: host,
        alerts: host,
        oiAnalytics: host,
        intradayAnalytics: host,
        fetchFunds: host.fetchFunds,
        fetchTopOptions: host.fetchTopOptions,
        supportedResolutions: demoResolutions,
        nativeResolutions: demoResolutions,
        config: const NeoChartConfig(
          defaultOrientation: NeoChartOrientation.portrait,
        ),
      ),
    ),
  );
  await $.pumpAndSettle();
  await waitUntilAbsent(
    $,
    find.byKey(Key(ChartTestKeys.loadingState)),
    timeout: const Duration(seconds: 30),
  );
  host.seedPosition(productType: 'normal');
}

const _sl = 'Set Stop Loss';
const _tp = 'Set Target Price';

Finder _legBlock(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(Column)).first;

Finder _checkbox(String label) => find
    .descendant(of: _legBlock(label), matching: find.byType(CustomCheckbox))
    .first;

bool _isSelected(PatrolIntegrationTester $, String label) =>
    $.tester.widget<CustomCheckbox>(_checkbox(label)).isSelected;

// Whether the leg's price field accepts edits.
bool _editable(String label) => !ocoLegFields(label).first.readOnly;

double _price(String label) =>
    double.parse(ocoLegFields(label).first.controller.text);

// Drags the SL or TP handle to open the pad (SL down, TP up). The drag can
// occasionally miss the handle and leave no pad, so it is repeated while the
// handle is still there.
Future<void> _dragPad(PatrolIntegrationTester $, {required bool isSL}) async {
  final dy = isSL ? 200.0 : -200.0;
  await dragPositionHandle($, isSL: isSL, dy: dy);
  final handle = find.byKey(
    Key(
      isSL
          ? ChartTestKeys.positionSlBtn(ocoPositionId)
          : ChartTestKeys.positionTpBtn(ocoPositionId),
    ),
  );
  for (var n = 0; n < 3; n++) {
    // The pad slides in; give it a moment before deciding the drag missed.
    for (var w = 0; w < 12 && find.text('Apply').evaluate().isEmpty; w++) {
      await $.tester.pump(const Duration(milliseconds: 250));
    }
    if (find.text('Apply').evaluate().isNotEmpty || handle.evaluate().isEmpty) {
      return;
    }
    await $.tester.drag(handle, Offset(0, dy + (isSL ? 20.0 * n : -20.0 * n)));
    await $.pumpAndSettle();
  }
}

Future<void> _settle(PatrolIntegrationTester $) =>
    $.tester.pump(const Duration(milliseconds: 600));

// Taps a leg's checkbox. A tap can occasionally not register (and Apply would
// then place a single order instead of a pair), so a tap that changed nothing
// is repeated. The last selected leg never changes, so it is tapped each time.
Future<void> _tickLeg(PatrolIntegrationTester $, String label) async {
  final before = _isSelected($, label);
  for (var n = 0; n < 3; n++) {
    await $.tester.tap(_checkbox(label));
    await _settle($);
    if (_isSelected($, label) != before) return;
  }
}

Future<void> _cancel(PatrolIntegrationTester $) async {
  await $.tester.tap(find.text('Cancel'));
  await $.pumpAndSettle();
}

OrdersBloc _orders(PatrolIntegrationTester $) =>
    $.tester.element(find.byType(ChartBody).first).read<OrdersBloc>();

Future<void> _apply(PatrolIntegrationTester $) async {
  await $.tester.tap(find.text('Apply'));
  await $.pumpAndSettle();
  await $.tester.pump(const Duration(seconds: 1));
}

void main() {
  group('OCO pad — which leg starts selected', () {
    patrolTest('dragging SL selects the stop loss and locks the target', (
      $,
    ) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);

      expect(_isSelected($, _sl), isTrue);
      expect(_isSelected($, _tp), isFalse);
      expect(_editable(_sl), isTrue);
      expect(_editable(_tp), isFalse);

      await _cancel($);
    });

    patrolTest('dragging TP selects the target and locks the stop loss', (
      $,
    ) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: false);

      expect(_isSelected($, _tp), isTrue);
      expect(_isSelected($, _sl), isFalse);
      expect(_editable(_tp), isTrue);
      expect(_editable(_sl), isFalse);

      await _cancel($);
    });
  });

  group('OCO pad — ticking the legs', () {
    patrolTest('ticking the other leg unlocks its fields', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);

      await _tickLeg($, _tp);

      expect(_isSelected($, _tp), isTrue);
      expect(_editable(_tp), isTrue);
      expect(_editable(_sl), isTrue);

      await _cancel($);
    });

    patrolTest('unticking one of two legs locks it again', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);
      await _tickLeg($, _tp);

      await _tickLeg($, _tp);

      expect(_isSelected($, _tp), isFalse);
      expect(_editable(_tp), isFalse);
      expect(_editable(_sl), isTrue);

      await _cancel($);
    });

    patrolTest('the last selected leg cannot be unticked', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);

      await _tickLeg($, _sl);

      expect(_isSelected($, _sl), isTrue);
      expect(_editable(_sl), isTrue);

      await _cancel($);
    });
  });

  group('OCO pad — fields', () {
    patrolTest('a lone target shows "Same as limit price", no trigger', (
      $,
    ) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: false);

      expect(find.text('Same as limit price'), findsOneWidget);
      expect(ocoLegFields(_tp).length, 1);

      await _cancel($);
    });

    patrolTest('with both legs the target gets its trigger field back', (
      $,
    ) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: false);

      await _tickLeg($, _sl);

      expect(find.text('Same as limit price'), findsNothing);
      expect(ocoLegFields(_tp).length, 2);
      expect(ocoLegFields(_sl).length, 2);

      await _cancel($);
    });

    patrolTest('the stop loss always has a price and a trigger field', (
      $,
    ) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);

      expect(ocoLegFields(_sl).length, 2);

      await _cancel($);
    });

    patrolTest('the legs start with prices filled in', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);

      for (final leg in [_sl, _tp]) {
        for (final field in ocoLegFields(leg)) {
          expect(double.tryParse(field.controller.text), isNotNull);
        }
      }

      await _cancel($);
    });

    patrolTest('a stop loss dragged down sits below the target', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);

      expect(_price(_sl), lessThan(_price(_tp)));

      await _cancel($);
    });

    patrolTest('a target dragged up sits above the stop loss', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: false);

      expect(_price(_tp), greaterThan(_price(_sl)));

      await _cancel($);
    });

    patrolTest('the plus button raises the selected leg price', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);
      final before = _price(_sl);

      await $.tester.tap(
        find
            .descendant(
              of: find.byWidget(ocoLegFields(_sl).first),
              matching: find.byIcon(Icons.add),
            )
            .first,
      );
      await _settle($);

      expect(_price(_sl), greaterThan(before));

      await _cancel($);
    });
  });

  group('OCO pad — header and buttons', () {
    patrolTest('the pad names the symbol', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);

      expect(find.text('NIFTY 50'), findsWidgets);

      await _cancel($);
    });

    patrolTest('a new pair shows Apply and Cancel, not Modify', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);

      expect(find.text('Apply'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Modify'), findsNothing);

      await _cancel($);
    });
  });

  group('OCO pad — applying', () {
    patrolTest('both legs place one linked OCO pair', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);
      await _tickLeg($, _tp);
      // The target defaults to the entry price, which live drift can leave
      // below the market (the pad then rejects it): put both of its fields
      // well above the stop loss.
      final high = (_price(_sl) + 1000).toStringAsFixed(2);
      for (final field in ocoLegFields(_tp)) {
        field.controller.text = high;
      }
      await _settle($);

      await _apply($);
      // The pair reaches the bloc through the host's order stream.
      for (var n = 0; n < 40 && _orders($).state.ocoOrders.isEmpty; n++) {
        await $.tester.pump(const Duration(milliseconds: 250));
      }

      expect(_orders($).state.ocoOrders.length, 1);
    });

    patrolTest('one leg places a plain order, not a pair', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);

      await _apply($);

      expect(_orders($).state.ocoOrders, isEmpty);
      expect(_orders($).state.orders, isNotEmpty);
    });

    patrolTest('Cancel places nothing', ($) async {
      await openChartWithMockPosition($);
      await _dragPad($, isSL: true);
      await _tickLeg($, _tp);

      await _cancel($);

      expect(_orders($).state.ocoOrders, isEmpty);
      expect(_orders($).state.orders, isEmpty);
    });
  });
}
