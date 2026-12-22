import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/drawing/drawing_controller.dart';
import 'package:nxtchart/src/drawing/widgets/drawing_layer_widget.dart';
import 'package:nxtchart/src/presentation/widgets/chart_menu/drawing_tools_menu_view.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Drawing tools on the main chart (chart menu -> Drawing tab):
//   - The Drawing tab lists every tool as a labelled tile under category
//     headers (Lines, Shapes, Annotations, ...). Picking a tile activates
//     the tool and closes the menu; picking the active tile again turns it
//     off. "Clear All" only appears while there are drawings.
//   - The canvas has no widgets to find, so what a drawing did is read from
//     the DrawingController that DrawingLayerWidget holds: activeToolType,
//     isDrawingMode and drawingCount. Placement taps are at coordinates
//     inside that layer.
//   - uni_chart_test.dart covers the floating drawing button on UniChart;
//     this file is the NeoCharts menu and the drawing itself.
//   - Drawings persist with the chart, so every test clears them (and any
//     active tool) when it ends.

const _trendLine = 'Trend Line';
const _horizontalLine = 'Horizontal Line';

DrawingController _controller(PatrolIntegrationTester $) => $.tester
    .widget<DrawingLayerWidget>(find.byType(DrawingLayerWidget).first)
    .controller;

Future<void> _settle(PatrolIntegrationTester $) =>
    $.tester.pump(const Duration(milliseconds: 600));

Future<void> _openDrawingTab(PatrolIntegrationTester $) async {
  await $(Key(ChartTestKeys.menuToggleBtn)).tap();
  await $.pumpAndSettle();
  await $.tester.tap(find.text('Drawing').first);
  await _settle($);
}

Future<void> _pickTool(PatrolIntegrationTester $, String label) async {
  await _openDrawingTab($);
  final tile = find.text(label);
  await $.tester.ensureVisible(tile.first);
  await _settle($);
  await $.tester.tap(tile.first);
  await _settle($);
}

// The tool list is a lazy ListView: a category far down is not built until
// it scrolls near, so drag the list until [label] exists.
Future<void> _scrollToText(PatrolIntegrationTester $, String label) async {
  final list = find
      .descendant(
        of: find.byType(DrawingToolsMenuView),
        matching: find.byType(ListView),
      )
      .first;
  for (var n = 0; n < 40 && find.text(label).evaluate().isEmpty; n++) {
    await $.tester.drag(list, const Offset(0, -200));
    await $.tester.pump(const Duration(milliseconds: 100));
  }
}

// A point at [fx]/[fy] (0..1) of the drawing layer.
Offset _at(PatrolIntegrationTester $, double fx, double fy) {
  final rect = $.tester.getRect(find.byType(DrawingLayerWidget).first);

  return Offset(rect.left + rect.width * fx, rect.top + rect.height * fy);
}

Future<void> _tapChart(PatrolIntegrationTester $, double fx, double fy) async {
  await $.tester.tapAt(_at($, fx, fy));
  await _settle($);
}

Future<void> _cleanup(PatrolIntegrationTester $) async {
  _controller($)
    ..deactivateTool()
    ..deleteAll();
  await _settle($);
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Drawing — tools menu', () {
    patrolTest('the Drawing tab lists the tool categories', ($) async {
      await openChartAndAwaitLoad($);

      await _openDrawingTab($);

      expect(find.text('Lines'), findsOneWidget);
      expect(find.text(_trendLine), findsOneWidget);
      for (final category in ['Shapes', 'Annotations']) {
        await _scrollToText($, category);
        expect(find.text(category), findsOneWidget);
      }
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await closeMenu($);
    });

    patrolTest('picking a tool activates it and closes the menu', ($) async {
      await openChartAndAwaitLoad($);
      expect(_controller($).activeToolType, isNull);

      await _pickTool($, _trendLine);

      expect(_controller($).activeToolType?.name, 'trendLine');
      expect(_controller($).isDrawingMode, isTrue);
      expect(find.byType(DrawingToolsMenuView), findsNothing);

      await _cleanup($);
    });

    patrolTest('picking the active tool again turns it off', ($) async {
      await openChartAndAwaitLoad($);
      await _pickTool($, _trendLine);
      expect(_controller($).activeToolType?.name, 'trendLine');

      await _openDrawingTab($);
      await $.tester.tap(find.text(_trendLine).first);
      await _settle($);

      expect(_controller($).activeToolType, isNull);
      expect(_controller($).isDrawingMode, isFalse);

      await closeMenu($);
      await _cleanup($);
    });

    patrolTest('picking a different tool switches to it', ($) async {
      await openChartAndAwaitLoad($);
      await _pickTool($, _trendLine);

      await _pickTool($, _horizontalLine);

      expect(_controller($).activeToolType?.name, 'horizontalLine');

      await _cleanup($);
    });
  });

  group('Drawing — placing', () {
    patrolTest('one tap places a horizontal line', ($) async {
      await openChartAndAwaitLoad($);
      expect(_controller($).drawingCount, 0);
      await _pickTool($, _horizontalLine);

      await _tapChart($, 0.5, 0.45);

      expect(_controller($).drawingCount, 1);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _cleanup($);
    });

    patrolTest('a trend line takes two taps', ($) async {
      await openChartAndAwaitLoad($);
      await _pickTool($, _trendLine);

      await _tapChart($, 0.35, 0.40);
      await _tapChart($, 0.65, 0.55);

      expect(_controller($).drawingCount, 1);
      expect(_controller($).hasDrawings, isTrue);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _cleanup($);
    });

    patrolTest('drawings can be stacked', ($) async {
      await openChartAndAwaitLoad($);
      await _pickTool($, _horizontalLine);
      await _tapChart($, 0.5, 0.35);
      await _pickTool($, _horizontalLine);
      await _tapChart($, 0.5, 0.60);

      expect(_controller($).drawingCount, 2);

      await _cleanup($);
    });
  });

  group('Drawing — clear all', () {
    patrolTest('Clear All is offered only while there are drawings', ($) async {
      await openChartAndAwaitLoad($);
      await _openDrawingTab($);
      expect(find.text('Clear All'), findsNothing);
      await closeMenu($);

      await _pickTool($, _horizontalLine);
      await _tapChart($, 0.5, 0.45);
      await _openDrawingTab($);

      expect(find.text('Clear All'), findsOneWidget);

      await closeMenu($);
      await _cleanup($);
    });

    patrolTest('Clear All removes every drawing', ($) async {
      await openChartAndAwaitLoad($);
      await _pickTool($, _horizontalLine);
      await _tapChart($, 0.5, 0.35);
      await _pickTool($, _horizontalLine);
      await _tapChart($, 0.5, 0.60);
      expect(_controller($).drawingCount, 2);

      await _openDrawingTab($);
      await $.tester.tap(find.text('Clear All'));
      await _settle($);

      expect(_controller($).drawingCount, 0);
      expect(find.text('Clear All'), findsNothing);

      await closeMenu($);
      await _cleanup($);
    });
  });
}
