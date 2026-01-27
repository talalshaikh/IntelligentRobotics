Product Requirements Document

FX Deadband Volatility EA for MetaTrader 5

Version: 1.1
Audience: Algorithmic developers, quant developers, QA engineers
Target platform: MetaTrader 5 (MQL5)
Primary instruments: Spot FX majors and liquid crosses
Primary goal: Risk controlled trading using deadband filters and volatility scaled exposure
Note: This is a software specification, not investment advice.

⸻

1. Purpose

Build an MT5 Expert Advisor that trades Forex using a modular pipeline:
	1.	Identify market balance zones where edge is low (deadbands)
	2.	Block trading inside those zones
	3.	When trading is allowed, size positions using inverse volatility scaling
	4.	Enforce strict caps on exposure, spread, trading times, and daily losses
	5.	Keep signal generation as a plug in module, with a simple internal implementation for phase 1

The EA must behave predictably in live trading and avoid common EA failure modes such as overtrading, trading during rollover, and trading during wide spreads.

⸻

2. Scope

In scope (Phase 1, all logic in EA)
	•	Data ingestion from MT5 terminal (rates, tick volume, bid ask, spread)
	•	Session handling (Asian, London, New York, rollover window)
	•	VWAP proxy calculation (tick volume weighted)
	•	Range and mid range calculations
	•	Equilibrium detection using compression and overlap proxies
	•	Deadband engine with hard no trade decisions
	•	Volatility forecast using ATR or realized volatility
	•	Inverse volatility position scaling
	•	Execution guards (spread, volatility shock, trade frequency)
	•	Order placement and position management (SL, TP, time stop)
	•	Logging and audit trail
	•	Strategy Tester compatibility (no external services required)

Out of scope (Phase 1)
	•	Python microservice integration
	•	ONNX inference inside MT5
	•	News calendar ingestion inside EA
	•	Portfolio optimization across symbols

Phase 2 (planned extension, not implemented now)
	•	External volatility forecast and regime scoring (Python or ONNX)
	•	Soft deadbands using penalty scaling
	•	Multi symbol portfolio level exposure control

⸻

3. Definitions and Concepts

3.1 Deadband orule

A deadband is a region where the system does not trade because expected directional edge is low and noise dominates.

3.2 VWAP Proxy

Forex has no centralized volume. We approximate VWAP using tick volume:
	•	TypicalPrice = (High + Low + Close) / 3
	•	VWAP_proxy = Sum(TypicalPrice * TickVolume) / Sum(TickVolume)

3.3 Mid range equilibrium

Given a defined range High and Low, the midpoint is:
	•	RangeMid = (RangeHigh + RangeLow) / 2
Trading near the midpoint is often chop.

3.4 Equilibrium detection

Equilibrium is identified via:
	•	Compression: narrow price range relative to ATR
	•	Overlap: large overlap of candle ranges across bars

⸻

4. User Stories

Trading operator
	•	I can attach the EA to a chart, configure inputs, and run it on a VPS.
	•	I can see why a trade did or did not happen.
	•	I can limit risk per trade, max daily loss, and max spread.
	•	I can backtest and see consistent behavior between tester and live.

Developer
	•	I can replace signal generation without touching risk logic.
	•	I can unit test market state calculations.
	•	I can replay decisions from logs to debug.

QA
	•	I can validate that deadbands block trades as designed.
	•	I can validate exposure caps and daily kill switch under adverse conditions.
	•	I can validate that the EA never uses future bars.

⸻

5. Product Requirements

5.1 Functional requirements

FR 1: New bar decision cycle
	•	The EA must run decision logic once per new bar on a configured timeframe (default M5 or M15).
	•	No trade decisions on every tick, except for position management safety checks (optional).

FR 2: Data integrity
	•	All indicators and computations must use confirmed closed bars only.
	•	Bar index 0 (forming bar) must not drive entries.

FR 3: Deadband filtering
	•	The EA must compute three deadbands:
	1.	VWAP band
	2.	Mid range band
	3.	Equilibrium state filter
	•	If any deadband blocks trading, the EA must not open a new position.

FR 4: Volatility sizing
	•	The EA must compute a volatility forecast using ATR or realized volatility.
	•	Position size must scale inversely with volatility forecast.
	•	Position size must respect broker constraints (min lot, step, max lot).

FR 5: Risk constraints
	•	The EA must enforce:
	•	Max risk per trade (percent equity or fixed)
	•	Max concurrent trades per symbol
	•	Max total lots per symbol
	•	Daily loss limit (equity or balance based)
	•	Max trades per day
	•	Cooldown period after a loss streak (configurable)

FR 6: Execution guards
	•	The EA must refuse entries when:
	•	Spread exceeds max spread threshold
	•	Time is within rollover window
	•	Recent volatility shock bar exceeds threshold
	•	Trade frequency rules block (one trade per bar, cooldown)
	•	The EA must log the reason.

FR 7: Order placement
	•	Market orders only in Phase 1.
	•	All orders must include SL and TP at entry if broker allows, otherwise set immediately after fill.
	•	Slippage limit must be configurable.

FR 8: Position management
	•	The EA must support:
	•	Fixed SL based on ATR multiple or structure distance
	•	Fixed TP based on R multiple or ATR multiple
	•	Time stop exit after N bars if trade stagnates
	•	Optional break even move after profit threshold

FR 9: Logging
	•	The EA must create an audit record for every decision cycle:
	•	Market state values
	•	Deadband flags
	•	Risk sizing values
	•	Entry decision outcome and reason
	•	Order ticket if trade executed

⸻

5.2 Nonfunctional requirements

NFR 1: Deterministic behavior
Given identical price series and settings, the EA must produce identical signals in Strategy Tester.

NFR 2: Performance
	•	Computation per bar must be bounded and efficient.
	•	No heavy loops over large history on every bar. Use cached rolling sums where possible.

NFR 3: Reliability
	•	Handle trade server errors and retry within limits.
	•	Fail safe mode on repeated errors, stop trading and log.

NFR 4: Maintainability
	•	Modular code structure with clear interfaces.
	•	No duplicated indicator computations across modules.

⸻

6. System Architecture

6.1 Modules and Responsibilities
	1.	BarClock
	•	Detect new bar on decision timeframe
	•	Prevent multiple evaluations per bar
	2.	DataManager
	•	Fetch OHLCV arrays via CopyRates
	•	Provide bid ask spread
	•	Provide symbol properties (point size, lot step, tick value)
	3.	SessionManager
	•	Determine session label for current time
	•	Determine rollover window block
	•	Track daily reset boundaries
	4.	MarketStateEngine
	•	Compute VWAP proxy and VWAP band
	•	Compute range high low and mid range band
	•	Compute equilibrium flag (compression and overlap)
	5.	DeadbandEngine
	•	Combine deadband rules into a single TradeAllowed boolean
	•	Return block reason codes
	6.	VolatilityEngine
	•	Compute ATR and optional realized volatility
	•	Provide VolForecast and VolTarget scaling factor
	7.	RiskEngine
	•	Compute stop distance
	•	Compute lot size from risk percent
	•	Apply inverse volatility scaling
	•	Enforce caps and daily risk rules
	8.	SignalEngine
	•	Phase 1 internal signal (simple trend or breakout)
	•	Outputs direction and confidence
	9.	ExecutionEngine
	•	Spread and slippage guards
	•	Send market orders and confirm fills
	•	Apply magic number and comment tags
	10.	PositionManager

	•	Track open positions for this symbol and magic
	•	Apply time stop and optional break even
	•	Emergency flatten on daily kill switch

	11.	Logger

	•	Write CSV logs
	•	Optional Print debugging

⸻

7. Data Model and Interfaces

7.1 Core structures (suggested)

DecisionContext
	•	symbol
	•	timeframe
	•	server_time
	•	bar_time (last closed bar time)
	•	bid, ask, spread_points
	•	arrays: open[], high[], low[], close[], volume[]
	•	atr_value
	•	vwap_proxy
	•	vwap_upper, vwap_lower
	•	range_high, range_low, range_mid
	•	mid_upper, mid_lower
	•	compression_ratio
	•	overlap_score
	•	is_equilibrium
	•	session_id
	•	is_rollover_block

SignalOutput
	•	direction: +1 long, -1 short, 0 none
	•	confidence: 0 to 1
	•	reason_code

RiskPlan
	•	trade_allowed boolean
	•	block_reason_code
	•	stop_points
	•	takeprofit_points
	•	vol_forecast
	•	position_scale
	•	lots_final

⸻

8. Algorithms and Logic Specifications

8.1 Timeframe and bar usage
	•	Decision timeframe input: TF_DECISION (default M15 recommended for stability)
	•	Use bars index 1..N, where index 1 is last closed bar.
	•	Avoid using index 0 for entry signals.

8.2 VWAP proxy

Compute over an anchored window.

Anchor options
	•	Daily anchored: from broker day start (00:00 server time)
	•	Session anchored: from configured session start

VWAP formula
	•	TypicalPrice[i] = (High[i] + Low[i] + Close[i]) / 3
	•	VWAP = Sum(TypicalPrice[i] * Volume[i]) / Sum(Volume[i])

Implementation
	•	Phase 1 can compute over the last N bars within the session window.
	•	Optimize with rolling sums when using rolling window rather than anchored from day start.

8.3 VWAP deadband
	•	BandWidth = k_vwap * ATR_ref
	•	VWAP_lower = VWAP - BandWidth
	•	VWAP_upper = VWAP + BandWidth
	•	If Close[1] is within [lower, upper], VWAP deadband blocks trading.

ATR_ref timeframe can be TF_ATR (default same as decision timeframe).

8.4 Range and mid range deadband

Range modes
	1.	Asian range: high and low between AsiaStart and AsiaEnd
	2.	Previous day range: high and low from prior day
	3.	Rolling bars range: high and low of last N bars

Mid range band
	•	RangeMid = (RangeHigh + RangeLow) / 2
	•	BandWidth = k_mid * ATR_ref
	•	Mid_lower = RangeMid - BandWidth
	•	Mid_upper = RangeMid + BandWidth
	•	If Close[1] within [Mid_lower, Mid_upper], mid deadband blocks trading.

8.5 Equilibrium detection

Compression ratio
	•	RollingRange = HighestHigh(N_eq) - LowestLow(N_eq)
	•	CompressionRatio = RollingRange / ATR_ref

Overlap score (simple proxy)
For bars i=1..N_eq:
	•	Intersection = max(0, min(High[i], High[i+1]) - max(Low[i], Low[i+1]))
	•	Union = max(High[i], High[i+1]) - min(Low[i], Low[i+1])
	•	Overlap_i = Intersection / Union if Union > 0
	•	OverlapScore = average(Overlap_i)

Equilibrium rule
	•	IsEquilibrium = (CompressionRatio < compression_threshold) AND (OverlapScore > overlap_threshold)

Equilibrium deadband
	•	If IsEquilibrium is true, block all new entries.

8.6 Deadband combination

Hard rule in Phase 1:
	•	TradeAllowed = not (VWAP_block OR Mid_block OR Equilibrium_block OR Rollover_block)

Log the first matching block reason and also a bitmask of all reasons.

⸻

9. Signal Engine (Phase 1 internal)

The signal engine is a placeholder that produces direction with minimal parameters. It must be replaceable.

9.1 Requirements for the signal engine
	•	Must output direction only on closed bars.
	•	Must not open trades if confidence below min threshold.
	•	Must support long only, short only, or both.

9.2 Suggested Phase 1 signals

Pick one and implement cleanly:

Option A: Trend filter plus breakout
	•	Trend = EMA_fast above EMA_slow
	•	Entry long when Close[1] breaks above highest high of last N_break bars
	•	Entry short when Close[1] breaks below lowest low of last N_break bars

Option B: Simple momentum
	•	Returns over N bars
	•	Long if return > threshold, short if return < negative threshold

Confidence can be a normalized distance measure, bounded 0 to 1.

⸻

10. Volatility Engine

10.1 ATR based volatility

Use iATR on TF_ATR, computed on closed bar.
	•	ATR_value = ATR(period, shift=1)

10.2 Volatility target and scaling
	•	PositionScaleRaw = VolTarget / max(VolForecast, VolFloor)
	•	Clamp PositionScaleRaw to [ScaleMin, ScaleMax]

Defaults:
	•	VolTarget can be an ATR value target or a normalized target set by calibration.
	•	VolFloor prevents division by near zero.

⸻

11. Risk Engine

11.1 Stop loss and take profit

Stop and take profit computed in points.

Stop options
	•	ATR stop: StopPoints = ATR_value * SL_ATR_Mult / Point
	•	Structure stop: last swing low or high plus buffer (optional in Phase 1)

Take profit
	•	R multiple: TPPoints = StopPoints * R_multiple
	•	ATR multiple: TPPoints = ATR_value * TP_ATR_Mult / Point

11.2 Risk based lot sizing

Compute risk money:
	•	RiskMoney = Equity * RiskPercent

Compute value per point per lot:
	•	Use SymbolInfoDouble(SYMBOL_TRADE_TICK_VALUE) and SYMBOL_TRADE_TICK_SIZE mapping to point value.
	•	Developers must handle broker quoting differences (5 digit, 3 digit).

LotsBase:
	•	LotsBase = RiskMoney / (StopPoints * MoneyPerPointPerLot)

Apply volatility scaling:
	•	LotsScaled = LotsBase * PositionScale

Apply caps and rounding:
	•	Round to lot step
	•	Enforce min lot and max lot
	•	Enforce MaxLotsPerSymbol
	•	Enforce MaxConcurrentTrades

11.3 Daily risk controls
	•	Daily loss limit based on equity drawdown from start of day:
	•	DayStartEquity stored at day boundary
	•	If Equity < DayStartEquity * (1 - DailyLossLimitPct), stop opening new trades
	•	Optional flatten existing positions
	•	Trade count limit:
	•	If TradesToday >= MaxTradesPerDay, block
	•	Loss streak cooldown:
	•	If consecutive losses >= LossStreakLimit, block for CooldownBars

⸻

12. Execution Engine

12.1 Spread guard
	•	SpreadPoints = (Ask - Bid) / Point
	•	Block entries if SpreadPoints > MaxSpreadPoints

12.2 Volatility shock guard

Block entries if last bar range is too large:
	•	BarRangePoints = (High[1] - Low[1]) / Point
	•	If BarRangePoints > ShockMult * ATR_points, block

12.3 Rollover guard

Block entries during rollover window (configurable):
	•	Example 10 minutes before and after broker day close

12.4 One trade per bar
	•	Store LastTradeBarTime
	•	If LastTradeBarTime == current closed bar time, block

12.5 Order sending requirements
	•	Market order with deviation limit
	•	SL and TP specified at entry if possible
	•	If order fills without SL or TP, set immediately with OrderSend modification

12.6 Error handling
	•	Handle common errors: invalid stops, off quotes, requotes, market closed, trade context busy
	•	Retry limited times with short delay logic that is safe in MQL5 event model
	•	After repeated failures, set FailSafeStopTrading flag for the day and log

⸻

13. Position Management

13.1 Time stop

If position open for more than N_bars and unrealized profit has not reached a minimum threshold, close.

Rules:
	•	BarsOpen computed from open time to current bar count on decision timeframe
	•	Minimum excursion threshold can be ATR fraction

13.2 Break even option

When profit exceeds BE_trigger_R * initial risk:
	•	Move SL to entry plus BE_buffer_points
	•	Only once per trade

13.3 Session based management

Optional:
	•	Close or reduce positions near end of New York session
	•	No new trades late session

⸻

14. Configuration Parameters

Below is a recommended input set. Developers can group with prefixes for readability.

14.1 General
	•	MagicNumber
	•	TradeComment
	•	TF_DECISION (M5, M15, H1)
	•	MaxSlippagePoints
	•	AllowLong, AllowShort

14.2 Deadbands
	•	EnableVWAPDeadband
	•	VWAP_Mode: DailyAnchor, SessionAnchor, RollingBars
	•	VWAP_LookbackBars (if rolling)
	•	VWAP_k_ATR
	•	EnableMidDeadband
	•	RangeMode: Asian, PreviousDay, RollingBars
	•	RangeLookbackBars
	•	Mid_k_ATR
	•	EnableEquilibriumDeadband
	•	Eq_LookbackBars
	•	Eq_CompressionThreshold
	•	Eq_OverlapThreshold

14.3 Volatility and sizing
	•	TF_ATR
	•	ATR_Period
	•	RiskPercentPerTrade
	•	VolTarget
	•	VolFloor
	•	ScaleMin
	•	ScaleMax

14.4 Stops and exits
	•	SL_Mode: ATR, FixedPoints
	•	SL_ATR_Mult
	•	TP_Mode: RMultiple, ATR
	•	R_Multiple
	•	TP_ATR_Mult
	•	TimeStop_Enable
	•	TimeStop_Bars
	•	TimeStop_MinProfitPoints
	•	BreakEven_Enable
	•	BreakEven_Trigger_R
	•	BreakEven_BufferPoints

14.5 Guards and limits
	•	MaxSpreadPoints
	•	ShockMult
	•	MaxTradesPerDay
	•	MaxConcurrentTrades
	•	MaxLotsPerSymbol
	•	DailyLossLimitPct
	•	LossStreakLimit
	•	CooldownBars

14.6 Sessions
	•	UseSessionFilter
	•	AsiaStart, AsiaEnd
	•	LondonStart, LondonEnd
	•	NYStart, NYEnd
	•	RolloverStart, RolloverEnd

⸻

15. Logging and Audit Requirements

15.1 Log format

CSV row per decision bar, plus extra row for each executed trade.

Fields:
	•	timestamp_server
	•	symbol
	•	timeframe
	•	session_id
	•	spread_points
	•	atr_points
	•	vwap
	•	vwap_lower
	•	vwap_upper
	•	range_high
	•	range_low
	•	range_mid
	•	mid_lower
	•	mid_upper
	•	compression_ratio
	•	overlap_score
	•	is_equilibrium
	•	deadband_flags_bitmask
	•	trade_allowed
	•	signal_direction
	•	signal_confidence
	•	lots_final
	•	sl_points
	•	tp_points
	•	decision_reason_code
	•	order_ticket if any

15.2 Reason codes

Use stable numeric or enum codes. Example:
	•	10 VWAP_DEADBAND
	•	11 MID_DEADBAND
	•	12 EQUILIBRIUM_BLOCK
	•	13 ROLLOVER_BLOCK
	•	20 SPREAD_BLOCK
	•	21 SHOCK_BLOCK
	•	30 DAILY_LOSS_BLOCK
	•	31 TRADE_COUNT_BLOCK
	•	32 COOLDOWN_BLOCK
	•	40 SIGNAL_NONE
	•	41 SIGNAL_LOW_CONF
	•	50 ORDER_SENT
	•	51 ORDER_FAILED

⸻

16. Testing Plan

16.1 Unit style tests inside MQL5

Implement debug functions callable in Strategy Tester visual mode:
	•	VWAP calculation sanity checks on synthetic data
	•	Range and mid calculations
	•	Compression and overlap scoring
	•	Lot sizing with known inputs

16.2 Strategy Tester scenarios

Run on at least:
	•	EURUSD, GBPUSD, USDJPY
	•	One trending period, one choppy period
	•	Both fixed spread and real ticks

Test cases:
	1.	Deadbands enabled, signal forced to trade every bar
Expected: trade count drops sharply, trades only outside bands
	2.	Spread widened artificially
Expected: entries blocked with SPREAD_BLOCK
	3.	Volatility shock bars
Expected: entries blocked with SHOCK_BLOCK
	4.	Daily loss limit reached
Expected: no new trades, optional flatten
	5.	Broker min stop distance edge
Expected: EA adjusts or blocks, logs ORDER_FAILED with invalid stops code

16.3 Walk forward validation
	•	Split history into rolling windows
	•	Keep parameters fixed across windows
	•	Validate that deadband behavior remains stable

⸻

17. Acceptance Criteria

The EA is accepted for Phase 1 when:
	1.	It never uses future bars for entry decisions.
	2.	It blocks trades inside VWAP band, mid band, and equilibrium state exactly as specified.
	3.	It sizes positions using risk percent and inverse volatility scaling, respecting all broker limits.
	4.	It respects spread, shock, rollover, and trade frequency guards.
	5.	It produces complete logs for every decision bar and every trade.
	6.	It compiles cleanly with no warnings and runs in Strategy Tester without external dependencies.

⸻

18. Implementation Notes for the Team

18.1 Recommended file layout
	•	EA main file: FXDeadbandEA.mq5
	•	Modules in include folder:
	•	BarClock.mqh
	•	DataManager.mqh
	•	SessionManager.mqh
	•	MarketStateEngine.mqh
	•	DeadbandEngine.mqh
	•	VolatilityEngine.mqh
	•	RiskEngine.mqh
	•	SignalEngine.mqh
	•	ExecutionEngine.mqh
	•	PositionManager.mqh
	•	Logger.mqh

18.2 State and caching
	•	Cache indicator handles (ATR, EMAs) and reuse.
	•	Cache rolling sums for VWAP if using rolling window.
	•	Avoid repeated CopyRates calls per module. Pull once per bar and distribute arrays.

18.3 Future integration points

Even though Phase 1 is fully internal, keep interfaces ready:
	•	IVolatilityProvider with method GetVolForecast(ctx)
	•	ISignalProvider with method GetSignal(ctx)
	•	IMarketStateProvider with method Update(ctx)
This makes later Python or ONNX integration low effort.

⸻

19. Deliverables
	1.	Source code repository with the module structure above
	2.	Default parameter set for M15 EURUSD and M15 GBPUSD
	3.	Strategy Tester report templates and scripts
	4.	Log file specification and sample logs
	5.	Developer documentation explaining each reason code and parameter

