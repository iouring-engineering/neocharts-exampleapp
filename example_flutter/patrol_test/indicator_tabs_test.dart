import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nxtchart/src/enums/chart_indicator.dart';
import 'package:nxtchart/src/shared/chart_test_keys.dart';
import 'package:patrol/patrol.dart';

import 'helpers.dart';

// The indicator browser's four tabs -- All, Main Chart, Sub Chart and OI
// based -- and what each one lists:
//   - Each tab label carries a count, "All (N)". Main Chart and Sub Chart
//     split the indicators by where they draw (overlay or panel), so their
//     counts add up to All's; OI based holds the indicators that need the
//     underlying symbol (OI profile, max pain, OI support / resistance,
//     expected move).
//   - Switching tabs clears the search box. Searching narrows the current
//     tab only, so a search is also the cheap way to prove a row is in, or
//     not in, a tab (the lists are lazy, scrolling for an absent row is slow).
//   - Nothing is added to the chart here, so there is no state to undo.
// Pumps are fixed-length: the live chart keeps frames coming.

Finder _tabFinder(String key) => find.byKey(Key(key));
final _allTab = _tabFinder(ChartTestKeys.indicatorTabAll);
final _mainTab = _tabFinder(ChartTestKeys.indicatorTabOverlay);
final _subTab = _tabFinder(ChartTestKeys.indicatorTabPanel);
final _oiTab = _tabFinder(ChartTestKeys.indicatorTabOi);
final _search = find.byKey(Key(ChartTestKeys.indicatorSearchField));

Future<void> _settle(PatrolIntegrationTester $) =>
    $.tester.pump(const Duration(milliseconds: 700));

Future<void> _openBrowser(PatrolIntegrationTester $) async {
  await openChartAndAwaitLoad($);
  await openIndicatorMenu($);
  await waitUntilPresent($, _search);
  await _settle($);
}

// The tab strip scrolls and the last tab can sit partly off the panel, where
// a tap at its centre lands on the barrier and closes the menu, so bring it
// fully on screen first.
Future<void> _selectTab(PatrolIntegrationTester $, Finder tab) async {
  await $.tester.ensureVisible(tab);
  await _settle($);
  await $.tester.tap(tab);
  await _settle($);
}

// "All (12)" -> 12.
int _count(PatrolIntegrationTester $, Finder tab) {
  final text = $.tester.widget<Tab>(tab).text!;
  final match = RegExp(r'\((\d+)\)$').firstMatch(text);

  return int.parse(match!.group(1)!);
}

// The tab strip's controller index.
int _selectedIndex(PatrolIntegrationTester $) =>
    $.tester.widget<TabBar>(find.byType(TabBar)).controller!.index;

Future<void> _searchFor(PatrolIntegrationTester $, String text) async {
  $.tester.widget<TextField>(_search).controller!.text = text;
  await _settle($);
}

String _searchText(PatrolIntegrationTester $) =>
    $.tester.widget<TextField>(_search).controller!.text;

Finder _row(ChartIndicator indicator) => indicatorBrowseRowFinder(indicator);

void main() {
  ignorePlatformSemanticsChanges();

  group('Indicator tabs — strip', () {
    patrolTest('shows the All, Main Chart, Sub Chart and OI based tabs', (
      $,
    ) async {
      await _openBrowser($);

      expect(find.textContaining('All ('), findsOneWidget);
      expect(find.textContaining('Main Chart ('), findsOneWidget);
      expect(find.textContaining('Sub Chart ('), findsOneWidget);
      expect(find.textContaining('OI based ('), findsOneWidget);

      await closeMenu($);
    });

    patrolTest('opens on the All tab', ($) async {
      await _openBrowser($);

      expect(_selectedIndex($), 0);

      await closeMenu($);
    });

    patrolTest('tapping a tab selects it', ($) async {
      await _openBrowser($);

      await _selectTab($, _mainTab);
      expect(_selectedIndex($), 1);
      await _selectTab($, _subTab);
      expect(_selectedIndex($), 2);
      await _selectTab($, _oiTab);
      expect(_selectedIndex($), 3);
      await _selectTab($, _allTab);
      expect(_selectedIndex($), 0);

      await closeMenu($);
    });
  });

  group('Indicator tabs — counts', () {
    patrolTest('Main Chart and Sub Chart add up to All', ($) async {
      await _openBrowser($);

      expect(_count($, _mainTab) + _count($, _subTab), _count($, _allTab));

      await closeMenu($);
    });

    patrolTest('every tab has at least one indicator', ($) async {
      await _openBrowser($);

      for (final tab in [_allTab, _mainTab, _subTab, _oiTab]) {
        expect(_count($, tab), greaterThan(0));
      }

      await closeMenu($);
    });

    patrolTest('OI based counts the indicators needing the underlying', (
      $,
    ) async {
      await _openBrowser($);
      final expected = ChartIndicator.values
          .where((i) => i.requiresUnderlyingSymbol)
          .length;

      expect(_count($, _oiTab), expected);
      expect(_count($, _oiTab), lessThan(_count($, _allTab)));

      await closeMenu($);
    });
  });

  group('Indicator tabs — contents', () {
    patrolTest('All lists both overlay and panel indicators', ($) async {
      await _openBrowser($);

      await _searchFor($, ChartIndicator.sma.label);
      expect(_row(ChartIndicator.sma), findsOneWidget);

      await _searchFor($, ChartIndicator.rsi.label);
      expect(_row(ChartIndicator.rsi), findsOneWidget);

      await closeMenu($);
    });

    patrolTest('Main Chart lists overlays and not panel indicators', ($) async {
      await _openBrowser($);
      await _selectTab($, _mainTab);

      await _searchFor($, ChartIndicator.sma.label);
      expect(_row(ChartIndicator.sma), findsOneWidget);

      await _searchFor($, ChartIndicator.rsi.label);
      expect(_row(ChartIndicator.rsi), findsNothing);

      await closeMenu($);
    });

    patrolTest('Sub Chart lists panel indicators and not overlays', ($) async {
      await _openBrowser($);
      await _selectTab($, _subTab);

      await _searchFor($, ChartIndicator.rsi.label);
      expect(_row(ChartIndicator.rsi), findsOneWidget);

      await _searchFor($, ChartIndicator.sma.label);
      expect(_row(ChartIndicator.sma), findsNothing);

      await closeMenu($);
    });

    patrolTest('OI based lists the OI indicators and not ordinary ones', (
      $,
    ) async {
      await _openBrowser($);
      await _selectTab($, _oiTab);

      await _searchFor($, ChartIndicator.maxPain.label);
      expect(_row(ChartIndicator.maxPain), findsOneWidget);

      await _searchFor($, ChartIndicator.sma.label);
      expect(_row(ChartIndicator.sma), findsNothing);
      await _searchFor($, ChartIndicator.rsi.label);
      expect(_row(ChartIndicator.rsi), findsNothing);

      await closeMenu($);
    });

    patrolTest('an OI indicator is in All but not in Sub Chart', ($) async {
      await _openBrowser($);
      final oi = ChartIndicator.maxPain;

      await _searchFor($, oi.label);
      expect(_row(oi), findsOneWidget);

      // Max pain is drawn on the main chart, so Sub Chart does not list it.
      await _selectTab($, _subTab);
      await _searchFor($, oi.label);
      expect(_row(oi), findsNothing);

      await closeMenu($);
    });
  });

  group('Indicator tabs — search', () {
    patrolTest('switching tabs clears the search box', ($) async {
      await _openBrowser($);
      await _searchFor($, 'sma');
      expect(_searchText($), 'sma');

      await _selectTab($, _subTab);

      expect(_searchText($), isEmpty);

      await closeMenu($);
    });

    patrolTest('a search with no match lists nothing', ($) async {
      await _openBrowser($);

      await _searchFor($, 'zzzz-no-such-indicator');

      expect(findByKeyPrefix('chart_indicator_browse_row_'), findsNothing);

      await closeMenu($);
    });

    patrolTest('clearing the search brings the list back', ($) async {
      await _openBrowser($);
      await _searchFor($, 'zzzz-no-such-indicator');

      await _searchFor($, '');

      expect(findByKeyPrefix('chart_indicator_browse_row_'), findsWidgets);

      await closeMenu($);
    });

    patrolTest('the tab counts do not change while searching', ($) async {
      await _openBrowser($);
      final before = _count($, _allTab);

      await _searchFor($, 'sma');

      expect(_count($, _allTab), before);

      await closeMenu($);
    });
  });
}
