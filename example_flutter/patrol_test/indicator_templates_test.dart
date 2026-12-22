import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/enums/chart_indicator.dart';
import 'package:nxtchart/src/presentation/widgets/chart_menu/templates_view.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// Indicator templates (chart menu -> Indicators):
//   - "Active(n)" opens the active indicators view; its "Save as template"
//     button opens a list of saved templates plus "Create new". Create new
//     asks for a name (the field is read-only under the app's keypad, so
//     the controller is set directly, as setField does) and, once saved,
//     pops back to the active view.
//   - Picking an existing template there asks to Replace it.
//   - "Templates" opens the saved list: tap a row to apply it, "Make it
//     default", or the bin icon, which asks "Delete "<name>"?" first.
//   - Both the active indicators and the saved templates are persisted with
//     the chart's preferences, so they outlive a test. Every test starts
//     from, and ends on, a clean slate via _reset().
// Template rows have no keys: they are found by their text.

final _sma = ChartIndicator.sma.key;

final _templatesLink = find.byKey(Key(ChartTestKeys.indicatorTemplatesLink));
final _activeLink = find.byKey(Key(ChartTestKeys.indicatorActiveLink));
final _backBtn = find.byKey(Key(ChartTestKeys.indicatorBackBtn));
final _saveBtn = find.byKey(Key(ChartTestKeys.indicatorSaveTemplateBtn));
final _nameField = find.descendant(
  of: find.byType(CreateTemplateView),
  matching: find.byType(TextField),
);
final _activeRows = findByKeyPrefix('chart_indicator_active_row_');

Finder _textButton(String label) => find.widgetWithText(TextButton, label);

bool _isEnabled(PatrolIntegrationTester $, Finder button) =>
    $.tester.widget<TextButton>(button).onPressed != null;

// Not pumpAndSettle: the name field autofocuses, and its blinking cursor
// keeps scheduling frames, so the tree never "settles" while it is open.
// A fixed pump comfortably outlasts the slide-route and dialog animations.
Future<void> _settle(PatrolIntegrationTester $) =>
    $.tester.pump(const Duration(milliseconds: 600));

Future<void> _closeMenu(PatrolIntegrationTester $) async {
  await $.tester.tapAt(const Offset(10, 10));
  await _settle($);
}

Future<void> _setName(PatrolIntegrationTester $, String name) async {
  $.tester.widget<TextField>(_nameField).controller!.text = name;
  // Focus raises the app's on-screen keyboard over the bottom of the view,
  // where the Save button is: drop focus so a tap there reaches the button.
  FocusManager.instance.primaryFocus?.unfocus();
  await _settle($);
}

Future<void> _tap(PatrolIntegrationTester $, Finder finder) async {
  await $.tester.ensureVisible(finder.first);
  await _settle($);
  await $.tester.tap(finder.first);
  await _settle($);
}

Future<void> _addSma(PatrolIntegrationTester $) async {
  await $(Key(ChartTestKeys.indicatorTabOverlay)).tap();
  await _settle($);
  await tapIndicatorRow($, ChartIndicator.sma);
}

Future<void> _openTemplates(PatrolIntegrationTester $) async {
  await _tap($, _templatesLink);
}

// Opens Active -> Save as template -> Create new -> types [name] -> saves.
// Leaves the menu open on the active indicators view.
Future<void> _saveAs(PatrolIntegrationTester $, String name) async {
  await _tap($, _activeLink);
  await _tap($, _saveBtn);
  await _tap($, find.text('Create new'));
  await _setName($, name);
  await _tap($, _textButton('Save template'));
}

// Removes every active indicator and every saved template, then closes the
// menu. Safe on a clean chart.
Future<void> _reset(PatrolIntegrationTester $) async {
  await openIndicatorMenu($);

  await _tap($, _activeLink);
  for (var n = 0; n < 10 && _activeRows.evaluate().isNotEmpty; n++) {
    await _tap($, _activeRows);
  }
  await _tap($, _backBtn);

  await _openTemplates($);
  for (var n = 0; n < 10; n++) {
    final bins = find.byIcon(Icons.delete_outline);
    if (bins.evaluate().isEmpty) break;
    await _tap($, bins);
    await _tap($, _textButton('Delete'));
  }

  await _closeMenu($);
}

Future<void> _openFresh(PatrolIntegrationTester $) async {
  await openChartAndAwaitLoad($);
  await _reset($);
}

void main() {
  ignorePlatformSemanticsChanges();

  group('Indicator templates — list', () {
    patrolTest('an empty list says there are no saved templates', ($) async {
      await _openFresh($);

      await openIndicatorMenu($);
      await _openTemplates($);

      expect(find.text('No saved templates'), findsOneWidget);
      expect(find.text('Templates(0)'), findsOneWidget);
      // Nothing is plotted, so there is nothing to save.
      expect(_isEnabled($, _textButton('Save as template')), isFalse);

      await _closeMenu($);
    });
  });

  group('Indicator templates — save', () {
    patrolTest('saving the active indicators creates a named template', (
      $,
    ) async {
      await _openFresh($);
      await openIndicatorMenu($);
      await _addSma($);

      await _saveAs($, 'Patrol A');

      // Back on the active view, with the indicator still there.
      expect(_saveBtn, findsOneWidget);
      await _tap($, _backBtn);
      await _openTemplates($);
      expect(find.text('Patrol A'), findsOneWidget);
      expect(find.text('Templates(1)'), findsOneWidget);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _closeMenu($);
      await _reset($);
    });

    patrolTest('Save template stays disabled until a name is typed', ($) async {
      await _openFresh($);
      await openIndicatorMenu($);
      await _addSma($);

      await _tap($, _activeLink);
      await _tap($, _saveBtn);
      await _tap($, find.text('Create new'));

      expect(_isEnabled($, _textButton('Save template')), isFalse);
      await _setName($, 'Patrol A');
      expect(_isEnabled($, _textButton('Save template')), isTrue);
      await _setName($, '   ');
      expect(_isEnabled($, _textButton('Save template')), isFalse);

      await _closeMenu($);
      await _reset($);
    });

    patrolTest('saving over an existing template asks to replace it', (
      $,
    ) async {
      await _openFresh($);
      await openIndicatorMenu($);
      await _addSma($);
      await _saveAs($, 'Patrol A');

      await _tap($, _saveBtn);
      await _tap($, find.text('Patrol A'));
      expect(_textButton('Replace'), findsOneWidget);
      await _tap($, _textButton('Replace'));

      // Replacing returns to the active view and keeps a single template.
      expect(_saveBtn, findsOneWidget);
      await _tap($, _backBtn);
      await _openTemplates($);
      expect(find.text('Templates(1)'), findsOneWidget);

      await _closeMenu($);
      await _reset($);
    });
  });

  group('Indicator templates — apply', () {
    patrolTest('applying a template brings its indicators back', ($) async {
      await _openFresh($);
      await openIndicatorMenu($);
      await _addSma($);
      await _saveAs($, 'Patrol A');

      // Take SMA off again: the active row removes it on tap.
      await _tap($, _activeRows);
      expect(_activeRows, findsNothing);
      await _tap($, _backBtn);

      await _openTemplates($);
      await _tap($, find.text('Patrol A'));
      await _closeMenu($);

      expect($(Key(ChartTestKeys.legendRow(_sma))), findsOneWidget);
      expect($(Key(ChartTestKeys.errorState)), findsNothing);

      await _reset($);
    });
  });

  group('Indicator templates — delete', () {
    patrolTest('Go back keeps the template', ($) async {
      await _openFresh($);
      await openIndicatorMenu($);
      await _addSma($);
      await _saveAs($, 'Patrol A');
      await _tap($, _backBtn);
      await _openTemplates($);

      await _tap($, find.byIcon(Icons.delete_outline));
      expect(find.text('Delete "Patrol A"?'), findsOneWidget);
      await _tap($, _textButton('Go back'));

      expect(find.text('Patrol A'), findsOneWidget);
      expect(find.text('Templates(1)'), findsOneWidget);

      await _closeMenu($);
      await _reset($);
    });

    patrolTest('Delete removes the template', ($) async {
      await _openFresh($);
      await openIndicatorMenu($);
      await _addSma($);
      await _saveAs($, 'Patrol A');
      await _tap($, _backBtn);
      await _openTemplates($);

      await _tap($, find.byIcon(Icons.delete_outline));
      await _tap($, _textButton('Delete'));

      expect(find.text('Patrol A'), findsNothing);
      expect(find.text('No saved templates'), findsOneWidget);
      expect(find.text('Templates(0)'), findsOneWidget);

      await _closeMenu($);
      await _reset($);
    });
  });
}
