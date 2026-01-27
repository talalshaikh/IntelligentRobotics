# TVMT5 - TradingView to MetaTrader 5 Bridge

## Overview

A system that takes TradingView screenshots, parses trade details via AI vision, presents for user confirmation, and executes trades on MT5 with automated breakeven management.

## Architecture

```
┌─────────────────┐     ┌─────────────────┐
│   WhatsApp      │────▶│                 │
│   (Baileys)     │     │   FastAPI       │
└─────────────────┘     │   Server        │
                        │                 │
┌─────────────────┐     │  - Upload API   │     ┌─────────────────┐
│   Web UI        │────▶│  - GPT-4o Parse │────▶│   PostgreSQL    │
│   (browser)     │     │  - Trade API    │     │   Database      │
└─────────────────┘     │  - Webhook API  │     └─────────────────┘
                        └────────┬────────┘              │
                                 │                       │
                                 ▼                       │
                        ┌─────────────────┐              │
                        │   MT5 + EA      │◀─────────────┘
                        │   (Wine/local)  │   (polls every 1-2s)
                        └─────────────────┘
```

## Core Flow

1. User sends screenshot via WhatsApp or Web
2. Server sends image to GPT-4o Vision, extracts Entry/SL/TP/Direction
3. Server responds with parsed details, asks for confirmation
4. User confirms (with optional lot size override, execute now/wait toggle)
5. Trade saved to database with status "pending_execution"
6. EA polls server, picks up pending trade, executes on MT5
7. EA monitors position, moves SL to breakeven at 1:1 profit
8. Notifications sent on each event (both WhatsApp and web dashboard)

## Components

### 1. Web Interface

**Features:**
- Upload page - Drag/drop or paste screenshot
- Confirmation modal - Direction, Entry, SL, TP, calculated lot size, risk amount
- Override controls - Lot size input, "Execute now" / "Wait for price" toggle
- Trade list - All trades with status (pending, active, breakeven, closed)
- Trade history - Past trades with P&L

### 2. WhatsApp Bot (Baileys)

**Flow:**
```
User sends image
     ↓
Bot replies: "Parsed trade:
  EURUSD BUY
  Entry: 1.0900
  SL: 1.0850 (50 pips)
  TP: 1.0980 (80 pips)
  Risk: 1% = 0.15 lots

  Reply:
  1 - Confirm & execute now
  2 - Confirm & wait for price
  3 - Change lot size
  4 - Cancel"
     ↓
User replies "1"
     ↓
Bot: "Trade submitted. Waiting for execution."
```

**Notifications:**
- Trade executed (with entry price, time)
- Breakeven triggered
- TP hit (with profit)
- SL hit (with loss)
- Errors (execution failed, connection issues)

### 3. Image Parsing (GPT-4o Vision)

**Prompt:**
```
Analyze this TradingView screenshot. Extract:
- Instrument (e.g., EURUSD)
- Direction (BUY or SELL)
- Entry price
- Stop Loss price
- Take Profit price

Look for the position tool or horizontal lines.
Read prices from the right axis.
Return JSON only.
```

**Response format:**
```json
{
  "instrument": "EURUSD",
  "direction": "BUY",
  "entry": 1.0900,
  "stop_loss": 1.0850,
  "take_profit": 1.0980,
  "confidence": "high"
}
```

### 4. Trade Logic

**Lot size calculation (risk-based default):**
```
pip_value = get_pip_value(instrument)
sl_pips = abs(entry - stop_loss) / pip_size
risk_amount = account_balance * risk_percent
lot_size = risk_amount / (sl_pips * pip_value)
```

**Execution modes:**

| Mode | Behavior |
|------|----------|
| Execute now | EA places market order immediately |
| Wait for price | EA monitors price, executes market order when entry level touched |

**Breakeven logic:**
```
if position_profit_pips >= sl_distance_pips:
    modify_sl(entry_price)
    notify("Breakeven triggered")
```

### 5. MT5 Expert Advisor (EA)

**Responsibilities:**
- Poll server for pending trades
- Execute trades (market or wait-for-price)
- Monitor positions for breakeven
- Report status back to server

**Polling loop (every 1-2 seconds):**
```
OnTimer():
  // 1. Check for new pending trades
  response = HTTP_GET(server_url + "/api/ea/pending")
  for each trade in response:
    if trade.execution_mode == "immediate":
      ticket = OpenMarketOrder(trade)
    else:
      AddToWatchlist(trade)

  // 2. Check watchlist for price triggers
  for each watched_trade:
    if PriceTouched(watched_trade.entry_price):
      ticket = OpenMarketOrder(watched_trade)

  // 3. Monitor open positions for breakeven
  for each position:
    if not position.breakeven_set:
      sl_distance = abs(position.entry - position.sl)
      current_profit = abs(position.current_price - position.entry)
      if current_profit >= sl_distance:
        ModifySL(position.ticket, position.entry)
        HTTP_POST("/api/ea/breakeven", {ticket: position.ticket})

  // 4. Detect and report closed positions
  CheckForClosedPositions()
  ReportClosedToServer()
```

## API Endpoints

### Web API

| Endpoint | Method | Purpose |
|----------|--------|---------|
| `/api/upload` | POST | Upload screenshot, returns parsed trade |
| `/api/trades` | GET | List all trades with status |
| `/api/trades/{id}/confirm` | POST | Confirm trade with settings |
| `/api/trades/{id}/cancel` | POST | Cancel pending trade |
| `/api/settings` | GET/PUT | User settings (risk %, default lot) |
| `/api/account` | GET | MT5 account balance (via EA heartbeat) |

### EA API

| Endpoint | Method | Purpose |
|----------|--------|---------|
| `/api/ea/pending` | GET | Fetch trades pending execution |
| `/api/ea/executed` | POST | Report trade executed (send ticket) |
| `/api/ea/breakeven` | POST | Report breakeven triggered |
| `/api/ea/closed` | POST | Report position closed (SL/TP) |
| `/api/ea/heartbeat` | POST | EA alive check, sends account balance |

## Database Schema

```sql
-- Users (for future multi-user)
CREATE TABLE users (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email           VARCHAR,
  whatsapp_number VARCHAR,
  mt5_account_id  VARCHAR,
  risk_percent    DECIMAL DEFAULT 1.0,
  default_lot     DECIMAL,
  created_at      TIMESTAMP DEFAULT NOW()
);

-- Trade requests from screenshots
CREATE TABLE trades (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID REFERENCES users(id),
  instrument      VARCHAR NOT NULL,
  direction       VARCHAR NOT NULL,
  entry_price     DECIMAL NOT NULL,
  stop_loss       DECIMAL NOT NULL,
  take_profit     DECIMAL NOT NULL,
  lot_size        DECIMAL NOT NULL,
  execution_mode  VARCHAR NOT NULL,
  status          VARCHAR NOT NULL DEFAULT 'pending_confirmation',
  mt5_ticket      BIGINT,
  screenshot_url  VARCHAR,
  parsed_data     JSONB,
  created_at      TIMESTAMP DEFAULT NOW(),
  executed_at     TIMESTAMP,
  closed_at       TIMESTAMP,
  profit_loss     DECIMAL
);

-- Notifications log
CREATE TABLE notifications (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  trade_id        UUID REFERENCES trades(id),
  channel         VARCHAR NOT NULL,
  event           VARCHAR NOT NULL,
  message         TEXT,
  sent_at         TIMESTAMP DEFAULT NOW()
);
```

**Trade status flow:**
```
pending_confirmation → pending_execution → active → breakeven → closed_tp/closed_sl
                    ↘ cancelled
```

## Error Handling

| Scenario | Handling |
|----------|----------|
| GPT-4o parsing fails | Notify: "Couldn't parse screenshot. Please ensure SL/TP/Entry are visible" |
| MT5 connection lost | EA heartbeat fails → Web shows "MT5 Offline" → WhatsApp alert |
| Trade execution fails | EA reports error → Notify user with reason |
| Price gaps past entry | Execute at market if within tolerance, else notify user |
| WhatsApp disconnected | Reconnect automatically, queue notifications |

## Configuration

```env
# Server
DATABASE_URL=postgresql://user:pass@localhost:5432/tvmt5
OPENAI_API_KEY=sk-...
JWT_SECRET=...

# MT5 EA
EA_API_URL=http://server:8000/api/ea
EA_API_KEY=...

# WhatsApp
WHATSAPP_SESSION_PATH=./session

# Trading defaults
DEFAULT_RISK_PERCENT=1.0
MAX_SLIPPAGE_PIPS=3
```

## Tech Stack

| Component | Technology |
|-----------|------------|
| Backend API | Python + FastAPI |
| Database | PostgreSQL |
| WhatsApp | Baileys (Node.js sidecar) |
| Image Parsing | GPT-4o Vision API |
| MT5 Integration | Custom EA (MQL5) |
| Web Frontend | TBD (React/Vue/plain HTML) |

## Security

- API authentication via JWT tokens
- EA authenticates with API key
- Screenshots stored privately (local or S3)
- No sensitive data in logs
- Rate limiting on upload endpoint

## Future Expansion (designed for, not building now)

- Multiple users with separate MT5 accounts
- Multiple instruments beyond EURUSD
- Telegram as additional channel
- Trade analytics dashboard
- Copy trading (one signal → multiple accounts)

## Constraints

- Single user initially (architected for multi-user)
- EURUSD only initially (expandable)
- MT5 running on Wine in local network
- Always requires user confirmation before execution
