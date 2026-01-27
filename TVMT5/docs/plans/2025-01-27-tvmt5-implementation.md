# TVMT5 Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a system that parses TradingView screenshots via GPT-4o Vision and executes trades on MT5 with breakeven management.

**Architecture:** FastAPI backend with PostgreSQL, Baileys Node.js sidecar for WhatsApp, custom MT5 EA that polls the server for pending trades and handles execution/breakeven logic.

**Tech Stack:** Python 3.11+, FastAPI, PostgreSQL, SQLAlchemy, OpenAI API, Node.js + Baileys, MQL5

---

## Phase 1: Project Setup & Database

### Task 1.1: Initialize Python Project

**Files:**
- Create: `pyproject.toml`
- Create: `src/tvmt5/__init__.py`
- Create: `src/tvmt5/main.py`
- Create: `.env.example`
- Create: `.gitignore`

**Step 1: Create pyproject.toml**

```toml
[project]
name = "tvmt5"
version = "0.1.0"
description = "TradingView to MT5 trade execution bridge"
requires-python = ">=3.11"
dependencies = [
    "fastapi>=0.109.0",
    "uvicorn[standard]>=0.27.0",
    "sqlalchemy>=2.0.0",
    "asyncpg>=0.29.0",
    "alembic>=1.13.0",
    "pydantic>=2.5.0",
    "pydantic-settings>=2.1.0",
    "openai>=1.10.0",
    "python-multipart>=0.0.6",
    "httpx>=0.26.0",
]

[project.optional-dependencies]
dev = [
    "pytest>=7.4.0",
    "pytest-asyncio>=0.23.0",
    "pytest-cov>=4.1.0",
    "httpx>=0.26.0",
]

[build-system]
requires = ["hatchling"]
build-backend = "hatchling.build"

[tool.pytest.ini_options]
asyncio_mode = "auto"
testpaths = ["tests"]
```

**Step 2: Create directory structure**

Run:
```bash
mkdir -p src/tvmt5 tests
touch src/tvmt5/__init__.py
```

**Step 3: Create .gitignore**

```gitignore
# Python
__pycache__/
*.py[cod]
.venv/
venv/
.env

# IDE
.idea/
.vscode/

# Testing
.coverage
htmlcov/
.pytest_cache/

# Screenshots storage
uploads/

# WhatsApp session
whatsapp/session/
```

**Step 4: Create .env.example**

```env
DATABASE_URL=postgresql+asyncpg://user:password@localhost:5432/tvmt5
OPENAI_API_KEY=sk-your-key-here
EA_API_KEY=your-ea-api-key
DEFAULT_RISK_PERCENT=1.0
MAX_SLIPPAGE_PIPS=3
```

**Step 5: Create minimal main.py**

```python
from fastapi import FastAPI

app = FastAPI(title="TVMT5", version="0.1.0")


@app.get("/health")
async def health():
    return {"status": "ok"}
```

**Step 6: Commit**

```bash
git add -A
git commit -m "feat: initialize project structure with FastAPI"
```

---

### Task 1.2: Configure Settings and Database Connection

**Files:**
- Create: `src/tvmt5/config.py`
- Create: `src/tvmt5/database.py`
- Test: `tests/test_config.py`

**Step 1: Write the failing test**

```python
# tests/test_config.py
import os
import pytest


def test_settings_loads_from_env(monkeypatch):
    monkeypatch.setenv("DATABASE_URL", "postgresql+asyncpg://test:test@localhost/test")
    monkeypatch.setenv("OPENAI_API_KEY", "sk-test")
    monkeypatch.setenv("EA_API_KEY", "ea-test-key")

    # Reimport to pick up env vars
    from tvmt5.config import get_settings
    settings = get_settings()

    assert "test:test@localhost" in settings.database_url
    assert settings.openai_api_key == "sk-test"
    assert settings.ea_api_key == "ea-test-key"
    assert settings.default_risk_percent == 1.0
```

**Step 2: Run test to verify it fails**

Run: `pytest tests/test_config.py -v`
Expected: FAIL with "ModuleNotFoundError"

**Step 3: Create config.py**

```python
# src/tvmt5/config.py
from functools import lru_cache
from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    database_url: str
    openai_api_key: str
    ea_api_key: str
    default_risk_percent: float = 1.0
    max_slippage_pips: int = 3
    upload_dir: str = "uploads"

    class Config:
        env_file = ".env"


@lru_cache
def get_settings() -> Settings:
    return Settings()
```

**Step 4: Create database.py**

```python
# src/tvmt5/database.py
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine
from sqlalchemy.orm import DeclarativeBase

from tvmt5.config import get_settings


class Base(DeclarativeBase):
    pass


engine = create_async_engine(get_settings().database_url, echo=False)
async_session = async_sessionmaker(engine, class_=AsyncSession, expire_on_commit=False)


async def get_db() -> AsyncSession:
    async with async_session() as session:
        yield session
```

**Step 5: Run test to verify it passes**

Run: `pytest tests/test_config.py -v`
Expected: PASS

**Step 6: Commit**

```bash
git add -A
git commit -m "feat: add settings and database configuration"
```

---

### Task 1.3: Create Database Models

**Files:**
- Create: `src/tvmt5/models.py`
- Test: `tests/test_models.py`

**Step 1: Write the failing test**

```python
# tests/test_models.py
import pytest
from tvmt5.models import User, Trade, Notification, TradeStatus


def test_trade_status_enum():
    assert TradeStatus.PENDING_CONFIRMATION.value == "pending_confirmation"
    assert TradeStatus.ACTIVE.value == "active"
    assert TradeStatus.BREAKEVEN.value == "breakeven"


def test_trade_model_has_required_fields():
    # Verify the model class has expected columns
    from tvmt5.models import Trade
    columns = [c.name for c in Trade.__table__.columns]

    assert "id" in columns
    assert "instrument" in columns
    assert "direction" in columns
    assert "entry_price" in columns
    assert "stop_loss" in columns
    assert "take_profit" in columns
    assert "lot_size" in columns
    assert "status" in columns
```

**Step 2: Run test to verify it fails**

Run: `pytest tests/test_models.py -v`
Expected: FAIL with "ModuleNotFoundError"

**Step 3: Create models.py**

```python
# src/tvmt5/models.py
import enum
import uuid
from datetime import datetime
from decimal import Decimal
from typing import Optional

from sqlalchemy import ForeignKey, String, Text, Numeric, BigInteger, Enum
from sqlalchemy.dialects.postgresql import UUID, JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from tvmt5.database import Base


class TradeStatus(str, enum.Enum):
    PENDING_CONFIRMATION = "pending_confirmation"
    PENDING_EXECUTION = "pending_execution"
    WAITING_PRICE = "waiting_price"
    ACTIVE = "active"
    BREAKEVEN = "breakeven"
    CLOSED_TP = "closed_tp"
    CLOSED_SL = "closed_sl"
    CANCELLED = "cancelled"
    FAILED = "failed"


class ExecutionMode(str, enum.Enum):
    IMMEDIATE = "immediate"
    WAIT_FOR_PRICE = "wait_for_price"


class Direction(str, enum.Enum):
    BUY = "BUY"
    SELL = "SELL"


class User(Base):
    __tablename__ = "users"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    email: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    whatsapp_number: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)
    mt5_account_id: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)
    risk_percent: Mapped[Decimal] = mapped_column(Numeric(5, 2), default=Decimal("1.0"))
    default_lot: Mapped[Optional[Decimal]] = mapped_column(Numeric(10, 2), nullable=True)
    created_at: Mapped[datetime] = mapped_column(default=datetime.utcnow)

    trades: Mapped[list["Trade"]] = relationship(back_populates="user")


class Trade(Base):
    __tablename__ = "trades"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id: Mapped[Optional[uuid.UUID]] = mapped_column(ForeignKey("users.id"), nullable=True)
    instrument: Mapped[str] = mapped_column(String(20))
    direction: Mapped[str] = mapped_column(String(10))
    entry_price: Mapped[Decimal] = mapped_column(Numeric(20, 5))
    stop_loss: Mapped[Decimal] = mapped_column(Numeric(20, 5))
    take_profit: Mapped[Decimal] = mapped_column(Numeric(20, 5))
    lot_size: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    execution_mode: Mapped[str] = mapped_column(String(20), default=ExecutionMode.IMMEDIATE.value)
    status: Mapped[str] = mapped_column(String(30), default=TradeStatus.PENDING_CONFIRMATION.value)
    mt5_ticket: Mapped[Optional[int]] = mapped_column(BigInteger, nullable=True)
    screenshot_url: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    parsed_data: Mapped[Optional[dict]] = mapped_column(JSONB, nullable=True)
    created_at: Mapped[datetime] = mapped_column(default=datetime.utcnow)
    executed_at: Mapped[Optional[datetime]] = mapped_column(nullable=True)
    closed_at: Mapped[Optional[datetime]] = mapped_column(nullable=True)
    profit_loss: Mapped[Optional[Decimal]] = mapped_column(Numeric(20, 2), nullable=True)

    user: Mapped[Optional["User"]] = relationship(back_populates="trades")
    notifications: Mapped[list["Notification"]] = relationship(back_populates="trade")


class Notification(Base):
    __tablename__ = "notifications"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    trade_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("trades.id"))
    channel: Mapped[str] = mapped_column(String(20))
    event: Mapped[str] = mapped_column(String(50))
    message: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    sent_at: Mapped[datetime] = mapped_column(default=datetime.utcnow)

    trade: Mapped["Trade"] = relationship(back_populates="notifications")


class AccountInfo(Base):
    """Stores latest account info from EA heartbeat."""
    __tablename__ = "account_info"

    id: Mapped[int] = mapped_column(primary_key=True, default=1)
    balance: Mapped[Decimal] = mapped_column(Numeric(20, 2), default=Decimal("0"))
    equity: Mapped[Decimal] = mapped_column(Numeric(20, 2), default=Decimal("0"))
    margin: Mapped[Decimal] = mapped_column(Numeric(20, 2), default=Decimal("0"))
    free_margin: Mapped[Decimal] = mapped_column(Numeric(20, 2), default=Decimal("0"))
    last_heartbeat: Mapped[datetime] = mapped_column(default=datetime.utcnow)
```

**Step 4: Run test to verify it passes**

Run: `pytest tests/test_models.py -v`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add SQLAlchemy models for users, trades, notifications"
```

---

### Task 1.4: Set Up Alembic Migrations

**Files:**
- Create: `alembic.ini`
- Create: `migrations/env.py`
- Create: `migrations/versions/001_initial.py`

**Step 1: Initialize alembic**

Run:
```bash
alembic init migrations
```

**Step 2: Update alembic.ini**

Edit `alembic.ini` line 63:
```ini
sqlalchemy.url = postgresql+asyncpg://user:password@localhost:5432/tvmt5
```

**Step 3: Update migrations/env.py**

```python
# migrations/env.py
import asyncio
from logging.config import fileConfig

from sqlalchemy import pool
from sqlalchemy.engine import Connection
from sqlalchemy.ext.asyncio import async_engine_from_config

from alembic import context

from tvmt5.database import Base
from tvmt5.models import User, Trade, Notification, AccountInfo  # noqa: F401

config = context.config
if config.config_file_name is not None:
    fileConfig(config.config_file_name)

target_metadata = Base.metadata


def run_migrations_offline() -> None:
    url = config.get_main_option("sqlalchemy.url")
    context.configure(
        url=url,
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
    )
    with context.begin_transaction():
        context.run_migrations()


def do_run_migrations(connection: Connection) -> None:
    context.configure(connection=connection, target_metadata=target_metadata)
    with context.begin_transaction():
        context.run_migrations()


async def run_async_migrations() -> None:
    connectable = async_engine_from_config(
        config.get_section(config.config_ini_section, {}),
        prefix="sqlalchemy.",
        poolclass=pool.NullPool,
    )
    async with connectable.connect() as connection:
        await connection.run_sync(do_run_migrations)
    await connectable.dispose()


def run_migrations_online() -> None:
    asyncio.run(run_async_migrations())


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
```

**Step 4: Generate initial migration**

Run:
```bash
alembic revision --autogenerate -m "initial tables"
```

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add alembic migrations for initial schema"
```

---

## Phase 2: Core API - Image Parsing & Trade Endpoints

### Task 2.1: Create GPT-4o Vision Parser Service

**Files:**
- Create: `src/tvmt5/services/__init__.py`
- Create: `src/tvmt5/services/parser.py`
- Test: `tests/test_parser.py`

**Step 1: Write the failing test**

```python
# tests/test_parser.py
import pytest
from unittest.mock import AsyncMock, patch
from tvmt5.services.parser import ImageParser, ParsedTrade


@pytest.fixture
def mock_openai_response():
    return {
        "instrument": "EURUSD",
        "direction": "BUY",
        "entry": 1.0900,
        "stop_loss": 1.0850,
        "take_profit": 1.0980,
        "confidence": "high"
    }


@pytest.mark.asyncio
async def test_parser_extracts_trade_data(mock_openai_response):
    with patch("tvmt5.services.parser.AsyncOpenAI") as mock_client:
        mock_instance = AsyncMock()
        mock_client.return_value = mock_instance

        mock_instance.chat.completions.create.return_value = AsyncMock(
            choices=[AsyncMock(message=AsyncMock(content='{"instrument": "EURUSD", "direction": "BUY", "entry": 1.0900, "stop_loss": 1.0850, "take_profit": 1.0980, "confidence": "high"}'))]
        )

        parser = ImageParser(api_key="test-key")
        result = await parser.parse(b"fake_image_bytes")

        assert result.instrument == "EURUSD"
        assert result.direction == "BUY"
        assert result.entry == 1.0900
        assert result.stop_loss == 1.0850
        assert result.take_profit == 1.0980
```

**Step 2: Run test to verify it fails**

Run: `pytest tests/test_parser.py -v`
Expected: FAIL with "ModuleNotFoundError"

**Step 3: Create parser service**

```python
# src/tvmt5/services/__init__.py
from tvmt5.services.parser import ImageParser, ParsedTrade

__all__ = ["ImageParser", "ParsedTrade"]
```

```python
# src/tvmt5/services/parser.py
import base64
import json
from dataclasses import dataclass
from typing import Optional

from openai import AsyncOpenAI


@dataclass
class ParsedTrade:
    instrument: str
    direction: str
    entry: float
    stop_loss: float
    take_profit: float
    confidence: str
    raw_response: Optional[dict] = None


class ImageParser:
    PROMPT = """Analyze this TradingView screenshot. Extract the trade setup details.

Look for:
1. The instrument/symbol (e.g., EURUSD, GBPUSD)
2. Trade direction (BUY if entry is below TP or SELL if entry is above TP)
3. Entry price - the middle horizontal line or position tool entry
4. Stop Loss price - typically marked red or below entry for BUY
5. Take Profit price - typically marked green or above entry for BUY

Read exact prices from the right Y-axis.

Return ONLY valid JSON in this exact format:
{
  "instrument": "EURUSD",
  "direction": "BUY",
  "entry": 1.0900,
  "stop_loss": 1.0850,
  "take_profit": 1.0980,
  "confidence": "high"
}

confidence should be "high" if all values are clearly visible, "medium" if some required interpretation, "low" if uncertain."""

    def __init__(self, api_key: str):
        self.client = AsyncOpenAI(api_key=api_key)

    async def parse(self, image_bytes: bytes) -> ParsedTrade:
        base64_image = base64.b64encode(image_bytes).decode("utf-8")

        response = await self.client.chat.completions.create(
            model="gpt-4o",
            messages=[
                {
                    "role": "user",
                    "content": [
                        {"type": "text", "text": self.PROMPT},
                        {
                            "type": "image_url",
                            "image_url": {
                                "url": f"data:image/png;base64,{base64_image}",
                                "detail": "high"
                            }
                        }
                    ]
                }
            ],
            max_tokens=500
        )

        content = response.choices[0].message.content
        # Extract JSON from response (handle markdown code blocks)
        if "```json" in content:
            content = content.split("```json")[1].split("```")[0]
        elif "```" in content:
            content = content.split("```")[1].split("```")[0]

        data = json.loads(content.strip())

        return ParsedTrade(
            instrument=data["instrument"],
            direction=data["direction"].upper(),
            entry=float(data["entry"]),
            stop_loss=float(data["stop_loss"]),
            take_profit=float(data["take_profit"]),
            confidence=data.get("confidence", "medium"),
            raw_response=data
        )
```

**Step 4: Run test to verify it passes**

Run: `pytest tests/test_parser.py -v`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add GPT-4o vision parser for trade screenshots"
```

---

### Task 2.2: Create Trade Calculation Service

**Files:**
- Create: `src/tvmt5/services/calculator.py`
- Test: `tests/test_calculator.py`

**Step 1: Write the failing test**

```python
# tests/test_calculator.py
import pytest
from decimal import Decimal
from tvmt5.services.calculator import TradeCalculator


def test_calculate_lot_size_eurusd_buy():
    calc = TradeCalculator()

    lot_size = calc.calculate_lot_size(
        instrument="EURUSD",
        entry=Decimal("1.0900"),
        stop_loss=Decimal("1.0850"),
        account_balance=Decimal("10000"),
        risk_percent=Decimal("1.0")
    )

    # Risk = $100, SL = 50 pips, pip value ~$10/lot
    # lot_size = 100 / (50 * 10) = 0.20
    assert lot_size == Decimal("0.20")


def test_calculate_pips_eurusd():
    calc = TradeCalculator()
    pips = calc.calculate_pips("EURUSD", Decimal("1.0900"), Decimal("1.0850"))
    assert pips == Decimal("50")


def test_calculate_pips_usdjpy():
    calc = TradeCalculator()
    pips = calc.calculate_pips("USDJPY", Decimal("150.50"), Decimal("150.00"))
    assert pips == Decimal("50")
```

**Step 2: Run test to verify it fails**

Run: `pytest tests/test_calculator.py -v`
Expected: FAIL with "ModuleNotFoundError"

**Step 3: Create calculator service**

```python
# src/tvmt5/services/calculator.py
from decimal import Decimal, ROUND_DOWN
from typing import Dict


class TradeCalculator:
    # Pip values per standard lot (approximate, USD account)
    PIP_VALUES: Dict[str, Decimal] = {
        "EURUSD": Decimal("10"),
        "GBPUSD": Decimal("10"),
        "AUDUSD": Decimal("10"),
        "NZDUSD": Decimal("10"),
        "USDCHF": Decimal("10"),
        "USDCAD": Decimal("10"),
        "USDJPY": Decimal("6.67"),  # Varies with rate
        "EURJPY": Decimal("6.67"),
        "GBPJPY": Decimal("6.67"),
    }

    # Pip size (decimal places)
    PIP_SIZES: Dict[str, Decimal] = {
        "EURUSD": Decimal("0.0001"),
        "GBPUSD": Decimal("0.0001"),
        "AUDUSD": Decimal("0.0001"),
        "NZDUSD": Decimal("0.0001"),
        "USDCHF": Decimal("0.0001"),
        "USDCAD": Decimal("0.0001"),
        "USDJPY": Decimal("0.01"),
        "EURJPY": Decimal("0.01"),
        "GBPJPY": Decimal("0.01"),
    }

    def get_pip_size(self, instrument: str) -> Decimal:
        return self.PIP_SIZES.get(instrument.upper(), Decimal("0.0001"))

    def get_pip_value(self, instrument: str) -> Decimal:
        return self.PIP_VALUES.get(instrument.upper(), Decimal("10"))

    def calculate_pips(self, instrument: str, price1: Decimal, price2: Decimal) -> Decimal:
        pip_size = self.get_pip_size(instrument)
        diff = abs(price1 - price2)
        pips = diff / pip_size
        return pips.quantize(Decimal("1"), rounding=ROUND_DOWN)

    def calculate_lot_size(
        self,
        instrument: str,
        entry: Decimal,
        stop_loss: Decimal,
        account_balance: Decimal,
        risk_percent: Decimal
    ) -> Decimal:
        sl_pips = self.calculate_pips(instrument, entry, stop_loss)
        if sl_pips == 0:
            return Decimal("0.01")  # Minimum lot

        pip_value = self.get_pip_value(instrument)
        risk_amount = account_balance * (risk_percent / Decimal("100"))

        lot_size = risk_amount / (sl_pips * pip_value)

        # Round down to 2 decimal places, min 0.01
        lot_size = lot_size.quantize(Decimal("0.01"), rounding=ROUND_DOWN)
        return max(lot_size, Decimal("0.01"))
```

**Step 4: Update services/__init__.py**

```python
# src/tvmt5/services/__init__.py
from tvmt5.services.parser import ImageParser, ParsedTrade
from tvmt5.services.calculator import TradeCalculator

__all__ = ["ImageParser", "ParsedTrade", "TradeCalculator"]
```

**Step 5: Run test to verify it passes**

Run: `pytest tests/test_calculator.py -v`
Expected: PASS

**Step 6: Commit**

```bash
git add -A
git commit -m "feat: add trade calculator for lot sizing"
```

---

### Task 2.3: Create Pydantic Schemas

**Files:**
- Create: `src/tvmt5/schemas.py`
- Test: `tests/test_schemas.py`

**Step 1: Write the failing test**

```python
# tests/test_schemas.py
import pytest
from decimal import Decimal
from tvmt5.schemas import TradeCreate, TradeResponse, TradeConfirm


def test_trade_create_schema():
    trade = TradeCreate(
        instrument="EURUSD",
        direction="BUY",
        entry_price=Decimal("1.0900"),
        stop_loss=Decimal("1.0850"),
        take_profit=Decimal("1.0980"),
        lot_size=Decimal("0.10")
    )
    assert trade.instrument == "EURUSD"
    assert trade.direction == "BUY"


def test_trade_confirm_schema():
    confirm = TradeConfirm(
        lot_size=Decimal("0.15"),
        execution_mode="immediate"
    )
    assert confirm.lot_size == Decimal("0.15")
    assert confirm.execution_mode == "immediate"
```

**Step 2: Run test to verify it fails**

Run: `pytest tests/test_schemas.py -v`
Expected: FAIL with "ModuleNotFoundError"

**Step 3: Create schemas**

```python
# src/tvmt5/schemas.py
import uuid
from datetime import datetime
from decimal import Decimal
from typing import Optional

from pydantic import BaseModel, ConfigDict


class TradeBase(BaseModel):
    instrument: str
    direction: str
    entry_price: Decimal
    stop_loss: Decimal
    take_profit: Decimal
    lot_size: Decimal


class TradeCreate(TradeBase):
    execution_mode: str = "immediate"
    screenshot_url: Optional[str] = None
    parsed_data: Optional[dict] = None


class TradeConfirm(BaseModel):
    lot_size: Optional[Decimal] = None
    execution_mode: str = "immediate"


class TradeResponse(TradeBase):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    status: str
    execution_mode: str
    mt5_ticket: Optional[int] = None
    created_at: datetime
    executed_at: Optional[datetime] = None
    closed_at: Optional[datetime] = None
    profit_loss: Optional[Decimal] = None


class ParsedTradeResponse(BaseModel):
    instrument: str
    direction: str
    entry_price: Decimal
    stop_loss: Decimal
    take_profit: Decimal
    sl_pips: int
    tp_pips: int
    risk_reward: float
    suggested_lot_size: Decimal
    confidence: str


class UploadResponse(BaseModel):
    trade_id: uuid.UUID
    parsed: ParsedTradeResponse
    message: str


class AccountResponse(BaseModel):
    balance: Decimal
    equity: Decimal
    margin: Decimal
    free_margin: Decimal
    is_online: bool
    last_heartbeat: Optional[datetime] = None


class SettingsRequest(BaseModel):
    risk_percent: Optional[Decimal] = None
    default_lot: Optional[Decimal] = None


class SettingsResponse(BaseModel):
    risk_percent: Decimal
    default_lot: Optional[Decimal] = None
```

**Step 4: Run test to verify it passes**

Run: `pytest tests/test_schemas.py -v`
Expected: PASS

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add Pydantic schemas for API requests/responses"
```

---

### Task 2.4: Create Upload and Trade Endpoints

**Files:**
- Create: `src/tvmt5/routers/__init__.py`
- Create: `src/tvmt5/routers/trades.py`
- Modify: `src/tvmt5/main.py`
- Test: `tests/test_trades_api.py`

**Step 1: Write the failing test**

```python
# tests/test_trades_api.py
import pytest
from unittest.mock import AsyncMock, patch, MagicMock
from httpx import AsyncClient, ASGITransport
from decimal import Decimal

from tvmt5.main import app


@pytest.fixture
def mock_db_session():
    session = AsyncMock()
    session.commit = AsyncMock()
    session.refresh = AsyncMock()
    return session


@pytest.mark.asyncio
async def test_upload_endpoint_parses_image():
    with patch("tvmt5.routers.trades.get_db") as mock_get_db, \
         patch("tvmt5.routers.trades.ImageParser") as mock_parser_class, \
         patch("tvmt5.routers.trades.get_settings") as mock_settings:

        # Setup mocks
        mock_settings.return_value = MagicMock(
            openai_api_key="test-key",
            default_risk_percent=1.0,
            upload_dir="uploads"
        )

        mock_parser = AsyncMock()
        mock_parser.parse.return_value = MagicMock(
            instrument="EURUSD",
            direction="BUY",
            entry=1.0900,
            stop_loss=1.0850,
            take_profit=1.0980,
            confidence="high",
            raw_response={}
        )
        mock_parser_class.return_value = mock_parser

        mock_session = AsyncMock()
        mock_session.add = MagicMock()
        mock_session.commit = AsyncMock()
        mock_session.refresh = AsyncMock()

        async def db_generator():
            yield mock_session
        mock_get_db.return_value = db_generator()

        transport = ASGITransport(app=app)
        async with AsyncClient(transport=transport, base_url="http://test") as client:
            response = await client.post(
                "/api/upload",
                files={"file": ("test.png", b"fake_image_data", "image/png")}
            )

        assert response.status_code == 200
        data = response.json()
        assert "trade_id" in data
        assert data["parsed"]["instrument"] == "EURUSD"
```

**Step 2: Run test to verify it fails**

Run: `pytest tests/test_trades_api.py -v`
Expected: FAIL

**Step 3: Create trades router**

```python
# src/tvmt5/routers/__init__.py
from tvmt5.routers.trades import router as trades_router

__all__ = ["trades_router"]
```

```python
# src/tvmt5/routers/trades.py
import os
import uuid
from datetime import datetime, timedelta
from decimal import Decimal
from typing import List

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from tvmt5.config import get_settings
from tvmt5.database import get_db
from tvmt5.models import Trade, TradeStatus, AccountInfo, ExecutionMode
from tvmt5.schemas import (
    TradeResponse,
    TradeConfirm,
    UploadResponse,
    ParsedTradeResponse,
    AccountResponse,
    SettingsRequest,
    SettingsResponse,
)
from tvmt5.services.parser import ImageParser
from tvmt5.services.calculator import TradeCalculator

router = APIRouter(prefix="/api", tags=["trades"])

calculator = TradeCalculator()


@router.post("/upload", response_model=UploadResponse)
async def upload_screenshot(
    file: UploadFile = File(...),
    db: AsyncSession = Depends(get_db),
):
    settings = get_settings()

    # Read image
    image_bytes = await file.read()

    # Parse with GPT-4o
    parser = ImageParser(api_key=settings.openai_api_key)
    parsed = await parser.parse(image_bytes)

    # Save screenshot
    os.makedirs(settings.upload_dir, exist_ok=True)
    filename = f"{uuid.uuid4()}.png"
    filepath = os.path.join(settings.upload_dir, filename)
    with open(filepath, "wb") as f:
        f.write(image_bytes)

    # Get account balance for lot calculation
    account = await db.scalar(select(AccountInfo).where(AccountInfo.id == 1))
    balance = account.balance if account else Decimal("10000")

    # Calculate lot size
    lot_size = calculator.calculate_lot_size(
        instrument=parsed.instrument,
        entry=Decimal(str(parsed.entry)),
        stop_loss=Decimal(str(parsed.stop_loss)),
        account_balance=balance,
        risk_percent=Decimal(str(settings.default_risk_percent))
    )

    # Calculate pips
    sl_pips = calculator.calculate_pips(
        parsed.instrument,
        Decimal(str(parsed.entry)),
        Decimal(str(parsed.stop_loss))
    )
    tp_pips = calculator.calculate_pips(
        parsed.instrument,
        Decimal(str(parsed.entry)),
        Decimal(str(parsed.take_profit))
    )

    # Create trade record
    trade = Trade(
        instrument=parsed.instrument,
        direction=parsed.direction,
        entry_price=Decimal(str(parsed.entry)),
        stop_loss=Decimal(str(parsed.stop_loss)),
        take_profit=Decimal(str(parsed.take_profit)),
        lot_size=lot_size,
        status=TradeStatus.PENDING_CONFIRMATION.value,
        screenshot_url=filepath,
        parsed_data=parsed.raw_response,
    )
    db.add(trade)
    await db.commit()
    await db.refresh(trade)

    # Calculate R:R
    rr = float(tp_pips) / float(sl_pips) if sl_pips > 0 else 0

    return UploadResponse(
        trade_id=trade.id,
        parsed=ParsedTradeResponse(
            instrument=parsed.instrument,
            direction=parsed.direction,
            entry_price=Decimal(str(parsed.entry)),
            stop_loss=Decimal(str(parsed.stop_loss)),
            take_profit=Decimal(str(parsed.take_profit)),
            sl_pips=int(sl_pips),
            tp_pips=int(tp_pips),
            risk_reward=round(rr, 2),
            suggested_lot_size=lot_size,
            confidence=parsed.confidence,
        ),
        message="Trade parsed successfully. Please confirm to execute.",
    )


@router.get("/trades", response_model=List[TradeResponse])
async def list_trades(db: AsyncSession = Depends(get_db)):
    result = await db.scalars(
        select(Trade).order_by(Trade.created_at.desc()).limit(100)
    )
    return result.all()


@router.get("/trades/{trade_id}", response_model=TradeResponse)
async def get_trade(trade_id: uuid.UUID, db: AsyncSession = Depends(get_db)):
    trade = await db.get(Trade, trade_id)
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")
    return trade


@router.post("/trades/{trade_id}/confirm", response_model=TradeResponse)
async def confirm_trade(
    trade_id: uuid.UUID,
    confirm: TradeConfirm,
    db: AsyncSession = Depends(get_db),
):
    trade = await db.get(Trade, trade_id)
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")

    if trade.status != TradeStatus.PENDING_CONFIRMATION.value:
        raise HTTPException(status_code=400, detail="Trade already confirmed or executed")

    # Update with user preferences
    if confirm.lot_size:
        trade.lot_size = confirm.lot_size
    trade.execution_mode = confirm.execution_mode

    # Set status based on execution mode
    if confirm.execution_mode == ExecutionMode.WAIT_FOR_PRICE.value:
        trade.status = TradeStatus.WAITING_PRICE.value
    else:
        trade.status = TradeStatus.PENDING_EXECUTION.value

    await db.commit()
    await db.refresh(trade)
    return trade


@router.post("/trades/{trade_id}/cancel", response_model=TradeResponse)
async def cancel_trade(trade_id: uuid.UUID, db: AsyncSession = Depends(get_db)):
    trade = await db.get(Trade, trade_id)
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")

    if trade.status in [TradeStatus.ACTIVE.value, TradeStatus.BREAKEVEN.value]:
        raise HTTPException(status_code=400, detail="Cannot cancel active trade")

    trade.status = TradeStatus.CANCELLED.value
    await db.commit()
    await db.refresh(trade)
    return trade


@router.get("/account", response_model=AccountResponse)
async def get_account(db: AsyncSession = Depends(get_db)):
    account = await db.scalar(select(AccountInfo).where(AccountInfo.id == 1))

    if not account:
        return AccountResponse(
            balance=Decimal("0"),
            equity=Decimal("0"),
            margin=Decimal("0"),
            free_margin=Decimal("0"),
            is_online=False,
            last_heartbeat=None,
        )

    # Check if EA is online (heartbeat within last 30 seconds)
    is_online = (datetime.utcnow() - account.last_heartbeat) < timedelta(seconds=30)

    return AccountResponse(
        balance=account.balance,
        equity=account.equity,
        margin=account.margin,
        free_margin=account.free_margin,
        is_online=is_online,
        last_heartbeat=account.last_heartbeat,
    )
```

**Step 4: Update main.py**

```python
# src/tvmt5/main.py
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from tvmt5.routers import trades_router

app = FastAPI(title="TVMT5", version="0.1.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(trades_router)


@app.get("/health")
async def health():
    return {"status": "ok"}
```

**Step 5: Run test to verify it passes**

Run: `pytest tests/test_trades_api.py -v`
Expected: PASS

**Step 6: Commit**

```bash
git add -A
git commit -m "feat: add upload and trade management endpoints"
```

---

## Phase 3: EA API Endpoints

### Task 3.1: Create EA API Router

**Files:**
- Create: `src/tvmt5/routers/ea.py`
- Modify: `src/tvmt5/routers/__init__.py`
- Modify: `src/tvmt5/main.py`
- Test: `tests/test_ea_api.py`

**Step 1: Write the failing test**

```python
# tests/test_ea_api.py
import pytest
from unittest.mock import AsyncMock, patch, MagicMock
from httpx import AsyncClient, ASGITransport
from decimal import Decimal
import uuid

from tvmt5.main import app


@pytest.mark.asyncio
async def test_ea_pending_returns_trades():
    with patch("tvmt5.routers.ea.get_db") as mock_get_db, \
         patch("tvmt5.routers.ea.get_settings") as mock_settings:

        mock_settings.return_value = MagicMock(ea_api_key="test-key")

        mock_trade = MagicMock()
        mock_trade.id = uuid.uuid4()
        mock_trade.instrument = "EURUSD"
        mock_trade.direction = "BUY"
        mock_trade.entry_price = Decimal("1.0900")
        mock_trade.stop_loss = Decimal("1.0850")
        mock_trade.take_profit = Decimal("1.0980")
        mock_trade.lot_size = Decimal("0.10")
        mock_trade.execution_mode = "immediate"
        mock_trade.status = "pending_execution"

        mock_session = AsyncMock()
        mock_scalars = AsyncMock()
        mock_scalars.all.return_value = [mock_trade]
        mock_session.scalars.return_value = mock_scalars

        async def db_generator():
            yield mock_session
        mock_get_db.return_value = db_generator()

        transport = ASGITransport(app=app)
        async with AsyncClient(transport=transport, base_url="http://test") as client:
            response = await client.get(
                "/api/ea/pending",
                headers={"X-EA-API-Key": "test-key"}
            )

        assert response.status_code == 200
        data = response.json()
        assert len(data) == 1
        assert data[0]["instrument"] == "EURUSD"
```

**Step 2: Run test to verify it fails**

Run: `pytest tests/test_ea_api.py -v`
Expected: FAIL

**Step 3: Create EA router**

```python
# src/tvmt5/routers/ea.py
import uuid
from datetime import datetime
from decimal import Decimal
from typing import List, Optional

from fastapi import APIRouter, Depends, Header, HTTPException
from pydantic import BaseModel
from sqlalchemy import select, or_
from sqlalchemy.ext.asyncio import AsyncSession

from tvmt5.config import get_settings
from tvmt5.database import get_db
from tvmt5.models import Trade, TradeStatus, AccountInfo

router = APIRouter(prefix="/api/ea", tags=["ea"])


# Schemas for EA
class EAPendingTrade(BaseModel):
    id: str
    instrument: str
    direction: str
    entry_price: float
    stop_loss: float
    take_profit: float
    lot_size: float
    execution_mode: str


class EAExecutedRequest(BaseModel):
    trade_id: str
    mt5_ticket: int
    executed_price: float


class EABreakevenRequest(BaseModel):
    mt5_ticket: int


class EAClosedRequest(BaseModel):
    mt5_ticket: int
    close_price: float
    profit_loss: float
    close_reason: str  # "tp", "sl", "manual"


class EAHeartbeatRequest(BaseModel):
    balance: float
    equity: float
    margin: float
    free_margin: float


class EAResponse(BaseModel):
    success: bool
    message: str


def verify_ea_key(x_ea_api_key: str = Header(...)):
    settings = get_settings()
    if x_ea_api_key != settings.ea_api_key:
        raise HTTPException(status_code=401, detail="Invalid EA API key")
    return x_ea_api_key


@router.get("/pending", response_model=List[EAPendingTrade])
async def get_pending_trades(
    db: AsyncSession = Depends(get_db),
    _: str = Depends(verify_ea_key),
):
    """Get trades pending execution or waiting for price."""
    result = await db.scalars(
        select(Trade).where(
            or_(
                Trade.status == TradeStatus.PENDING_EXECUTION.value,
                Trade.status == TradeStatus.WAITING_PRICE.value,
            )
        )
    )
    trades = result.all()

    return [
        EAPendingTrade(
            id=str(t.id),
            instrument=t.instrument,
            direction=t.direction,
            entry_price=float(t.entry_price),
            stop_loss=float(t.stop_loss),
            take_profit=float(t.take_profit),
            lot_size=float(t.lot_size),
            execution_mode=t.execution_mode,
        )
        for t in trades
    ]


@router.post("/executed", response_model=EAResponse)
async def report_executed(
    request: EAExecutedRequest,
    db: AsyncSession = Depends(get_db),
    _: str = Depends(verify_ea_key),
):
    """EA reports that a trade was executed."""
    trade = await db.get(Trade, uuid.UUID(request.trade_id))
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")

    trade.status = TradeStatus.ACTIVE.value
    trade.mt5_ticket = request.mt5_ticket
    trade.executed_at = datetime.utcnow()

    await db.commit()

    # TODO: Send notification

    return EAResponse(success=True, message="Trade marked as executed")


@router.post("/breakeven", response_model=EAResponse)
async def report_breakeven(
    request: EABreakevenRequest,
    db: AsyncSession = Depends(get_db),
    _: str = Depends(verify_ea_key),
):
    """EA reports that breakeven was triggered."""
    result = await db.scalar(
        select(Trade).where(Trade.mt5_ticket == request.mt5_ticket)
    )
    if not result:
        raise HTTPException(status_code=404, detail="Trade not found")

    result.status = TradeStatus.BREAKEVEN.value
    await db.commit()

    # TODO: Send notification

    return EAResponse(success=True, message="Breakeven recorded")


@router.post("/closed", response_model=EAResponse)
async def report_closed(
    request: EAClosedRequest,
    db: AsyncSession = Depends(get_db),
    _: str = Depends(verify_ea_key),
):
    """EA reports that a position was closed."""
    trade = await db.scalar(
        select(Trade).where(Trade.mt5_ticket == request.mt5_ticket)
    )
    if not trade:
        raise HTTPException(status_code=404, detail="Trade not found")

    if request.close_reason == "tp":
        trade.status = TradeStatus.CLOSED_TP.value
    elif request.close_reason == "sl":
        trade.status = TradeStatus.CLOSED_SL.value
    else:
        trade.status = TradeStatus.CLOSED_TP.value  # Manual close

    trade.closed_at = datetime.utcnow()
    trade.profit_loss = Decimal(str(request.profit_loss))

    await db.commit()

    # TODO: Send notification

    return EAResponse(success=True, message="Trade closed recorded")


@router.post("/heartbeat", response_model=EAResponse)
async def heartbeat(
    request: EAHeartbeatRequest,
    db: AsyncSession = Depends(get_db),
    _: str = Depends(verify_ea_key),
):
    """EA sends periodic heartbeat with account info."""
    account = await db.get(AccountInfo, 1)

    if not account:
        account = AccountInfo(id=1)
        db.add(account)

    account.balance = Decimal(str(request.balance))
    account.equity = Decimal(str(request.equity))
    account.margin = Decimal(str(request.margin))
    account.free_margin = Decimal(str(request.free_margin))
    account.last_heartbeat = datetime.utcnow()

    await db.commit()

    return EAResponse(success=True, message="Heartbeat received")
```

**Step 4: Update routers/__init__.py**

```python
# src/tvmt5/routers/__init__.py
from tvmt5.routers.trades import router as trades_router
from tvmt5.routers.ea import router as ea_router

__all__ = ["trades_router", "ea_router"]
```

**Step 5: Update main.py**

```python
# src/tvmt5/main.py
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from tvmt5.routers import trades_router, ea_router

app = FastAPI(title="TVMT5", version="0.1.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(trades_router)
app.include_router(ea_router)


@app.get("/health")
async def health():
    return {"status": "ok"}
```

**Step 6: Run test to verify it passes**

Run: `pytest tests/test_ea_api.py -v`
Expected: PASS

**Step 7: Commit**

```bash
git add -A
git commit -m "feat: add EA API endpoints for trade execution and monitoring"
```

---

## Phase 4: MT5 Expert Advisor

### Task 4.1: Create MT5 EA

**Files:**
- Create: `ea/TVMT5.mq5`

**Step 1: Create the EA file**

```mql5
//+------------------------------------------------------------------+
//|                                                       TVMT5.mq5  |
//|                                        TVMT5 Trade Executor EA   |
//+------------------------------------------------------------------+
#property copyright "TVMT5"
#property version   "1.00"
#property strict

#include <Trade\Trade.mqh>

input string   ServerURL = "http://localhost:8000";  // API Server URL
input string   APIKey = "";                          // EA API Key
input int      PollInterval = 2;                     // Poll interval (seconds)
input int      MaxSlippage = 3;                      // Max slippage (pips)

CTrade trade;

struct PendingTrade {
    string id;
    string instrument;
    string direction;
    double entry_price;
    double stop_loss;
    double take_profit;
    double lot_size;
    string execution_mode;
};

struct WatchedTrade {
    string id;
    string instrument;
    string direction;
    double entry_price;
    double stop_loss;
    double take_profit;
    double lot_size;
};

WatchedTrade WatchList[];
int WatchListCount = 0;

//+------------------------------------------------------------------+
int OnInit() {
    if(APIKey == "") {
        Print("ERROR: API Key not configured");
        return INIT_PARAMETERS_INCORRECT;
    }

    EventSetTimer(PollInterval);
    Print("TVMT5 EA initialized. Polling every ", PollInterval, " seconds");
    return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason) {
    EventKillTimer();
}

//+------------------------------------------------------------------+
void OnTimer() {
    // 1. Send heartbeat
    SendHeartbeat();

    // 2. Check for pending trades
    CheckPendingTrades();

    // 3. Check watchlist for price triggers
    CheckWatchList();

    // 4. Monitor positions for breakeven
    MonitorBreakeven();

    // 5. Check for closed positions
    CheckClosedPositions();
}

//+------------------------------------------------------------------+
void SendHeartbeat() {
    string url = ServerURL + "/api/ea/heartbeat";
    string headers = "Content-Type: application/json\r\nX-EA-API-Key: " + APIKey;

    string body = StringFormat(
        "{\"balance\": %.2f, \"equity\": %.2f, \"margin\": %.2f, \"free_margin\": %.2f}",
        AccountInfoDouble(ACCOUNT_BALANCE),
        AccountInfoDouble(ACCOUNT_EQUITY),
        AccountInfoDouble(ACCOUNT_MARGIN),
        AccountInfoDouble(ACCOUNT_MARGIN_FREE)
    );

    char post[];
    char result[];
    string result_headers;

    StringToCharArray(body, post, 0, WHOLE_ARRAY, CP_UTF8);
    ArrayResize(post, ArraySize(post) - 1);

    int res = WebRequest("POST", url, headers, 5000, post, result, result_headers);
    if(res == -1) {
        Print("Heartbeat failed: ", GetLastError());
    }
}

//+------------------------------------------------------------------+
void CheckPendingTrades() {
    string url = ServerURL + "/api/ea/pending";
    string headers = "X-EA-API-Key: " + APIKey;

    char post[];
    char result[];
    string result_headers;

    int res = WebRequest("GET", url, headers, 5000, post, result, result_headers);

    if(res == -1) {
        Print("Failed to fetch pending trades: ", GetLastError());
        return;
    }

    string response = CharArrayToString(result, 0, WHOLE_ARRAY, CP_UTF8);

    // Parse JSON array of trades
    // Simple JSON parsing (for production, use a proper JSON library)
    if(StringFind(response, "[") == 0 && StringLen(response) > 2) {
        ParseAndProcessTrades(response);
    }
}

//+------------------------------------------------------------------+
void ParseAndProcessTrades(string json) {
    // Simple parser for our trade format
    // In production, use a proper JSON library

    int start = 0;
    while((start = StringFind(json, "{\"id\":", start)) != -1) {
        int end = StringFind(json, "}", start);
        if(end == -1) break;

        string tradeJson = StringSubstr(json, start, end - start + 1);

        PendingTrade pt;
        if(ParseTradeJson(tradeJson, pt)) {
            ProcessPendingTrade(pt);
        }

        start = end + 1;
    }
}

//+------------------------------------------------------------------+
bool ParseTradeJson(string json, PendingTrade &pt) {
    pt.id = ExtractJsonString(json, "id");
    pt.instrument = ExtractJsonString(json, "instrument");
    pt.direction = ExtractJsonString(json, "direction");
    pt.entry_price = ExtractJsonDouble(json, "entry_price");
    pt.stop_loss = ExtractJsonDouble(json, "stop_loss");
    pt.take_profit = ExtractJsonDouble(json, "take_profit");
    pt.lot_size = ExtractJsonDouble(json, "lot_size");
    pt.execution_mode = ExtractJsonString(json, "execution_mode");

    return pt.id != "" && pt.instrument != "";
}

//+------------------------------------------------------------------+
string ExtractJsonString(string json, string key) {
    string search = "\"" + key + "\":\"";
    int start = StringFind(json, search);
    if(start == -1) {
        search = "\"" + key + "\": \"";
        start = StringFind(json, search);
    }
    if(start == -1) return "";

    start += StringLen(search);
    int end = StringFind(json, "\"", start);
    if(end == -1) return "";

    return StringSubstr(json, start, end - start);
}

//+------------------------------------------------------------------+
double ExtractJsonDouble(string json, string key) {
    string search = "\"" + key + "\":";
    int start = StringFind(json, search);
    if(start == -1) {
        search = "\"" + key + "\": ";
        start = StringFind(json, search);
    }
    if(start == -1) return 0;

    start += StringLen(search);

    // Find end of number
    int end = start;
    while(end < StringLen(json)) {
        ushort c = StringGetCharacter(json, end);
        if(c != '.' && c != '-' && (c < '0' || c > '9')) break;
        end++;
    }

    string numStr = StringSubstr(json, start, end - start);
    return StringToDouble(numStr);
}

//+------------------------------------------------------------------+
void ProcessPendingTrade(PendingTrade &pt) {
    if(pt.execution_mode == "immediate") {
        ExecuteTrade(pt);
    } else {
        // Add to watchlist for price trigger
        AddToWatchList(pt);
    }
}

//+------------------------------------------------------------------+
void ExecuteTrade(PendingTrade &pt) {
    // Normalize symbol name if needed
    string symbol = pt.instrument;
    if(!SymbolSelect(symbol, true)) {
        Print("Symbol not found: ", symbol);
        return;
    }

    ENUM_ORDER_TYPE orderType = (pt.direction == "BUY") ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
    double price = (orderType == ORDER_TYPE_BUY) ? SymbolInfoDouble(symbol, SYMBOL_ASK) : SymbolInfoDouble(symbol, SYMBOL_BID);

    trade.SetExpertMagicNumber(123456);
    trade.SetDeviationInPoints(MaxSlippage * 10);

    bool success = trade.PositionOpen(
        symbol,
        orderType,
        pt.lot_size,
        price,
        pt.stop_loss,
        pt.take_profit,
        "TVMT5: " + pt.id
    );

    if(success) {
        ulong ticket = trade.ResultOrder();
        ReportExecuted(pt.id, ticket, trade.ResultPrice());
        Print("Trade executed: ", symbol, " ", pt.direction, " ticket: ", ticket);
    } else {
        Print("Trade execution failed: ", trade.ResultRetcode(), " - ", trade.ResultRetcodeDescription());
    }
}

//+------------------------------------------------------------------+
void AddToWatchList(PendingTrade &pt) {
    // Check if already in watchlist
    for(int i = 0; i < WatchListCount; i++) {
        if(WatchList[i].id == pt.id) return;
    }

    ArrayResize(WatchList, WatchListCount + 1);
    WatchList[WatchListCount].id = pt.id;
    WatchList[WatchListCount].instrument = pt.instrument;
    WatchList[WatchListCount].direction = pt.direction;
    WatchList[WatchListCount].entry_price = pt.entry_price;
    WatchList[WatchListCount].stop_loss = pt.stop_loss;
    WatchList[WatchListCount].take_profit = pt.take_profit;
    WatchList[WatchListCount].lot_size = pt.lot_size;
    WatchListCount++;

    Print("Added to watchlist: ", pt.instrument, " waiting for ", pt.entry_price);
}

//+------------------------------------------------------------------+
void CheckWatchList() {
    for(int i = WatchListCount - 1; i >= 0; i--) {
        string symbol = WatchList[i].instrument;
        double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
        double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
        double entry = WatchList[i].entry_price;

        bool triggered = false;

        if(WatchList[i].direction == "BUY") {
            // BUY triggers when ask touches entry
            triggered = (ask <= entry);
        } else {
            // SELL triggers when bid touches entry
            triggered = (bid >= entry);
        }

        if(triggered) {
            PendingTrade pt;
            pt.id = WatchList[i].id;
            pt.instrument = WatchList[i].instrument;
            pt.direction = WatchList[i].direction;
            pt.entry_price = WatchList[i].entry_price;
            pt.stop_loss = WatchList[i].stop_loss;
            pt.take_profit = WatchList[i].take_profit;
            pt.lot_size = WatchList[i].lot_size;
            pt.execution_mode = "immediate";

            ExecuteTrade(pt);

            // Remove from watchlist
            RemoveFromWatchList(i);
        }
    }
}

//+------------------------------------------------------------------+
void RemoveFromWatchList(int index) {
    for(int i = index; i < WatchListCount - 1; i++) {
        WatchList[i] = WatchList[i + 1];
    }
    WatchListCount--;
    ArrayResize(WatchList, WatchListCount);
}

//+------------------------------------------------------------------+
void MonitorBreakeven() {
    for(int i = PositionsTotal() - 1; i >= 0; i--) {
        if(!PositionSelectByTicket(PositionGetTicket(i))) continue;

        // Only manage our trades
        if(PositionGetInteger(POSITION_MAGIC) != 123456) continue;

        string symbol = PositionGetString(POSITION_SYMBOL);
        double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
        double currentSL = PositionGetDouble(POSITION_SL);
        double tp = PositionGetDouble(POSITION_TP);
        long posType = PositionGetInteger(POSITION_TYPE);

        // Skip if already at breakeven
        if(MathAbs(currentSL - openPrice) < SymbolInfoDouble(symbol, SYMBOL_POINT) * 10) continue;

        double slDistance = MathAbs(openPrice - currentSL);
        double currentPrice = (posType == POSITION_TYPE_BUY) ?
            SymbolInfoDouble(symbol, SYMBOL_BID) :
            SymbolInfoDouble(symbol, SYMBOL_ASK);

        double profitDistance;
        if(posType == POSITION_TYPE_BUY) {
            profitDistance = currentPrice - openPrice;
        } else {
            profitDistance = openPrice - currentPrice;
        }

        // Move to breakeven at 1:1
        if(profitDistance >= slDistance) {
            ulong ticket = PositionGetInteger(POSITION_TICKET);

            if(trade.PositionModify(ticket, openPrice, tp)) {
                Print("Breakeven set for ticket: ", ticket);
                ReportBreakeven(ticket);
            }
        }
    }
}

//+------------------------------------------------------------------+
void CheckClosedPositions() {
    // Check recent history for closed positions
    datetime from = TimeCurrent() - PollInterval * 2;
    datetime to = TimeCurrent();

    if(!HistorySelect(from, to)) return;

    for(int i = HistoryDealsTotal() - 1; i >= 0; i--) {
        ulong dealTicket = HistoryDealGetTicket(i);
        if(dealTicket == 0) continue;

        if(HistoryDealGetInteger(dealTicket, DEAL_MAGIC) != 123456) continue;
        if(HistoryDealGetInteger(dealTicket, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue;

        ulong posTicket = HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
        double profit = HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
        double closePrice = HistoryDealGetDouble(dealTicket, DEAL_PRICE);

        string reason = (profit >= 0) ? "tp" : "sl";

        ReportClosed(posTicket, closePrice, profit, reason);
    }
}

//+------------------------------------------------------------------+
void ReportExecuted(string tradeId, ulong ticket, double price) {
    string url = ServerURL + "/api/ea/executed";
    string headers = "Content-Type: application/json\r\nX-EA-API-Key: " + APIKey;

    string body = StringFormat(
        "{\"trade_id\": \"%s\", \"mt5_ticket\": %I64u, \"executed_price\": %.5f}",
        tradeId, ticket, price
    );

    char post[];
    char result[];
    string result_headers;

    StringToCharArray(body, post, 0, WHOLE_ARRAY, CP_UTF8);
    ArrayResize(post, ArraySize(post) - 1);

    WebRequest("POST", url, headers, 5000, post, result, result_headers);
}

//+------------------------------------------------------------------+
void ReportBreakeven(ulong ticket) {
    string url = ServerURL + "/api/ea/breakeven";
    string headers = "Content-Type: application/json\r\nX-EA-API-Key: " + APIKey;

    string body = StringFormat("{\"mt5_ticket\": %I64u}", ticket);

    char post[];
    char result[];
    string result_headers;

    StringToCharArray(body, post, 0, WHOLE_ARRAY, CP_UTF8);
    ArrayResize(post, ArraySize(post) - 1);

    WebRequest("POST", url, headers, 5000, post, result, result_headers);
}

//+------------------------------------------------------------------+
void ReportClosed(ulong ticket, double closePrice, double profit, string reason) {
    string url = ServerURL + "/api/ea/closed";
    string headers = "Content-Type: application/json\r\nX-EA-API-Key: " + APIKey;

    string body = StringFormat(
        "{\"mt5_ticket\": %I64u, \"close_price\": %.5f, \"profit_loss\": %.2f, \"close_reason\": \"%s\"}",
        ticket, closePrice, profit, reason
    );

    char post[];
    char result[];
    string result_headers;

    StringToCharArray(body, post, 0, WHOLE_ARRAY, CP_UTF8);
    ArrayResize(post, ArraySize(post) - 1);

    WebRequest("POST", url, headers, 5000, post, result, result_headers);
}
//+------------------------------------------------------------------+
```

**Step 2: Create EA directory**

Run:
```bash
mkdir -p ea
```

**Step 3: Commit**

```bash
git add -A
git commit -m "feat: add MT5 Expert Advisor for trade execution"
```

---

## Phase 5: Web Frontend (Minimal)

### Task 5.1: Create Simple HTML Frontend

**Files:**
- Create: `static/index.html`
- Create: `static/app.js`
- Create: `static/style.css`
- Modify: `src/tvmt5/main.py`

**Step 1: Create static directory and files**

Run:
```bash
mkdir -p static
```

**Step 2: Create index.html**

```html
<!-- static/index.html -->
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>TVMT5 - TradingView to MT5</title>
    <link rel="stylesheet" href="/static/style.css">
</head>
<body>
    <div class="container">
        <header>
            <h1>TVMT5</h1>
            <div id="status" class="status offline">MT5: Offline</div>
        </header>

        <section class="upload-section">
            <h2>Upload Screenshot</h2>
            <div id="drop-zone" class="drop-zone">
                <p>Drag & drop screenshot here or click to upload</p>
                <input type="file" id="file-input" accept="image/*" hidden>
            </div>
        </section>

        <section id="confirmation-section" class="confirmation-section hidden">
            <h2>Confirm Trade</h2>
            <div class="trade-details">
                <div class="detail-row">
                    <span class="label">Instrument:</span>
                    <span id="conf-instrument" class="value"></span>
                </div>
                <div class="detail-row">
                    <span class="label">Direction:</span>
                    <span id="conf-direction" class="value"></span>
                </div>
                <div class="detail-row">
                    <span class="label">Entry:</span>
                    <span id="conf-entry" class="value"></span>
                </div>
                <div class="detail-row">
                    <span class="label">Stop Loss:</span>
                    <span id="conf-sl" class="value"></span>
                    <span id="conf-sl-pips" class="pips"></span>
                </div>
                <div class="detail-row">
                    <span class="label">Take Profit:</span>
                    <span id="conf-tp" class="value"></span>
                    <span id="conf-tp-pips" class="pips"></span>
                </div>
                <div class="detail-row">
                    <span class="label">Risk/Reward:</span>
                    <span id="conf-rr" class="value"></span>
                </div>
                <div class="detail-row">
                    <span class="label">Lot Size:</span>
                    <input type="number" id="conf-lot" step="0.01" min="0.01">
                </div>
                <div class="detail-row">
                    <span class="label">Execution:</span>
                    <select id="conf-mode">
                        <option value="immediate">Execute Now</option>
                        <option value="wait_for_price">Wait for Price</option>
                    </select>
                </div>
            </div>
            <div class="actions">
                <button id="btn-confirm" class="btn btn-primary">Confirm Trade</button>
                <button id="btn-cancel" class="btn btn-secondary">Cancel</button>
            </div>
        </section>

        <section class="trades-section">
            <h2>Recent Trades</h2>
            <table id="trades-table">
                <thead>
                    <tr>
                        <th>Time</th>
                        <th>Instrument</th>
                        <th>Direction</th>
                        <th>Entry</th>
                        <th>SL</th>
                        <th>TP</th>
                        <th>Lot</th>
                        <th>Status</th>
                        <th>P/L</th>
                    </tr>
                </thead>
                <tbody id="trades-body">
                </tbody>
            </table>
        </section>
    </div>

    <script src="/static/app.js"></script>
</body>
</html>
```

**Step 3: Create style.css**

```css
/* static/style.css */
* {
    margin: 0;
    padding: 0;
    box-sizing: border-box;
}

body {
    font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
    background: #1a1a2e;
    color: #eee;
    min-height: 100vh;
}

.container {
    max-width: 1200px;
    margin: 0 auto;
    padding: 20px;
}

header {
    display: flex;
    justify-content: space-between;
    align-items: center;
    margin-bottom: 30px;
    padding-bottom: 20px;
    border-bottom: 1px solid #333;
}

h1 {
    color: #00d4ff;
}

h2 {
    margin-bottom: 15px;
    color: #ccc;
}

.status {
    padding: 8px 16px;
    border-radius: 20px;
    font-size: 14px;
}

.status.online {
    background: #0a3d2e;
    color: #00ff88;
}

.status.offline {
    background: #3d0a0a;
    color: #ff4444;
}

.upload-section, .confirmation-section, .trades-section {
    background: #16213e;
    border-radius: 10px;
    padding: 20px;
    margin-bottom: 20px;
}

.drop-zone {
    border: 2px dashed #444;
    border-radius: 10px;
    padding: 40px;
    text-align: center;
    cursor: pointer;
    transition: all 0.3s;
}

.drop-zone:hover, .drop-zone.dragover {
    border-color: #00d4ff;
    background: rgba(0, 212, 255, 0.1);
}

.hidden {
    display: none;
}

.trade-details {
    display: grid;
    gap: 15px;
    margin-bottom: 20px;
}

.detail-row {
    display: flex;
    align-items: center;
    gap: 10px;
}

.label {
    width: 120px;
    color: #888;
}

.value {
    font-weight: bold;
    font-size: 18px;
}

.pips {
    color: #888;
    font-size: 14px;
}

input, select {
    background: #0f0f23;
    border: 1px solid #333;
    color: #eee;
    padding: 8px 12px;
    border-radius: 5px;
    font-size: 16px;
}

.actions {
    display: flex;
    gap: 10px;
}

.btn {
    padding: 12px 24px;
    border: none;
    border-radius: 5px;
    font-size: 16px;
    cursor: pointer;
    transition: all 0.3s;
}

.btn-primary {
    background: #00d4ff;
    color: #000;
}

.btn-primary:hover {
    background: #00b8e6;
}

.btn-secondary {
    background: #333;
    color: #eee;
}

.btn-secondary:hover {
    background: #444;
}

table {
    width: 100%;
    border-collapse: collapse;
}

th, td {
    padding: 12px;
    text-align: left;
    border-bottom: 1px solid #333;
}

th {
    color: #888;
    font-weight: normal;
}

.status-pending { color: #ffaa00; }
.status-active { color: #00ff88; }
.status-breakeven { color: #00d4ff; }
.status-closed_tp { color: #00ff88; }
.status-closed_sl { color: #ff4444; }
.status-cancelled { color: #888; }

.direction-buy { color: #00ff88; }
.direction-sell { color: #ff4444; }
```

**Step 4: Create app.js**

```javascript
// static/app.js
const API_BASE = '';
let currentTradeId = null;

// DOM Elements
const dropZone = document.getElementById('drop-zone');
const fileInput = document.getElementById('file-input');
const confirmationSection = document.getElementById('confirmation-section');
const statusEl = document.getElementById('status');
const tradesBody = document.getElementById('trades-body');

// Initialize
document.addEventListener('DOMContentLoaded', () => {
    setupDropZone();
    setupConfirmation();
    loadTrades();
    checkAccountStatus();

    // Poll for updates
    setInterval(loadTrades, 5000);
    setInterval(checkAccountStatus, 5000);
});

function setupDropZone() {
    dropZone.addEventListener('click', () => fileInput.click());

    dropZone.addEventListener('dragover', (e) => {
        e.preventDefault();
        dropZone.classList.add('dragover');
    });

    dropZone.addEventListener('dragleave', () => {
        dropZone.classList.remove('dragover');
    });

    dropZone.addEventListener('drop', (e) => {
        e.preventDefault();
        dropZone.classList.remove('dragover');
        const file = e.dataTransfer.files[0];
        if (file && file.type.startsWith('image/')) {
            uploadFile(file);
        }
    });

    fileInput.addEventListener('change', () => {
        if (fileInput.files[0]) {
            uploadFile(fileInput.files[0]);
        }
    });
}

async function uploadFile(file) {
    const formData = new FormData();
    formData.append('file', file);

    dropZone.innerHTML = '<p>Parsing screenshot...</p>';

    try {
        const response = await fetch(`${API_BASE}/api/upload`, {
            method: 'POST',
            body: formData
        });

        if (!response.ok) throw new Error('Upload failed');

        const data = await response.json();
        showConfirmation(data);
    } catch (error) {
        alert('Failed to parse screenshot: ' + error.message);
        dropZone.innerHTML = '<p>Drag & drop screenshot here or click to upload</p>';
    }
}

function showConfirmation(data) {
    currentTradeId = data.trade_id;
    const p = data.parsed;

    document.getElementById('conf-instrument').textContent = p.instrument;
    document.getElementById('conf-direction').textContent = p.direction;
    document.getElementById('conf-direction').className = `value direction-${p.direction.toLowerCase()}`;
    document.getElementById('conf-entry').textContent = p.entry_price;
    document.getElementById('conf-sl').textContent = p.stop_loss;
    document.getElementById('conf-sl-pips').textContent = `(${p.sl_pips} pips)`;
    document.getElementById('conf-tp').textContent = p.take_profit;
    document.getElementById('conf-tp-pips').textContent = `(${p.tp_pips} pips)`;
    document.getElementById('conf-rr').textContent = `1:${p.risk_reward}`;
    document.getElementById('conf-lot').value = p.suggested_lot_size;

    confirmationSection.classList.remove('hidden');
    dropZone.innerHTML = '<p>Drag & drop screenshot here or click to upload</p>';
}

function setupConfirmation() {
    document.getElementById('btn-confirm').addEventListener('click', confirmTrade);
    document.getElementById('btn-cancel').addEventListener('click', cancelTrade);
}

async function confirmTrade() {
    const lotSize = document.getElementById('conf-lot').value;
    const mode = document.getElementById('conf-mode').value;

    try {
        const response = await fetch(`${API_BASE}/api/trades/${currentTradeId}/confirm`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                lot_size: parseFloat(lotSize),
                execution_mode: mode
            })
        });

        if (!response.ok) throw new Error('Confirm failed');

        confirmationSection.classList.add('hidden');
        currentTradeId = null;
        loadTrades();
    } catch (error) {
        alert('Failed to confirm trade: ' + error.message);
    }
}

async function cancelTrade() {
    if (!currentTradeId) {
        confirmationSection.classList.add('hidden');
        return;
    }

    try {
        await fetch(`${API_BASE}/api/trades/${currentTradeId}/cancel`, {
            method: 'POST'
        });
    } catch (error) {
        console.error('Cancel failed:', error);
    }

    confirmationSection.classList.add('hidden');
    currentTradeId = null;
    loadTrades();
}

async function loadTrades() {
    try {
        const response = await fetch(`${API_BASE}/api/trades`);
        const trades = await response.json();

        tradesBody.innerHTML = trades.map(t => `
            <tr>
                <td>${new Date(t.created_at).toLocaleString()}</td>
                <td>${t.instrument}</td>
                <td class="direction-${t.direction.toLowerCase()}">${t.direction}</td>
                <td>${t.entry_price}</td>
                <td>${t.stop_loss}</td>
                <td>${t.take_profit}</td>
                <td>${t.lot_size}</td>
                <td class="status-${t.status}">${formatStatus(t.status)}</td>
                <td>${t.profit_loss ? (t.profit_loss > 0 ? '+' : '') + t.profit_loss : '-'}</td>
            </tr>
        `).join('');
    } catch (error) {
        console.error('Failed to load trades:', error);
    }
}

function formatStatus(status) {
    return status.replace(/_/g, ' ').replace(/\b\w/g, c => c.toUpperCase());
}

async function checkAccountStatus() {
    try {
        const response = await fetch(`${API_BASE}/api/account`);
        const account = await response.json();

        if (account.is_online) {
            statusEl.textContent = `MT5: $${account.balance.toFixed(2)}`;
            statusEl.className = 'status online';
        } else {
            statusEl.textContent = 'MT5: Offline';
            statusEl.className = 'status offline';
        }
    } catch (error) {
        statusEl.textContent = 'MT5: Offline';
        statusEl.className = 'status offline';
    }
}
```

**Step 5: Update main.py to serve static files**

```python
# src/tvmt5/main.py
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from fastapi.responses import FileResponse

from tvmt5.routers import trades_router, ea_router

app = FastAPI(title="TVMT5", version="0.1.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(trades_router)
app.include_router(ea_router)

# Serve static files
app.mount("/static", StaticFiles(directory="static"), name="static")


@app.get("/")
async def root():
    return FileResponse("static/index.html")


@app.get("/health")
async def health():
    return {"status": "ok"}
```

**Step 6: Commit**

```bash
git add -A
git commit -m "feat: add minimal web frontend for trade management"
```

---

## Phase 6: WhatsApp Integration (Baileys)

### Task 6.1: Create WhatsApp Bot Service

**Files:**
- Create: `whatsapp/package.json`
- Create: `whatsapp/index.js`
- Create: `whatsapp/.gitignore`

**Step 1: Create whatsapp directory**

Run:
```bash
mkdir -p whatsapp
```

**Step 2: Create package.json**

```json
{
  "name": "tvmt5-whatsapp",
  "version": "1.0.0",
  "description": "WhatsApp bot for TVMT5",
  "main": "index.js",
  "scripts": {
    "start": "node index.js"
  },
  "dependencies": {
    "@whiskeysockets/baileys": "^6.6.0",
    "axios": "^1.6.0",
    "form-data": "^4.0.0",
    "pino": "^8.17.0",
    "qrcode-terminal": "^0.12.0"
  }
}
```

**Step 3: Create index.js**

```javascript
// whatsapp/index.js
const { default: makeWASocket, DisconnectReason, useMultiFileAuthState } = require('@whiskeysockets/baileys');
const axios = require('axios');
const FormData = require('form-data');
const pino = require('pino');
const qrcode = require('qrcode-terminal');

const API_URL = process.env.API_URL || 'http://localhost:8000';
const ALLOWED_NUMBERS = (process.env.ALLOWED_NUMBERS || '').split(',').filter(Boolean);

// Store pending confirmations
const pendingTrades = new Map();

async function connectToWhatsApp() {
    const { state, saveCreds } = await useMultiFileAuthState('session');

    const sock = makeWASocket({
        auth: state,
        printQRInTerminal: false,
        logger: pino({ level: 'silent' })
    });

    sock.ev.on('connection.update', (update) => {
        const { connection, lastDisconnect, qr } = update;

        if (qr) {
            console.log('Scan this QR code to login:');
            qrcode.generate(qr, { small: true });
        }

        if (connection === 'close') {
            const shouldReconnect = lastDisconnect?.error?.output?.statusCode !== DisconnectReason.loggedOut;
            console.log('Connection closed. Reconnecting:', shouldReconnect);
            if (shouldReconnect) {
                connectToWhatsApp();
            }
        } else if (connection === 'open') {
            console.log('Connected to WhatsApp');
        }
    });

    sock.ev.on('creds.update', saveCreds);

    sock.ev.on('messages.upsert', async ({ messages }) => {
        for (const msg of messages) {
            if (msg.key.fromMe) continue;

            const sender = msg.key.remoteJid;
            const senderNumber = sender.split('@')[0];

            // Check if sender is allowed
            if (ALLOWED_NUMBERS.length > 0 && !ALLOWED_NUMBERS.includes(senderNumber)) {
                continue;
            }

            await handleMessage(sock, msg, sender);
        }
    });

    return sock;
}

async function handleMessage(sock, msg, sender) {
    // Check if it's an image
    if (msg.message?.imageMessage) {
        await handleImageMessage(sock, msg, sender);
        return;
    }

    // Check if it's a text reply for confirmation
    const text = msg.message?.conversation || msg.message?.extendedTextMessage?.text;
    if (text) {
        await handleTextMessage(sock, text.trim(), sender);
    }
}

async function handleImageMessage(sock, msg, sender) {
    try {
        await sock.sendMessage(sender, { text: '📊 Analyzing screenshot...' });

        // Download image
        const stream = await sock.downloadMediaMessage(msg);
        const chunks = [];
        for await (const chunk of stream) {
            chunks.push(chunk);
        }
        const buffer = Buffer.concat(chunks);

        // Upload to API
        const formData = new FormData();
        formData.append('file', buffer, { filename: 'screenshot.png', contentType: 'image/png' });

        const response = await axios.post(`${API_URL}/api/upload`, formData, {
            headers: formData.getHeaders()
        });

        const data = response.data;
        const p = data.parsed;

        // Store pending trade
        pendingTrades.set(sender, {
            tradeId: data.trade_id,
            parsed: p
        });

        // Send confirmation message
        const confirmMsg = `📈 *Trade Parsed*

*${p.instrument}* ${p.direction === 'BUY' ? '🟢 BUY' : '🔴 SELL'}

Entry: ${p.entry_price}
Stop Loss: ${p.stop_loss} (${p.sl_pips} pips)
Take Profit: ${p.take_profit} (${p.tp_pips} pips)
Risk/Reward: 1:${p.risk_reward}
Lot Size: ${p.suggested_lot_size}

Reply:
*1* - Confirm & Execute Now
*2* - Confirm & Wait for Price
*3* - Change Lot Size
*4* - Cancel`;

        await sock.sendMessage(sender, { text: confirmMsg });

    } catch (error) {
        console.error('Error processing image:', error.message);
        await sock.sendMessage(sender, {
            text: '❌ Failed to parse screenshot. Please ensure SL, TP, and Entry are clearly visible.'
        });
    }
}

async function handleTextMessage(sock, text, sender) {
    const pending = pendingTrades.get(sender);

    if (!pending) {
        await sock.sendMessage(sender, {
            text: '📷 Send a TradingView screenshot to create a trade.'
        });
        return;
    }

    switch (text) {
        case '1':
            await confirmTrade(sock, sender, pending, 'immediate');
            break;
        case '2':
            await confirmTrade(sock, sender, pending, 'wait_for_price');
            break;
        case '3':
            await sock.sendMessage(sender, {
                text: '📝 Reply with the new lot size (e.g., 0.15):'
            });
            pending.awaitingLotSize = true;
            break;
        case '4':
            await cancelTrade(sock, sender, pending);
            break;
        default:
            if (pending.awaitingLotSize) {
                const newLot = parseFloat(text);
                if (!isNaN(newLot) && newLot >= 0.01) {
                    pending.parsed.suggested_lot_size = newLot;
                    pending.awaitingLotSize = false;
                    await sock.sendMessage(sender, {
                        text: `✅ Lot size updated to ${newLot}\n\nReply *1* to Execute Now or *2* to Wait for Price`
                    });
                } else {
                    await sock.sendMessage(sender, {
                        text: '❌ Invalid lot size. Please enter a number >= 0.01'
                    });
                }
            }
            break;
    }
}

async function confirmTrade(sock, sender, pending, mode) {
    try {
        await axios.post(`${API_URL}/api/trades/${pending.tradeId}/confirm`, {
            lot_size: pending.parsed.suggested_lot_size,
            execution_mode: mode
        });

        pendingTrades.delete(sender);

        const modeText = mode === 'immediate' ? 'executing now' : 'waiting for price';
        await sock.sendMessage(sender, {
            text: `✅ Trade confirmed and ${modeText}!\n\nYou'll be notified when executed.`
        });

    } catch (error) {
        console.error('Error confirming trade:', error.message);
        await sock.sendMessage(sender, {
            text: '❌ Failed to confirm trade. Please try again.'
        });
    }
}

async function cancelTrade(sock, sender, pending) {
    try {
        await axios.post(`${API_URL}/api/trades/${pending.tradeId}/cancel`);
        pendingTrades.delete(sender);
        await sock.sendMessage(sender, { text: '❌ Trade cancelled.' });
    } catch (error) {
        console.error('Error cancelling trade:', error.message);
    }
}

// Notification function (to be called by server webhook or polling)
async function sendNotification(sock, number, message) {
    const jid = `${number}@s.whatsapp.net`;
    await sock.sendMessage(jid, { text: message });
}

// Start
connectToWhatsApp().catch(console.error);
```

**Step 4: Create whatsapp/.gitignore**

```gitignore
node_modules/
session/
```

**Step 5: Commit**

```bash
git add -A
git commit -m "feat: add WhatsApp bot using Baileys"
```

---

## Summary

This plan covers 6 phases:

1. **Project Setup & Database** - FastAPI structure, PostgreSQL models, Alembic migrations
2. **Core API** - GPT-4o image parser, lot calculator, trade endpoints
3. **EA API** - Endpoints for MT5 EA polling and status reporting
4. **MT5 Expert Advisor** - MQL5 EA for trade execution and breakeven
5. **Web Frontend** - Simple HTML/JS interface for upload and management
6. **WhatsApp Integration** - Baileys bot for mobile trading

**Total tasks:** 11 bite-sized implementation tasks

**Key files to create:**
- `src/tvmt5/` - Python backend
- `ea/TVMT5.mq5` - MT5 Expert Advisor
- `static/` - Web frontend
- `whatsapp/` - WhatsApp bot
