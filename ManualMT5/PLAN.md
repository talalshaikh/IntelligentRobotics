# TradingView Chart Analysis & Automated Trading System

## Overview
Build a Python-based automated trading decision system that:
1. Navigates to TradingView charts with automated login
2. Captures screenshots across multiple timeframes (1M, 5M, 15M, 1H)
3. Sends screenshots to GPT-5 via OpenAI API for analysis
4. Implements intelligent wait/retry loop when GPT says "WAIT"
5. Executes trades automatically via MT5 Python API

## Architecture

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                           TRADINGVIEW AUTOMATION                              │
│                                                                               │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐   │
│  │  Playwright │───►│  Navigate   │───►│  Switch TF  │───►│  Capture    │   │
│  │  Browser    │    │  + Login    │    │  1M/5M/15M  │    │  Screenshots│   │
│  └─────────────┘    └─────────────┘    └─────────────┘    └──────┬──────┘   │
│                                                                   │          │
└───────────────────────────────────────────────────────────────────┼──────────┘
                                                                    │
                                                                    ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│                              GPT-5 VISION ANALYSIS                            │
│                                                                               │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐                       │
│  │  Encode     │───►│  OpenAI API │───►│  Parse JSON │                       │
│  │  Base64     │    │  GPT-5 Vis  │    │  Response   │                       │
│  └─────────────┘    └─────────────┘    └──────┬──────┘                       │
│                                               │                               │
└───────────────────────────────────────────────┼───────────────────────────────┘
                                                │
                          ┌─────────────────────┼─────────────────────┐
                          │                     │                     │
                          ▼                     ▼                     ▼
                    ┌──────────┐          ┌──────────┐          ┌──────────┐
                    │   BUY    │          │   SELL   │          │   WAIT   │
                    └────┬─────┘          └────┬─────┘          └────┬─────┘
                         │                     │                     │
                         ▼                     ▼                     ▼
                    ┌──────────────────────────────┐          ┌──────────────┐
                    │      MT5 TRADE EXECUTION     │          │  Schedule    │
                    │   Open Position via Python   │          │  Wait Timer  │
                    └──────────────────────────────┘          │  (N minutes) │
                                                              └──────┬───────┘
                                                                     │
                                                              Loop back to
                                                              Screenshot Capture
```

## Project Structure

```
/Users/talalshaikh/Development/ManualMT5/
├── pyproject.toml              # Dependencies (playwright, openai, MetaTrader5)
├── .env                        # API keys & TradingView credentials (gitignored)
├── .env.example                # Template for environment variables
├── config/
│   ├── settings.py             # Pydantic Settings configuration
│   ├── symbols.yaml            # Symbol configs (EURUSD, GBPUSD, etc.)
│   └── prompts.yaml            # GPT analysis prompt templates
├── src/
│   ├── __init__.py
│   ├── main.py                 # CLI entry point
│   ├── browser/
│   │   ├── __init__.py
│   │   ├── tradingview.py      # TradingView automation (login, navigation)
│   │   ├── auth.py             # Credential management & auto-login
│   │   ├── screenshot.py       # Screenshot capture & encoding
│   │   └── selectors.py        # TradingView CSS selectors
│   ├── analysis/
│   │   ├── __init__.py
│   │   ├── openai_client.py    # OpenAI API client (GPT-5 vision)
│   │   ├── chart_analyzer.py   # Multi-timeframe analysis orchestration
│   │   └── response_parser.py  # Parse BUY/SELL/WAIT decisions
│   ├── trading/
│   │   ├── __init__.py
│   │   ├── mt5_connector.py    # MT5 Python API connection
│   │   ├── order_executor.py   # Place market/pending orders
│   │   └── position_manager.py # Monitor & manage open positions
│   ├── decision/
│   │   ├── __init__.py
│   │   ├── state_machine.py    # Decision flow states
│   │   ├── scheduler.py        # Wait period scheduling
│   │   └── loop_controller.py  # Main decision loop orchestration
│   ├── models/
│   │   ├── __init__.py
│   │   ├── decision.py         # TradingDecision Pydantic model
│   │   ├── trade.py            # TradeOrder, Position models
│   │   └── chart.py            # ChartScreenshot model
│   └── utils/
│       ├── __init__.py
│       ├── logging.py          # Structured logging + audit trail
│       ├── crypto.py           # Encrypt stored credentials
│       └── rate_limiter.py     # API rate limiting
├── logs/                       # Decision audit logs (JSONL)
├── screenshots/                # Captured chart images
├── cookies/                    # TradingView session cookies (encrypted)
└── tests/
    ├── test_browser.py
    ├── test_analysis.py
    ├── test_trading.py
    └── conftest.py
```

## Implementation Steps

### Phase 1: Project Setup & Configuration
**Files to create:**
- `pyproject.toml` - Dependencies
- `.env.example` - Environment template
- `config/settings.py` - Pydantic Settings class
- `config/symbols.yaml` - Symbol configurations
- `config/prompts.yaml` - GPT prompt templates

**Dependencies:**
```toml
[project]
dependencies = [
    "playwright>=1.40.0",
    "openai>=1.68.0",
    "MetaTrader5>=5.0.45",
    "pydantic>=2.9.0",
    "pydantic-settings>=2.0.0",
    "python-dotenv>=1.0.0",
    "pyyaml>=6.0.0",
    "cryptography>=42.0.0",  # For credential encryption
]
```

### Phase 2: TradingView Browser Automation
**Files to create:**
- `src/browser/tradingview.py` - Main browser controller
- `src/browser/auth.py` - Credential storage & auto-login
- `src/browser/screenshot.py` - Screenshot capture
- `src/browser/selectors.py` - TradingView CSS selectors

**Key functionality:**
```python
# Playwright async browser automation
class TradingViewBrowser:
    async def start(headless: bool = False)
    async def login(email: str, password: str)  # Auto-login with stored creds
    async def save_cookies()  # Persist session
    async def load_cookies()  # Restore session
    async def navigate_to_symbol(symbol: str)
    async def switch_timeframe(tf: str)  # "1", "5", "15", "60"
    async def capture_chart() -> bytes  # Element screenshot
    async def close()
```

**TradingView login flow:**
1. Check for saved cookies → restore session if valid
2. If no cookies or expired → navigate to login page
3. Fill email/password from encrypted storage
4. Handle 2FA if required (manual intervention)
5. Save cookies after successful login

### Phase 3: OpenAI GPT-5 Vision Integration
**Files to create:**
- `src/analysis/openai_client.py` - OpenAI API wrapper
- `src/analysis/chart_analyzer.py` - Multi-image analysis
- `src/analysis/response_parser.py` - JSON response parsing

**Key functionality:**
```python
class ChartAnalyzer:
    async def analyze(
        symbol: str,
        screenshots: list[ChartScreenshot]  # 4 images (1M, 5M, 15M, 1H)
    ) -> TradingDecision
```

**GPT-5 Vision API call structure:**
```python
response = client.chat.completions.create(
    model="gpt-5",  # Or latest vision model
    messages=[
        {"role": "system", "content": SYSTEM_PROMPT},
        {"role": "user", "content": [
            {"type": "text", "text": f"Analyze {symbol} charts..."},
            {"type": "image_url", "image_url": {"url": f"data:image/png;base64,{img1}"}},
            {"type": "image_url", "image_url": {"url": f"data:image/png;base64,{img2}"}},
            {"type": "image_url", "image_url": {"url": f"data:image/png;base64,{img3}"}},
            {"type": "image_url", "image_url": {"url": f"data:image/png;base64,{img4}"}},
        ]}
    ],
    response_format={"type": "json_object"},
    max_tokens=1000
)
```

**Expected JSON response schema:**
```json
{
    "decision": "BUY" | "SELL" | "WAIT",
    "confidence": 0-100,
    "reasoning": "Technical analysis explanation...",
    "wait_duration_minutes": 15,
    "entry_price": 1.0850,
    "stop_loss": 1.0820,
    "take_profit": 1.0920,
    "risk_reward_ratio": 2.3,
    "timeframe_alignment": "aligned" | "mixed" | "conflicting"
}
```

### Phase 4: MT5 Trade Execution
**Files to create:**
- `src/trading/mt5_connector.py` - MT5 connection management
- `src/trading/order_executor.py` - Order placement
- `src/trading/position_manager.py` - Position monitoring

**Key functionality:**
```python
class MT5Connector:
    def connect() -> bool
    def get_symbol_info(symbol: str) -> SymbolInfo
    def get_account_info() -> AccountInfo

class OrderExecutor:
    def place_market_order(
        symbol: str,
        direction: "BUY" | "SELL",
        lot_size: float,
        sl: float,
        tp: float
    ) -> TradeResult

    def calculate_lot_size(
        risk_percent: float,
        sl_pips: float
    ) -> float
```

**MT5 Python API usage:**
```python
import MetaTrader5 as mt5

# Initialize connection
mt5.initialize()

# Place order
request = {
    "action": mt5.TRADE_ACTION_DEAL,
    "symbol": "EURUSD",
    "volume": 0.1,
    "type": mt5.ORDER_TYPE_BUY,
    "price": mt5.symbol_info_tick("EURUSD").ask,
    "sl": 1.0820,
    "tp": 1.0920,
    "magic": 123456,
    "comment": "GPT-5 Signal",
}
result = mt5.order_send(request)
```

### Phase 5: Decision Loop & Scheduling
**Files to create:**
- `src/decision/state_machine.py` - State management
- `src/decision/scheduler.py` - Wait timer
- `src/decision/loop_controller.py` - Main orchestrator

**State machine flow:**
```
IDLE → CAPTURING → ANALYZING → [BUY/SELL → EXECUTING → COMPLETED]
                             → [WAIT → SCHEDULING → back to CAPTURING]
```

**Main decision loop:**
```python
async def run_decision_loop(symbol: str, timeframes: list[str]):
    while iteration < MAX_ITERATIONS:
        # 1. Capture screenshots for all timeframes
        screenshots = await capture_all_timeframes(symbol, timeframes)

        # 2. Send to GPT-5 for analysis
        decision = await analyzer.analyze(symbol, screenshots)

        # 3. Handle decision
        if decision.decision == "BUY" or decision.decision == "SELL":
            # Execute trade via MT5
            result = await executor.place_order(
                symbol=symbol,
                direction=decision.decision,
                sl=decision.stop_loss,
                tp=decision.take_profit
            )
            return result

        else:  # WAIT
            wait_minutes = decision.wait_duration_minutes or 5
            await asyncio.sleep(wait_minutes * 60)
            # Loop continues...
```

### Phase 6: CLI & Entry Point
**Files to create:**
- `src/main.py` - CLI with argparse

**Usage:**
```bash
# Start analysis for EURUSD
python -m src.main --symbol EURUSD --timeframes 60,15,5,1

# With custom risk settings
python -m src.main --symbol EURUSD --risk-percent 1.0 --headless

# Debug mode (visible browser)
python -m src.main --symbol EURUSD --debug
```

## Environment Variables (.env)

```bash
# OpenAI API
OPENAI_API_KEY=sk-xxxxxxxx
OPENAI_MODEL=gpt-5  # Or gpt-4o, gpt-4-vision-preview

# TradingView Credentials (encrypted at rest)
TRADINGVIEW_EMAIL=your@email.com
TRADINGVIEW_PASSWORD=your_password
TRADINGVIEW_ENCRYPTION_KEY=generated_key_here

# MT5 Configuration
MT5_ACCOUNT=12345678
MT5_PASSWORD=your_mt5_password
MT5_SERVER=Exness-MT5Real

# Trading Parameters
DEFAULT_RISK_PERCENT=1.0
MAX_WAIT_ITERATIONS=50
DEFAULT_WAIT_MINUTES=5

# Browser
HEADLESS=false
BROWSER_TIMEOUT=30000
```

## Verification & Testing

### Manual Testing Steps:
1. **Browser automation test:**
   ```bash
   python -c "from src.browser.tradingview import test_login; test_login()"
   ```
   - Verify TradingView login works
   - Verify timeframe switching works
   - Verify screenshot capture works

2. **OpenAI API test:**
   ```bash
   python -c "from src.analysis.chart_analyzer import test_analyze; test_analyze()"
   ```
   - Send a test image to GPT-5
   - Verify JSON response parsing

3. **MT5 connection test:**
   ```bash
   python -c "from src.trading.mt5_connector import test_connection; test_connection()"
   ```
   - Verify MT5 terminal is running
   - Verify account connection works

4. **Full integration test:**
   ```bash
   python -m src.main --symbol EURUSD --dry-run
   ```
   - Run complete loop without executing trades
   - Verify decision flow works end-to-end

### Automated Tests:
```bash
pytest tests/ -v
```

## Security Considerations

1. **Credential encryption:** Use `cryptography.fernet` to encrypt stored TradingView credentials
2. **Cookie security:** Store session cookies in encrypted file, not plain text
3. **API key protection:** Never log API keys, use environment variables
4. **MT5 access:** Use read-only account for testing, live account only in production

## Risk Management

1. **Position sizing:** Calculate lot size based on % risk and SL distance
2. **Max positions:** Limit concurrent positions per symbol
3. **Daily loss limit:** Stop trading if daily loss exceeds threshold
4. **Market hours:** Only trade during specified hours (configurable)

---

## Backtesting Strategy

### The Challenge
Traditional backtesting uses historical OHLC data, but this system relies on **visual chart analysis** via GPT Vision. You can't simply feed price data - you need actual chart images. Additionally:
- TradingView 1M data is only available for ~3-6 months historically
- GPT can't "see" what a chart looked like at a specific historical timestamp
- The "WAIT and retry" loop adds temporal complexity

### Three Backtesting Approaches (Choose Based on Your Setup)

| Approach | Platform Dependency | Data Depth | Cost | Complexity |
|----------|---------------------|------------|------|------------|
| **A: Matplotlib Synthetic Charts** | None (Python only) | Unlimited | Low | Medium |
| **B: MT5 Screenshot Collection** | Windows/VPS | Years | Medium | High |
| **C: TradingView Replay** | TradingView Pro | 3-6 months | High | Low |

---

### Approach A: Matplotlib Synthetic Charts (Recommended for macOS)

**Why this works:**
- Download raw OHLC data from free sources (Dukascopy, FXCM, broker APIs)
- Use `mplfinance` or `plotly` to render charts that mimic TradingView style
- Generate unlimited historical screenshots on any OS
- No Windows/MT5 dependency

**Data Sources for Historical 1M Data:**
- **Dukascopy** - Free tick data going back 10+ years
- **FXCM** - Free 1M data via API
- **Your MT5 broker** - Export via MT5 History Center

**Implementation:**
```python
# src/backtest/chart_generator.py
import mplfinance as mpf
import pandas as pd
from pathlib import Path

class SyntheticChartGenerator:
    """Generate TradingView-style charts from OHLC data."""

    def __init__(self, style: dict = None):
        # Custom style to mimic TradingView dark theme
        self.style = style or mpf.make_mpf_style(
            base_mpf_style='nightclouds',
            gridstyle='',
            y_on_right=True,
            rc={'font.size': 8}
        )

    def generate_chart(
        self,
        df: pd.DataFrame,  # OHLC with DatetimeIndex
        symbol: str,
        timeframe: str,
        output_path: Path,
        width: int = 800,
        height: int = 600
    ) -> Path:
        """Generate a chart image from OHLC data."""
        fig, axes = mpf.plot(
            df,
            type='candle',
            style=self.style,
            volume=True,
            title=f'{symbol} {timeframe}',
            figsize=(width/100, height/100),
            returnfig=True,
            tight_layout=True
        )
        fig.savefig(output_path, dpi=100, bbox_inches='tight')
        return output_path

    def generate_multi_timeframe(
        self,
        data: dict[str, pd.DataFrame],  # {"1M": df, "5M": df, ...}
        symbol: str,
        timestamp: str,
        output_dir: Path
    ) -> dict[str, Path]:
        """Generate charts for all timeframes at a specific timestamp."""
        paths = {}
        for tf, df in data.items():
            path = output_dir / f"{symbol}_{tf}_{timestamp}.png"
            self.generate_chart(df, symbol, tf, path)
            paths[tf] = path
        return paths
```

**Pros:**
- Works on macOS natively
- Unlimited historical data
- Consistent rendering (no UI changes)
- Fast generation (1000s of charts in minutes)

**Cons:**
- Charts won't look exactly like TradingView
- May need to tune style to match production charts

---

### Approach B: MT5 Screenshot Collection (Windows/VPS)

**Why MT5 instead of TradingView for backtesting:**
1. MT5 has 1M data going back **years** (broker dependent)
2. MT5 Strategy Tester can replay historical data visually
3. You already have MT5 automation experience (existing scripts)
4. Consistent chart rendering (no TradingView UI changes)

**For macOS users - Remote Windows Worker:**
Rent a cheap Windows VPS ($5-10/month) and run MT5 there:
```python
# Your Mac sends requests to VPS
response = requests.post("http://your-vps:8000/screenshot", json={
    "symbol": "EURUSD",
    "timeframes": ["1", "5", "15", "60"],
    "timestamp": "2024-01-15 14:30:00"
})
screenshot_data = response.json()  # Returns base64 images
```

### Backtesting Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        BACKTESTING DATA COLLECTION                          │
│                                                                              │
│  ┌────────────────┐    ┌────────────────┐    ┌────────────────┐            │
│  │  MT5 Strategy  │───►│  Visual Mode   │───►│  Screenshot    │            │
│  │  Tester        │    │  Replay        │    │  Capture       │            │
│  └────────────────┘    └────────────────┘    └───────┬────────┘            │
│                                                      │                      │
│                                                      ▼                      │
│                                          ┌───────────────────┐              │
│                                          │  Screenshot       │              │
│                                          │  Dataset          │              │
│                                          │  + Metadata       │              │
│                                          └─────────┬─────────┘              │
└────────────────────────────────────────────────────┼────────────────────────┘
                                                     │
                                                     ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                           BACKTEST EXECUTION                                 │
│                                                                              │
│  ┌────────────────┐    ┌────────────────┐    ┌────────────────┐            │
│  │  Load Dataset  │───►│  GPT Vision    │───►│  Compare to    │            │
│  │  (Timestamp T) │    │  Analysis      │    │  Actual Outcome│            │
│  └────────────────┘    └────────────────┘    └───────┬────────┘            │
│                                                      │                      │
│                                                      ▼                      │
│                                          ┌───────────────────┐              │
│                                          │  Performance      │              │
│                                          │  Metrics          │              │
│                                          └───────────────────┘              │
└─────────────────────────────────────────────────────────────────────────────┘
```

### Phase 1: Historical Screenshot Collection

**Option A: MT5 Strategy Tester (Recommended)**
```
Location: src/backtest/screenshot_collector.py

Workflow:
1. Create a simple MQL5 EA that pauses at specific intervals
2. Run MT5 Strategy Tester in Visual Mode for historical period
3. Python script captures MT5 chart window via pyautogui/mss
4. Store screenshots with metadata:
   - Timestamp
   - Symbol
   - Timeframe
   - OHLC data at that moment
   - Future price movement (for outcome validation)
```

**MQL5 EA for pausing (screenshot_collector.mq5):**
```mql5
// EA that pauses every N bars for screenshot capture
input int PauseBars = 60;  // Pause every 60 bars (1H on M1)
int barCount = 0;

void OnTick() {
    if (Bars(_Symbol, PERIOD_CURRENT) > barCount + PauseBars) {
        barCount = Bars(_Symbol, PERIOD_CURRENT);
        Sleep(2000);  // Pause 2 seconds for screenshot
        Comment("Screenshot point: ", TimeToString(TimeCurrent()));
    }
}
```

**Python screenshot collector:**
```python
# src/backtest/collector.py
import mss
import time
from datetime import datetime
from pathlib import Path

class MT5ScreenshotCollector:
    def __init__(self, mt5_window_region: tuple):
        self.region = mt5_window_region  # (left, top, width, height)
        self.output_dir = Path("backtest_data/screenshots")

    def capture_loop(self, duration_hours: int = 1):
        """Run alongside MT5 Strategy Tester in visual mode."""
        with mss.mss() as sct:
            while True:
                # Capture MT5 window
                screenshot = sct.grab(self.region)

                # Save with timestamp
                timestamp = datetime.now().strftime("%Y%m%d_%H%M%S_%f")
                path = self.output_dir / f"chart_{timestamp}.png"
                mss.tools.to_png(screenshot.rgb, screenshot.size, output=path)

                # Wait for next capture interval
                time.sleep(2)  # Match EA pause interval
```

**Option B: TradingView Replay Mode**
- TradingView Pro/Premium has a "Bar Replay" feature
- Can step through historical data bar-by-bar
- Limited by subscription and data availability
- Good for recent data (last 3-6 months)

### Phase 2: Dataset Structure

```
backtest_data/
├── screenshots/
│   ├── EURUSD_1M_20240101_120000.png
│   ├── EURUSD_5M_20240101_120000.png
│   ├── EURUSD_15M_20240101_120000.png
│   ├── EURUSD_1H_20240101_120000.png
│   └── ...
├── metadata/
│   └── dataset.jsonl  # Line-delimited JSON
└── outcomes/
    └── price_data.csv  # OHLC + future movement
```

**metadata/dataset.jsonl format:**
```json
{"id": "EURUSD_20240101_120000", "symbol": "EURUSD", "timestamp": "2024-01-01T12:00:00Z", "screenshots": {"1M": "path/to/1m.png", "5M": "path/to/5m.png", "15M": "path/to/15m.png", "1H": "path/to/1h.png"}, "price_at_capture": 1.0850, "price_after_1h": 1.0870, "price_after_4h": 1.0890, "actual_direction": "bullish"}
```

### Phase 3: Backtest Execution

```python
# src/backtest/runner.py
class BacktestRunner:
    def __init__(self, dataset_path: Path, analyzer: ChartAnalyzer):
        self.dataset = self.load_dataset(dataset_path)
        self.analyzer = analyzer
        self.results = []

    async def run_backtest(self) -> BacktestResults:
        for sample in self.dataset:
            # Load screenshots for this timestamp
            screenshots = self.load_screenshots(sample)

            # Get GPT decision
            decision = await self.analyzer.analyze(
                symbol=sample["symbol"],
                screenshots=screenshots
            )

            # Compare to actual outcome
            actual_direction = sample["actual_direction"]
            predicted_direction = decision.trend_direction

            self.results.append({
                "timestamp": sample["timestamp"],
                "predicted": predicted_direction,
                "actual": actual_direction,
                "decision": decision.decision,
                "confidence": decision.confidence,
                "correct": self.is_correct(decision, sample),
            })

        return self.calculate_metrics()
```

### Phase 4: Performance Metrics

```python
@dataclass
class BacktestResults:
    total_samples: int
    accuracy: float  # % of correct direction predictions
    precision_buy: float  # True positive rate for BUY signals
    precision_sell: float  # True positive rate for SELL signals
    wait_rate: float  # % of WAIT decisions (should be reasonable)

    # Simulated PnL
    total_trades: int
    winning_trades: int
    losing_trades: int
    profit_factor: float
    max_drawdown: float
    sharpe_ratio: float

    # Decision quality
    avg_confidence_correct: float
    avg_confidence_incorrect: float

    # Cost analysis
    total_api_calls: int
    estimated_cost: float  # GPT API costs
```

---

## Cost Optimization Strategies

Backtesting a vision-based AI system can be expensive. Here are proven strategies to reduce costs by 80-90%:

### Strategy 1: Film Strip Batching (75% cost reduction)
Instead of 4 separate API calls, stitch timeframes into a single 2x2 grid image:

```python
# src/backtest/image_utils.py
from PIL import Image
from pathlib import Path

def create_grid_image(images: list[Path], output: Path) -> Path:
    """Combine 4 timeframe images into a 2x2 grid."""
    imgs = [Image.open(p) for p in images]

    # Resize to consistent dimensions
    target_size = (800, 600)
    imgs = [img.resize(target_size) for img in imgs]

    # Create 2x2 grid
    grid = Image.new('RGB', (1600, 1200))
    grid.paste(imgs[0], (0, 0))      # 1H top-left
    grid.paste(imgs[1], (800, 0))    # 15M top-right
    grid.paste(imgs[2], (0, 600))    # 5M bottom-left
    grid.paste(imgs[3], (800, 600))  # 1M bottom-right

    grid.save(output)
    return output
```

**Cost comparison:**
- 4 separate images: ~$0.04 per decision
- 1 grid image: ~$0.01 per decision
- **Savings: 75%**

### Strategy 2: Tiered Decision Pipeline (90% cost reduction)
Use a cheap model to filter "boring" market conditions first:

```python
# src/backtest/tiered_analyzer.py
class TieredAnalyzer:
    """Two-stage analysis: cheap filter + expensive decision."""

    async def analyze(self, screenshot: bytes) -> TradingDecision:
        # Stage 1: Cheap filter (GPT-4o-mini: ~$0.001)
        is_interesting = await self.quick_filter(screenshot)

        if not is_interesting:
            return TradingDecision(decision="WAIT", confidence=0)

        # Stage 2: Full analysis (GPT-4o: ~$0.01)
        return await self.full_analysis(screenshot)

    async def quick_filter(self, screenshot: bytes) -> bool:
        """Ask cheap model: 'Is there a potential trade setup?'"""
        response = await self.mini_client.analyze(
            screenshot,
            prompt="Is there a clear trading setup (breakout, reversal, trend)? Reply YES or NO only."
        )
        return "YES" in response.upper()
```

**Cost comparison:**
- All samples through GPT-4o: $0.04 × 1000 = $40
- 90% filtered by mini + 10% to full: ($0.001 × 1000) + ($0.04 × 100) = $5
- **Savings: 87%**

### Strategy 3: Hybrid Indicator Filter (95% cost reduction)
Only invoke AI when traditional indicators signal opportunity:

```python
# src/backtest/hybrid_filter.py
import pandas as pd
import talib

class HybridFilter:
    """Use TA indicators to pre-filter before AI analysis."""

    def should_analyze(self, df: pd.DataFrame) -> bool:
        """Check if traditional indicators suggest a setup."""
        # RSI extremes
        rsi = talib.RSI(df['close'], timeperiod=14)
        if rsi.iloc[-1] < 30 or rsi.iloc[-1] > 70:
            return True

        # Moving average crossover
        ma_fast = talib.SMA(df['close'], timeperiod=10)
        ma_slow = talib.SMA(df['close'], timeperiod=50)
        if abs(ma_fast.iloc[-1] - ma_slow.iloc[-1]) < 0.0005:  # Near cross
            return True

        # MACD signal
        macd, signal, _ = talib.MACD(df['close'])
        if abs(macd.iloc[-1] - signal.iloc[-1]) < 0.0001:  # Near cross
            return True

        return False  # Skip AI analysis - no setup
```

**Cost comparison:**
- Typical market: 95% of bars have no setup
- Only 5% need AI analysis: $0.04 × 50 = $2 for 1000 samples
- **Savings: 95%**

### Strategy 4: Semantic Caching with CLIP
Cache similar-looking charts to avoid redundant API calls:

```python
# src/backtest/semantic_cache.py
import chromadb
from PIL import Image
import clip
import torch

class SemanticCache:
    """Cache decisions for visually similar charts."""

    def __init__(self):
        self.model, self.preprocess = clip.load("ViT-B/32")
        self.db = chromadb.Client()
        self.collection = self.db.create_collection("chart_cache")

    def get_embedding(self, image_path: Path) -> list[float]:
        image = self.preprocess(Image.open(image_path)).unsqueeze(0)
        with torch.no_grad():
            embedding = self.model.encode_image(image)
        return embedding.numpy().flatten().tolist()

    def find_similar(self, image_path: Path, threshold: float = 0.95):
        """Check if we've seen a similar chart before."""
        embedding = self.get_embedding(image_path)
        results = self.collection.query(
            query_embeddings=[embedding],
            n_results=1
        )
        if results['distances'][0][0] < (1 - threshold):
            return results['metadatas'][0][0]  # Return cached decision
        return None
```

---

### Backtesting Considerations

**Data Quality:**
- Ensure MT5 chart settings match production (colors, indicators, timeframe)
- Capture at consistent market conditions (exclude weekends, holidays)
- Include both trending and ranging market periods

**Temporal Concerns:**
- Don't include "future" information in screenshots
- Validate that screenshot timestamps align with price data
- Account for spread/slippage in outcome calculations

**Cost Summary:**

| Strategy | Samples | Cost per Sample | Total Cost |
|----------|---------|-----------------|------------|
| Baseline (4 images) | 1000 | $0.04 | $40 |
| Film Strip Grid | 1000 | $0.01 | $10 |
| Tiered Pipeline | 1000 | ~$0.005 | $5 |
| Hybrid Filter | 1000 | ~$0.002 | $2 |
| **Combined** | 1000 | ~$0.001 | **$1** |

**Statistical Validity:**
- Minimum 500+ samples for meaningful statistics
- Test across different market conditions
- Include out-of-sample validation period

---

## Handling the "WAIT and Retry" Loop in Backtesting

The WAIT decision with retry logic is unique to this system. Here's how to model it in backtests:

### Option 1: Event-Driven State Machine (Recommended)

```python
# src/backtest/wait_simulator.py
from dataclasses import dataclass
from datetime import datetime, timedelta
from enum import Enum

class BacktestState(Enum):
    SCANNING = "scanning"
    WAITING = "waiting"
    DECIDED = "decided"

@dataclass
class WaitCondition:
    type: str  # "time", "price_level", "candle_close"
    value: any  # minutes, price, or None
    reason: str

class WaitSimulator:
    """Simulate the WAIT/retry loop in backtesting."""

    def __init__(self, dataset: list, analyzer):
        self.dataset = dataset  # Sorted by timestamp
        self.analyzer = analyzer
        self.current_idx = 0
        self.state = BacktestState.SCANNING
        self.wait_until = None

    async def run(self) -> list[dict]:
        """Run backtest with proper WAIT handling."""
        results = []

        while self.current_idx < len(self.dataset):
            sample = self.dataset[self.current_idx]

            # Skip if still in WAIT period
            if self.state == BacktestState.WAITING:
                if sample['timestamp'] < self.wait_until:
                    self.current_idx += 1
                    continue
                else:
                    self.state = BacktestState.SCANNING

            # Analyze current sample
            decision = await self.analyzer.analyze(sample['screenshots'])

            if decision.decision == "WAIT":
                # Parse wait condition and advance time
                wait_minutes = decision.wait_duration_minutes or 5
                self.wait_until = sample['timestamp'] + timedelta(minutes=wait_minutes)
                self.state = BacktestState.WAITING

                results.append({
                    'timestamp': sample['timestamp'],
                    'decision': 'WAIT',
                    'wait_until': self.wait_until,
                    'reason': decision.wait_condition
                })

            else:  # BUY or SELL
                self.state = BacktestState.DECIDED
                results.append({
                    'timestamp': sample['timestamp'],
                    'decision': decision.decision,
                    'entry': decision.entry_price,
                    'sl': decision.stop_loss,
                    'tp': decision.take_profit,
                    'outcome': self.calculate_outcome(sample, decision)
                })
                # Reset for next trade opportunity
                self.state = BacktestState.SCANNING

            self.current_idx += 1

        return results
```

### Option 2: Smart Wait Condition Parsing

When GPT says "Wait for breakout above 1.0850", fast-forward to that price:

```python
def parse_wait_condition(decision: TradingDecision, current_price: float) -> WaitCondition:
    """Parse GPT's wait reason into actionable condition."""
    reason = decision.wait_condition.lower() if decision.wait_condition else ""

    # Time-based wait
    if decision.wait_duration_minutes:
        return WaitCondition(
            type="time",
            value=decision.wait_duration_minutes,
            reason=reason
        )

    # Price level wait (parse from reasoning)
    import re
    price_match = re.search(r'(above|below|breaks?)\s*(\d+\.\d+)', reason)
    if price_match:
        direction = price_match.group(1)
        level = float(price_match.group(2))
        return WaitCondition(
            type="price_level",
            value={"direction": direction, "level": level},
            reason=reason
        )

    # Candle close wait
    if "candle" in reason or "close" in reason:
        return WaitCondition(
            type="candle_close",
            value=None,
            reason=reason
        )

    # Default: wait 5 minutes
    return WaitCondition(type="time", value=5, reason="default wait")


def fast_forward_to_condition(
    dataset: list,
    current_idx: int,
    condition: WaitCondition
) -> int:
    """Find next dataset index where condition is met."""
    if condition.type == "time":
        target_time = dataset[current_idx]['timestamp'] + timedelta(minutes=condition.value)
        for i in range(current_idx, len(dataset)):
            if dataset[i]['timestamp'] >= target_time:
                return i

    elif condition.type == "price_level":
        level = condition.value['level']
        direction = condition.value['direction']
        for i in range(current_idx, len(dataset)):
            price = dataset[i]['close']
            if direction in ['above', 'breaks'] and price > level:
                return i
            if direction == 'below' and price < level:
                return i

    elif condition.type == "candle_close":
        # Skip to next higher-timeframe candle close
        return current_idx + 1

    return current_idx + 1  # Default: next sample
```

### Option 3: Monte Carlo Wait Simulation

For statistical robustness, simulate multiple wait scenarios:

```python
import random

class MonteCarloWaitSimulator:
    """Run multiple wait scenarios to get distribution of outcomes."""

    def __init__(self, dataset, analyzer, n_simulations: int = 100):
        self.dataset = dataset
        self.analyzer = analyzer
        self.n_simulations = n_simulations

    async def run(self) -> dict:
        """Run multiple simulations with randomized wait behaviors."""
        all_results = []

        for sim in range(self.n_simulations):
            # Randomize wait duration within reasonable bounds
            wait_variance = random.uniform(0.8, 1.2)

            results = await self.run_single_simulation(wait_variance)
            all_results.append(results)

        return self.aggregate_results(all_results)

    def aggregate_results(self, all_results: list) -> dict:
        """Calculate statistics across simulations."""
        win_rates = [r['win_rate'] for r in all_results]
        profit_factors = [r['profit_factor'] for r in all_results]

        return {
            'mean_win_rate': sum(win_rates) / len(win_rates),
            'std_win_rate': statistics.stdev(win_rates),
            'mean_profit_factor': sum(profit_factors) / len(profit_factors),
            'worst_case': min(profit_factors),
            'best_case': max(profit_factors),
            'confidence_95': sorted(profit_factors)[int(0.05 * len(profit_factors))]
        }
```

---

### Alternative: Forward Testing (Paper Trading)

If historical backtesting is too complex/costly, consider:

1. **Demo Account Forward Test:**
   - Run system on MT5 demo account for 2-4 weeks
   - Real market conditions, no financial risk
   - Measures actual decision quality

2. **Shadow Trading:**
   - Run alongside live trading (observation only)
   - Compare GPT decisions to your manual decisions
   - Build confidence before going live

### Recommended Backtesting Workflow

```
1. COLLECT DATA (2-3 days)
   - Set up MT5 Strategy Tester
   - Run screenshot collection for 6-12 months of data
   - Collect multi-timeframe screenshots at 1H intervals

2. BUILD DATASET (1 day)
   - Organize screenshots with metadata
   - Calculate actual price outcomes
   - Split into train/validation/test sets

3. RUN BACKTEST (variable - depends on API costs)
   - Start with small sample (100 decisions)
   - Validate system works correctly
   - Scale up to full dataset

4. ANALYZE RESULTS (1 day)
   - Calculate accuracy metrics
   - Identify failure patterns
   - Tune prompts/thresholds

5. FORWARD TEST (2-4 weeks)
   - Paper trade with demo account
   - Validate backtest results hold in real-time
```

---

## Notes

- TradingView free tier may have limitations on chart features
- MT5 must be running locally for Python API to work (Windows only for MT5 Python)
- GPT-5 vision model availability should be verified (may need to use gpt-4o)
- Rate limits: OpenAI ~10 requests/min, TradingView delays between actions
- macOS note: MT5 Python API only works on Windows - consider running MT5 portion on a Windows VM or use a different execution method
