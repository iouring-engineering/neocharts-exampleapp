import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neocharts_exampleapp/data/repositories/neo_charts_repository.dart';
import 'package:nxtchart/src/presentation/blocs/orders/orders_bloc.dart';
import 'package:nxtchart/src/presentation/widgets/chart_body.dart';
import 'package:patrol/patrol.dart';

import '../helpers.dart';
import 'orders_test_helpers.dart';

// The edit button on an order's on-chart tag -- the part order_chart_marker_test
// leaves out (it covers dragging the tag and its close button):
//   - A tag starts collapsed, a drag handle and a label. Tapping the label
//     expands it to show an edit and a close button; tapping it again folds
//     it back.
//   - Edit opens the same modify pad as the orders list, pre-filled with that
//     order's own price and quantity.
// Open limit orders come from NeoChartsRepository.seedOrders, so no order pad
// is needed. Pumps are fixed-length: the live chart keeps frames coming.

Finder get _tags => findAnyOrderChartTag();
Finder get _edit => findByKeyPrefix('chart_order_edit_');
Finder get _close => findAnyOrderChartCloseBtn();

OrdersBloc _orders(PatrolIntegrationTester $) =>
    $.tester.element(find.byType(ChartBody).first).read<OrdersBloc>();

Future<void> _settle(PatrolIntegrationTester $, [int ms = 700]) =>
    $.tester.pump(Duration(milliseconds: ms));

Future<NeoChartsRepository> _openWithOrders(
  PatrolIntegrationTester $,
  int count,
) async {
  final mock = NeoChartsRepository();
  await openChartAndAwaitLoad($, hostOverride: mock);
  mock.seedOrders(count);
  await waitUntilPresent($, _tags);
  await _settle($);

  return mock;
}

// The label that expands / folds the first tag (the second GestureDetector
// inside it, after the drag handle).
Finder _label() => find
    .descendant(of: _tags.first, matching: find.byType(GestureDetector))
    .at(1);

Future<void> _toggleTag(PatrolIntegrationTester $) async {
  await $.tester.tap(_label());
  await _settle($, 800);
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Order tag — expanding', () {
    patrolTest('an open order has a tag with a drag handle', ($) async {
      await _openWithOrders($, 1);

      expect(_tags, findsOneWidget);
      expect(findAnyOrderDragHandle(), findsOneWidget);
    });

    patrolTest('a collapsed tag shows neither edit nor close', ($) async {
      await _openWithOrders($, 1);

      expect(_edit, findsNothing);
      expect(_close, findsNothing);
    });

    patrolTest('tapping the label reveals edit and close', ($) async {
      await _openWithOrders($, 1);

      await _toggleTag($);

      expect(_edit, findsOneWidget);
      expect(_close, findsOneWidget);
    });

    patrolTest('tapping the label again folds the tag back', ($) async {
      await _openWithOrders($, 1);
      await _toggleTag($);

      await _toggleTag($);

      expect(_edit, findsNothing);
      expect(_close, findsNothing);
    });

    patrolTest('the edit button belongs to the same order as the tag', (
      $,
    ) async {
      await _openWithOrders($, 1);
      final id = (_tags.evaluate().single.widget.key! as ValueKey<String>).value
          .substring('chart_order_tag_'.length);

      await _toggleTag($);

      expect(find.byKey(Key('chart_order_edit_$id')), findsOneWidget);
    });

    patrolTest('only the expanded tag shows its buttons', ($) async {
      await _openWithOrders($, 2);
      // Both orders share a price, so their tags may overlap; the first one
      // found is the one expanded.
      await _toggleTag($);

      expect(_edit, findsOneWidget);
    });
  });

  group('Order tag — edit', () {
    patrolTest('Edit opens the modify pad, pre-filled', ($) async {
      await _openWithOrders($, 1);
      await _toggleTag($);

      await $.tester.tap(_edit.first);
      await _settle($, 1200);

      expect(find.text('MODIFY'), findsOneWidget);
      expect(
        $.tester.widget<TextField>(modifyPadPriceField()).controller!.text,
        isNotEmpty,
      );
      expect(
        $.tester.widget<TextField>(modifyPadQtyField()).controller!.text,
        isNotEmpty,
      );

      await tapOutsideModal($);
    });

    patrolTest('the pad shows the order own price', ($) async {
      await _openWithOrders($, 1);
      final order = _orders($).state.orders.values.single;
      await _toggleTag($);

      await $.tester.tap(_edit.first);
      await _settle($, 1200);

      final price = double.parse(
        $.tester.widget<TextField>(modifyPadPriceField()).controller!.text,
      );
      expect(price, closeTo(order.price, 0.05));

      await tapOutsideModal($);
    });

    patrolTest('dismissing the pad leaves the order and its tag', ($) async {
      await _openWithOrders($, 1);
      await _toggleTag($);
      await $.tester.tap(_edit.first);
      await _settle($, 1200);

      await tapOutsideModal($);

      expect(find.text('MODIFY'), findsNothing);
      expect(_orders($).state.orders, hasLength(1));
      expect(_tags, findsOneWidget);
    });

    patrolTest('submitting the pad closes it and keeps one open order', (
      $,
    ) async {
      await _openWithOrders($, 1);
      await _toggleTag($);
      await $.tester.tap(_edit.first);
      await _settle($, 1200);

      // The seeded order sits at the raw last price, which is not always on
      // the tick grid, and the pad rejects that: snap it first.
      final price = modifyPadPriceField();
      final raw = double.parse(
        $.tester.widget<TextField>(price).controller!.text,
      );
      await setField(
        $,
        price,
        ((raw / 0.05).round() * 0.05).toStringAsFixed(2),
      );

      await tapModifySubmit($);
      await _settle($, 1200);

      expect(find.text('MODIFY'), findsNothing);
      expect(_orders($).state.orders, hasLength(1));
    });
  });
}
