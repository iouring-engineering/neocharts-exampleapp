// Vendored verbatim from the SDK's web/neocharts-host.d.ts; refresh it on each SDK release.
// Type declarations for the NeoCharts web SDK's host contract.
//
// The bundle ships `neocharts.js`. Load only that script, then call
// `neoCharts.mount(element, host, options)`. Payload shapes (orders,
// positions, candles, ...): https://docs-neocharts.iouring.com/docs/quick-start/web
//
// - Load `neocharts.js` as a classic `<script src>`, not a module or a
//   bundler import, or it throws at load time.
// - If you inject the script with JS, wait for its `onload` before calling
//   `neoCharts.mount`. Nothing is queued before the script has run.
// - A `?v=` query on `neocharts.js` is not carried to the engine files it
//   loads.
// - A boot failure before the engine starts (a file that did not load)
//   rejects `mount`, and the next `mount` retries. A failure after the
//   engine started stays until the page reloads.
// - Loading `neocharts.js` a second time is a no-op.
//
// Every host method takes positional arguments and, unless noted, takes and
// returns JSON strings.

/** A symbol as the host sends it; only `id` is required. */
export interface NeoChartsSymbol {
  id: string
  name?: string
  exchange?: string
  segment?: 'EQ' | 'FUT' | 'OPT' | 'CD' | 'COM' | ''
  lotSize?: number
  precision?: number
  tickSize?: number
  expiry?: string
  strike?: string
  optType?: string
  undID?: string
  weekly?: string
  description?: string
  trdUnit?: string
}

/**
 * One tab of the symbol search popup's segmented default list (e.g.
 * "Index", "Commodity", "Stocks"). `key` is a stable id, never shown, so a
 * renamed or localized `label` never disturbs anything keyed on it.
 */
export interface NeoChartsSymbolSegment {
  key: string
  label: string
  symbols: NeoChartsSymbol[]
}

/** One exchange's trading calendar, in its own time zone. */
export interface NeoChartsMarketTiming {
  /** An IANA zone, e.g. `Asia/Kolkata`. */
  timezone: string
  /** Index 0 = Monday ... 6 = Sunday; each day's `"HHMM-HHMM"` ranges. */
  sessions: string[][]
  /** Closed dates, `"YYYYMMDD"`. */
  holidays: string[]
  /** `"YYYYMMDD"` to that day's ranges, replacing its weekday's. */
  special: { [date: string]: string[] }
}

/**
 * The JSON string `init()` resolves, the same as native.
 * Web ignores `capabilities`, `pnlTab`, `defaultOrientation` and
 * `defaultLayout`.
 */
export interface NeoChartsSession {
  /** `exchange` is required: it picks the market timing. */
  initialSymbol: NeoChartsSymbol & { exchange: string }
  /** Must not be blank. */
  storageKey: string
  /**
   * Keyed by exchange, matched case-insensitively; MUST include
   * `initialSymbol.exchange`.
   */
  marketTimings: { [exchange: string]: NeoChartsMarketTiming }
  isMarketOrderSupported?: boolean
  /**
   * The interval picker's chips, as resolution strings: `"1"`, `"5"`,
   * `"60"` (minutes), `"1D"`, `"1W"`, `"1M"`. Absent or empty shows none.
   */
  supportedResolutions?: string[]
  /**
   * What `loadData` serves, same format. Other intervals are merged from
   * these within a family (intraday / daily-and-up), else disabled; absent
   * or empty loads nothing.
   */
  nativeResolutions?: string[]
  /** Dropping a dragged order, SL or target line modifies it with no pad. */
  directModify?: boolean
  /** An order, SL or target tag's close button cancels with no confirm. */
  directCancel?: boolean
  /**
   * The position tag's Exit Mkt, when a GTT pair covers the position, cancels
   * that pair and exits with no prompt.
   */
  directExitOco?: boolean
  /**
   * The stop-loss / target pad shows only Trigger, with no Price field. A leg
   * placed from it, or whose trigger the user changes in a modify, is sent
   * with `price` equal to `triggerPrice`; an untouched leg is re-sent as it was.
   */
  slTpTriggerOnly?: boolean
  /**
   * Keyboard shortcuts on the focused chart. Default `true`;
   * `false` turns every shortcut off.
   */
  keyboardShortcuts?: boolean
  /**
   * A buy/sell arrow on the candle of each of the symbol's completed orders.
   * Default `false`.
   */
  tradeMarkers?: boolean
  /**
   * Shows the bar replay button. Default `false`; `true` offers replay when
   * the license also includes it.
   */
  replayChartEnabled?: boolean
  /**
   * Shows the right dock's Option Chain button. Default `true`; `false` hides
   * it, though a click on a tile's name still opens the option chain there.
   */
  showOptionChainInDock?: boolean
  /**
   * Shows the right dock's Alerts button. Default `true`; `false` hides it.
   */
  showAlertsInDock?: boolean
  /**
   * Shows the terminal's bottom "My Account" pane (Positions, Orders, GTT
   * Orders). Default `true`; `false` hides it and the tile grid takes its
   * height.
   */
  showMyAccount?: boolean
  /**
   * The layout the terminal opens in until the user picks one (their pick is
   * saved and wins). Omit for `underlyingCallPut`. `multi` and
   * `underlyingCallPut` open on two tiles, `callPut` on two, and
   * `underlyingCallAndPut` / `callUnderlyingPut` on three. Anything but
   * `multi` needs an option chain and the scalper layout in the license,
   * else it opens as `multi`.
   */
  defaultTerminalLayout?:
    | 'multi'
    | 'underlyingCallPut'
    | 'underlyingCallAndPut'
    | 'callPut'
    | 'callUnderlyingPut'
  /**
   * The OI Change tab's lookback chips, in order. `minutes: null` is the
   * full-day window. An entry with non-positive minutes or a blank label, or
   * a repeat of a window already listed, is skipped. Omit it, or send `[]`,
   * to hide the row and use Full Day.
   */
  oiChangeIntervals?: { minutes: number | null; label: string }[]
  /**
   * Keyed by segment (`EQ`, `FUT`, `OPT`, `CD`, `COM`). `values` must be
   * non-empty and contain `default`; a segment that breaks this, or an
   * unknown one, is skipped and logged.
   */
  productTypes?: { [segment: string]: { values: string[]; default: string } }
  /** The spot indices; never tradable. Absent or null is none. */
  indexSymbols?: NeoChartsSymbol[]
  /**
   * Tabs the symbol search popup's default, empty-query list groups into.
   * Absent or empty hides the tabs and falls back to `indexSymbols`, the
   * flat default list.
   */
  symbolSegments?: NeoChartsSymbolSegment[]
  /**
   * The built-in screens the host replaces with its own; each name must be a
   * method on the host object (`NeoChartsWidgetOverrides`). Web honors only
   * `onOpenOptionChain` and `onOpenAlerts`; any other name is ignored. A declared name the host
   * object lacks is logged, and calls to it fail.
   */
  widgetOverrides?: (keyof NeoChartsWidgetOverrides)[]
}

/** What a fire-and-forget method may return; a rejection is only logged. */
export type NeoChartsFireAndForget = void | Promise<unknown>

/** Required methods. */
export interface NeoChartsHost {
  /** Resolves a JSON `NeoChartsSession`. */
  init(): Promise<string>
  loadData(
    symbolId: string,
    from: number,
    to: number,
    intervalSeconds: number,
    requiredBars: number,
  ): Promise<string | null>
  /** Each call replaces the subscribed set. */
  subscribeMarketData(symbolIds: string[]): void
  /** `layout` is where the search was opened, so results can be filtered. */
  searchSymbols(
    query: string,
    layout: 'singleChart' | 'indexCallPut' | 'callPut',
  ): Promise<string | null>
  /** Contracts only, no side effects. */
  optionChain(underlyingId: string): Promise<string | null>
  futures(underlyingId: string): Promise<string | null>
  /** Total: an underlying returns itself. */
  underlyingOf(symbolId: string): Promise<string>
  /**
   * The order pad's margin preview. `request` is JSON
   * `{action, lots, ltp, symbolId, productType?}`; resolve a JSON number, or
   * null or blank to show none for this order.
   */
  marginFor(request: string): Promise<string | null>
  /**
   * The order pad's brokerage preview. `request` is JSON
   * `{action, quantity, price, symbolId, productType?}`; resolve as
   * `marginFor`.
   */
  brokerageFor(request: string): Promise<string | null>
  /** JSON `'true'` allows trading `symbolId`; anything else blocks it. */
  isTradingEnabled(symbolId: string): Promise<string>
  placeOrder(params: string): NeoChartsFireAndForget
  modifyOrder(params: string): NeoChartsFireAndForget
  cancelOrder(orderId: string): NeoChartsFireAndForget
  groupAdjustOrders(request: string): NeoChartsFireAndForget
}

// Optional groups: implement all of a group's methods or none of them; a
// partial group is disabled with a console warning. Groups are read from the
// host object when `mount` is called, before `init()` runs, so methods added
// during `init()` are ignored.

export interface NeoChartsOco {
  placeOcoOrder(params: string): NeoChartsFireAndForget
  modifyOcoOrder(params: string): NeoChartsFireAndForget
  cancelOcoOrder(groupId: string): NeoChartsFireAndForget
}

export interface NeoChartsAlerts {
  createAlert(params: string): NeoChartsFireAndForget
  modifyAlert(params: string): NeoChartsFireAndForget
  deleteAlert(alertId: string): NeoChartsFireAndForget
}

export interface NeoChartsOiAnalytics {
  oiAnalysis(
    underlyingSymbolId: string,
    expiry: string,
    timeFrom: number,
    timeTo: number,
  ): Promise<string | null>
  oiChange(
    underlyingSymbolId: string,
    expiries: string[],
    timeFrom: number,
    timeTo: number,
  ): Promise<string | null>
  oi(underlyingSymbolId: string, expiries: string[]): Promise<string | null>
}

export interface NeoChartsIntradayAnalytics {
  pcrIntraday(underlyingId: string): Promise<string | null>
  atmStraddleIntraday(underlyingId: string): Promise<string | null>
  atmIvIntraday(underlyingId: string): Promise<string | null>
}

export interface NeoChartsOiIndicator {
  /**
   * The symbol's open interest over the same request `loadData` takes (so at
   * a `nativeResolutions` interval), as a JSON array
   * `[[timeMs, openInterest], ...]`, oldest first. Resolve `'[]'` (or null)
   * for a symbol with no OI.
   */
  openInterestHistory(
    symbolId: string,
    from: number,
    to: number,
    intervalSeconds: number,
    requiredBars: number,
  ): Promise<string | null>
}

export interface NeoChartsFunds {
  fetchFunds(): Promise<string | null>
}

export interface NeoChartsTopOptions {
  fetchTopOptions(underlyingId: string): Promise<string | null>
}

export interface NeoChartsTradeHistory {
  /**
   * The account's executed orders placed between `timeFrom` and `timeTo`
   * (epoch ms, both inclusive), as a JSON array in the `neocharts:orders`
   * payload shape. Turns on Past Trades in bar replay.
   */
  tradeHistory(timeFrom: number, timeTo: number): Promise<string | null>
}

export interface NeoChartsClose {
  onClose(): void
}

/**
 * Screens the host can show instead of the chart's own; declare each in the
 * session's `widgetOverrides`. Web calls only `onOpenOptionChain` and `onOpenAlerts`.
 */
export interface NeoChartsWidgetOverrides {
  /**
   * Called when a chart's name or the dock's Option Chain button is clicked
   * (the button uses the active chart). `underlying` is the JSON symbol of
   * the charted contract's underlying (e.g. NIFTY). Show your option chain,
   * then resolve the picked contract as a JSON symbol, which that chart loads;
   * resolve null or blank if the user backs out.
   */
  onOpenOptionChain(underlying: string): Promise<string | null>
  /**
   * Called when the dock's Alerts button is clicked, instead of opening the
   * built-in Alerts panel. Show your own alerts screen.
   */
  onOpenAlerts(): NeoChartsFireAndForget
}

/** The host object: the core plus any optional groups. */
export type NeoChartsHostObject = NeoChartsHost &
  Partial<NeoChartsOco> &
  Partial<NeoChartsAlerts> &
  Partial<NeoChartsOiAnalytics> &
  Partial<NeoChartsIntradayAnalytics> &
  Partial<NeoChartsOiIndicator> &
  Partial<NeoChartsFunds> &
  Partial<NeoChartsTopOptions> &
  Partial<NeoChartsTradeHistory> &
  Partial<NeoChartsClose> &
  Partial<NeoChartsWidgetOverrides>

/**
 * Pushes: `CustomEvent<string>` (a JSON payload) dispatched ON THE MOUNT
 * ELEMENT. `ocoOrders` needs the OCO group, `alerts` the Alerts group; a
 * blank alerts `detail` is no event.
 */
export interface NeoChartsEventMap {
  'neocharts:marketData': CustomEvent<string>
  'neocharts:orders': CustomEvent<string>
  'neocharts:positions': CustomEvent<string>
  'neocharts:actionFeedback': CustomEvent<string>
  'neocharts:ocoOrders': CustomEvent<string>
  'neocharts:alerts': CustomEvent<string>
}

/** A `#RRGGBB` color per token; an omitted token keeps the built-in one. */
export interface NeoChartsColors {
  primary?: string
  onPrimary?: string
  onSecondary?: string
  surface?: string
  onSurface?: string
  surfaceContainer?: string
  surfaceContainerHigh?: string
  onSurfaceVariant?: string
  inverseSurface?: string
  onInverseSurface?: string
  outline?: string
  bullish?: string
  bearish?: string
  onBullish?: string
  onBearish?: string
  liveMarker?: string
}

export interface NeoChartsTheme {
  /** `null` or omitted follows the system. */
  brightness?: 'light' | 'dark' | null
  colors?: { light?: NeoChartsColors; dark?: NeoChartsColors }
}

/** A font family and its files, one per weight (400, 500, 600) or one variable font. */
export interface NeoChartsFont {
  family: string
  /** Paths resolve against the page; another origin needs CORS. */
  files: string[]
}

/**
 * A button in the chart's top bar, after the built-in left buttons, in
 * array order with a divider before each. An invalid item is skipped with a
 * console warning.
 */
export interface NeoChartsToolbarItem {
  /**
   * Label. At least one of `text` / `icon` is required. 12pt; wraps past
   * 64px, at most 2 lines, then ends in "…".
   */
  text?: string
  /** Inline SVG markup; `currentColor` takes the theme's icon colour. */
  icon?: string
  /** Shown on hover. */
  tooltip?: string
  /**
   * Runs synchronously inside the click, so `window.open` here is not
   * popup-blocked. Required unless `items` is given; a throw is logged.
   */
  onClick?: () => void
  /** Makes this a dropdown; the item's own `onClick` is then ignored. */
  items?: NeoChartsToolbarMenuItem[]
}

/** A dropdown entry; picking it runs `onClick` and closes the menu. */
export interface NeoChartsToolbarMenuItem {
  text: string
  icon?: string
  onClick: () => void
}

export interface NeoChartsMountOptions {
  /** A theme object or its JSON string. */
  theme?: NeoChartsTheme | string
  /** Read once per mount; the chart waits up to 3 s for it, then uses its built-in fonts. */
  font?: NeoChartsFont | string
  /** Defaults to `/neocharts-key.json` on the page origin. */
  licenseKeyUrl?: string
  /** Top-bar buttons, shown on the chart's first frame. */
  toolbar?: NeoChartsToolbarItem[]
}

export interface NeoChartsHandle {
  unmount(): void
  /** A theme object or its JSON string. */
  setTheme(theme: NeoChartsTheme | string): void
  /** Replaces all top-bar buttons; `[]` clears them. */
  setToolbar(items: NeoChartsToolbarItem[]): void
}

export interface NeoChartsGlobal {
  /**
   * Mounts a chart in `element`; rejects with `Error('NeoCharts: ...')`.
   *
   * One chart at a time: a new `mount` replaces the old one, and a mount
   * replaced before it is up resolves with a handle that does nothing. An
   * unusable `init`, or none within 10 s, shows "Chart couldn't start" and
   * rejects; that chart stays until the next `mount` or `neoCharts.unmount()`.
   * After unmount, pushes are ignored and no fire-and-forget calls (orders,
   * alerts, `subscribeMarketData`) are sent, so stop your own streams then. A
   * request already in flight may still reach the host; its answer is
   * dropped.
   */
  mount(
    element: HTMLElement,
    host: NeoChartsHostObject,
    options?: NeoChartsMountOptions,
  ): Promise<NeoChartsHandle>
  /** Removes the current chart, if any. */
  unmount(): void
}

declare global {
  interface Window {
    neoCharts: NeoChartsGlobal
  }
}
