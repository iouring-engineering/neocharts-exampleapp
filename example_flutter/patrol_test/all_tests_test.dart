// Hand-written aggregator so the whole patrol_test suite runs as one
// continuous app session under `patrol develop` (single app launch, no
// relaunch between files or test cases — Orchestrator never enters the
// picture in develop mode). Not generated; safe to keep across runs.
//
// IMPORTANT: main() must stay synchronous (no `async`, no manual
// PlatformAutomator/PatrolBinding init) — this file is itself wrapped in a
// `group()` call by the outer auto-generated test_bundle.dart when used as
// a develop target, and group() callbacks must be synchronous.
// ignore_for_file: type=lint

import 'package:flutter_test/flutter_test.dart';

import 'alerts/alert_chart_marker_test.dart' as alerts__alert_chart_marker_test;
import 'alerts/alert_status_badge_test.dart' as alerts__alert_status_badge_test;
import 'alerts/create_alert_test.dart' as alerts__create_alert_test;
import 'alerts/delete_alert_test.dart' as alerts__delete_alert_test;
import 'alerts/modify_alert_test.dart' as alerts__modify_alert_test;
import 'analysis/analysis_tabs_test.dart' as analysis__analysis_tabs_test;
import 'analysis/oi_expiry_options_test.dart'
    as analysis__oi_expiry_options_test;
import 'analysis/oi_analysis_chart_test.dart'
    as analysis__oi_analysis_chart_test;
import 'analysis/oi_change_chart_test.dart' as analysis__oi_change_chart_test;
import 'analysis/pcr_chart_test.dart' as analysis__pcr_chart_test;
import 'analysis/price_and_atm_charts_test.dart'
    as analysis__price_and_atm_charts_test;
import 'benchmark_perf_test.dart' as benchmark_perf_test;
import 'chart_type_switching_test.dart' as chart_type_switching_test;
import 'chart_title_underlying_test.dart' as chart_title_underlying_test;
import 'chart_type_settings_test.dart' as chart_type_settings_test;
import 'crosshair_tooltip_test.dart' as crosshair_tooltip_test;
import 'custom_drawer_buttons_test.dart' as custom_drawer_buttons_test;
import 'theme_switching_test.dart' as theme_switching_test;
import 'custom_interval_test.dart' as custom_interval_test;
import 'drawing_tools_test.dart' as drawing_tools_test;
import 'funds_test.dart' as funds_test;
import 'indicator_dialogs_test.dart' as indicator_dialogs_test;
import 'indicator_settings_test.dart' as indicator_settings_test;
import 'indicator_tabs_test.dart' as indicator_tabs_test;
import 'indicator_templates_test.dart' as indicator_templates_test;
import 'indicator_toggling_test.dart' as indicator_toggling_test;
import 'interval_switching_test.dart' as interval_switching_test;
import 'layout_switching_test.dart' as layout_switching_test;
import 'legend_collapse_test.dart' as legend_collapse_test;
import 'main_chart_indicators_test.dart' as main_chart_indicators_test;
import 'option_chain_strikes_test.dart' as option_chain_strikes_test;
import 'option_chain_test.dart' as option_chain_test;
import 'order_preferences_controls_test.dart'
    as order_preferences_controls_test;
import 'order_preferences_test.dart' as order_preferences_test;
import 'orders/cancel_order_test.dart' as orders__cancel_order_test;
import 'orders/modify_order_test.dart' as orders__modify_order_test;
import 'orders/oco/oco_cancel_test.dart' as orders__oco__oco_cancel_test;
import 'orders/oco/oco_create_test.dart' as orders__oco__oco_create_test;
import 'orders/oco/oco_modify_test.dart' as orders__oco__oco_modify_test;
import 'orders/oco/oco_pad_legs_test.dart' as orders__oco__oco_pad_legs_test;
import 'orders/order_tag_edit_test.dart' as orders__order_tag_edit_test;
import 'orders/order_chart_marker_test.dart' as orders__order_chart_marker_test;
import 'orders/order_pad_margin_brokerage_test.dart'
    as orders__order_pad_margin_brokerage_test;
import 'orders/place_order_test.dart' as orders__place_order_test;
import 'performance/alerts_perf_test.dart' as performance__alerts_perf_test;
import 'performance/orders_perf_test.dart' as performance__orders_perf_test;
import 'performance/positions_perf_test.dart'
    as performance__positions_perf_test;
import 'performance/search_perf_test.dart' as performance__search_perf_test;
import 'pl_test.dart' as pl_test;
import 'positions/add_position_test.dart' as positions__add_position_test;
import 'positions/adjust_position_test.dart' as positions__adjust_position_test;
import 'positions/exit_position_test.dart' as positions__exit_position_test;
import 'positions/group_adjust/group_adjust_button_test.dart'
    as positions__group_adjust__group_adjust_button_test;
import 'positions/group_adjust/group_adjust_item_controls_test.dart'
    as positions__group_adjust__group_adjust_item_controls_test;
import 'positions/group_adjust/group_adjust_item_test.dart'
    as positions__group_adjust__group_adjust_item_test;
import 'positions/group_adjust/group_adjust_option_chain_test.dart'
    as positions__group_adjust__group_adjust_option_chain_test;
import 'positions/group_adjust/group_adjust_submit_test.dart'
    as positions__group_adjust__group_adjust_submit_test;
import 'positions/position_order_fields_test.dart'
    as positions__position_order_fields_test;
import 'positions/position_chart_drag_test.dart'
    as positions__position_chart_drag_test;
import 'positions/positions_list_test.dart' as positions__positions_list_test;
import 'range_switching_test.dart' as range_switching_test;
import 'replay_test.dart' as replay_test;
import 'requested_indicators_test.dart' as requested_indicators_test;
import 'search_override_test.dart' as search_override_test;
import 'subchart_indicators_test.dart' as subchart_indicators_test;
import 'viewport_zoom_reset_test.dart' as viewport_zoom_reset_test;
import 'symbol_search_segments_test.dart' as symbol_search_segments_test;
import 'symbol_search_test.dart' as symbol_search_test;
import 'trade_markers_test.dart' as trade_markers_test;
import 'top_options_rows_test.dart' as top_options_rows_test;
import 'top_options_test.dart' as top_options_test;
import 'trading_test.dart' as trading_test;
import 'uni_chart_test.dart' as uni_chart_test;

void main() {
  group('alerts.alert_chart_marker_test', alerts__alert_chart_marker_test.main);
  group('alerts.alert_status_badge_test', alerts__alert_status_badge_test.main);
  group('alerts.create_alert_test', alerts__create_alert_test.main);
  group('alerts.delete_alert_test', alerts__delete_alert_test.main);
  group('alerts.modify_alert_test', alerts__modify_alert_test.main);
  group('analysis.analysis_tabs_test', analysis__analysis_tabs_test.main);
  group(
    'analysis.oi_expiry_options_test',
    analysis__oi_expiry_options_test.main,
  );
  group(
    'analysis.oi_analysis_chart_test',
    analysis__oi_analysis_chart_test.main,
  );
  group('analysis.oi_change_chart_test', analysis__oi_change_chart_test.main);
  group('analysis.pcr_chart_test', analysis__pcr_chart_test.main);
  group(
    'analysis.price_and_atm_charts_test',
    analysis__price_and_atm_charts_test.main,
  );
  group('benchmark_perf_test', benchmark_perf_test.main);
  group('chart_type_switching_test', chart_type_switching_test.main);
  group('chart_title_underlying_test', chart_title_underlying_test.main);
  group('chart_type_settings_test', chart_type_settings_test.main);
  group('crosshair_tooltip_test', crosshair_tooltip_test.main);
  group('custom_drawer_buttons_test', custom_drawer_buttons_test.main);
  group('theme_switching_test', theme_switching_test.main);
  group('custom_interval_test', custom_interval_test.main);
  group('drawing_tools_test', drawing_tools_test.main);
  group('funds_test', funds_test.main);
  group('indicator_dialogs_test', indicator_dialogs_test.main);
  group('indicator_settings_test', indicator_settings_test.main);
  group('indicator_tabs_test', indicator_tabs_test.main);
  group('indicator_templates_test', indicator_templates_test.main);
  group('indicator_toggling_test', indicator_toggling_test.main);
  group('interval_switching_test', interval_switching_test.main);
  group('layout_switching_test', layout_switching_test.main);
  group('legend_collapse_test', legend_collapse_test.main);
  group('main_chart_indicators_test', main_chart_indicators_test.main);
  group('option_chain_strikes_test', option_chain_strikes_test.main);
  group('option_chain_test', option_chain_test.main);
  group(
    'order_preferences_controls_test',
    order_preferences_controls_test.main,
  );
  group('order_preferences_test', order_preferences_test.main);
  group('orders.cancel_order_test', orders__cancel_order_test.main);
  group('orders.modify_order_test', orders__modify_order_test.main);
  group('orders.oco.oco_cancel_test', orders__oco__oco_cancel_test.main);
  group('orders.oco.oco_create_test', orders__oco__oco_create_test.main);
  group('orders.oco.oco_modify_test', orders__oco__oco_modify_test.main);
  group('orders.oco.oco_pad_legs_test', orders__oco__oco_pad_legs_test.main);
  group('orders.order_tag_edit_test', orders__order_tag_edit_test.main);
  group('orders.order_chart_marker_test', orders__order_chart_marker_test.main);
  group(
    'orders.order_pad_margin_brokerage_test',
    orders__order_pad_margin_brokerage_test.main,
  );
  group('orders.place_order_test', orders__place_order_test.main);
  group('performance.alerts_perf_test', performance__alerts_perf_test.main);
  group('performance.orders_perf_test', performance__orders_perf_test.main);
  group(
    'performance.positions_perf_test',
    performance__positions_perf_test.main,
  );
  group('performance.search_perf_test', performance__search_perf_test.main);
  group('pl_test', pl_test.main);
  group('positions.add_position_test', positions__add_position_test.main);
  group('positions.adjust_position_test', positions__adjust_position_test.main);
  group('positions.exit_position_test', positions__exit_position_test.main);
  group(
    'positions.group_adjust.group_adjust_button_test',
    positions__group_adjust__group_adjust_button_test.main,
  );
  group(
    'positions.group_adjust.group_adjust_item_controls_test',
    positions__group_adjust__group_adjust_item_controls_test.main,
  );
  group(
    'positions.group_adjust.group_adjust_item_test',
    positions__group_adjust__group_adjust_item_test.main,
  );
  group(
    'positions.group_adjust.group_adjust_option_chain_test',
    positions__group_adjust__group_adjust_option_chain_test.main,
  );
  group(
    'positions.group_adjust.group_adjust_submit_test',
    positions__group_adjust__group_adjust_submit_test.main,
  );
  group(
    'positions.position_chart_drag_test',
    positions__position_chart_drag_test.main,
  );
  group(
    'positions.position_order_fields_test',
    positions__position_order_fields_test.main,
  );
  group('positions.positions_list_test', positions__positions_list_test.main);
  group('range_switching_test', range_switching_test.main);
  group('replay_test', replay_test.main);
  group('requested_indicators_test', requested_indicators_test.main);
  group('search_override_test', search_override_test.main);
  group('subchart_indicators_test', subchart_indicators_test.main);
  group('viewport_zoom_reset_test', viewport_zoom_reset_test.main);
  group('symbol_search_segments_test', symbol_search_segments_test.main);
  group('symbol_search_test', symbol_search_test.main);
  group('trade_markers_test', trade_markers_test.main);
  group('top_options_rows_test', top_options_rows_test.main);
  group('top_options_test', top_options_test.main);
  group('trading_test', trading_test.main);
  group('uni_chart_test', uni_chart_test.main);
}
