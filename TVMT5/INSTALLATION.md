# TVMT5 Installation & Deployment Guide

## Overview

TVMT5 consists of three components:
1. **Python Backend** - FastAPI server handling API requests and GPT-4o parsing
2. **MT5 Expert Advisor** - MQL5 EA running on MetaTrader 5
3. **Telegram Bot** - Python bot for trade submission via Telegram (optional)

---

## Prerequisites

### Required
- Python 3.11+
- PostgreSQL 14+
- MetaTrader 5 (Windows or Wine on Linux/macOS)
- OpenAI API key (for GPT-4o Vision)

### Optional
- Telegram bot token (create via @BotFather on Telegram)

---

## 1. Local Development Setup

### 1.1 Clone and Install Python Dependencies

```bash
# Clone the repository
git clone <repository-url>
cd TVMT5

# Create virtual environment
python -m venv .venv
source .venv/bin/activate  # Linux/macOS
# or
.venv\Scripts\activate     # Windows

# Install dependencies
pip install -e ".[dev]"
```

### 1.2 Configure Environment Variables

```bash
# Copy example env file
cp .env.example .env

# Edit .env with your values
nano .env
```

Required environment variables:

```env
# Database connection (PostgreSQL with asyncpg)
DATABASE_URL=postgresql+asyncpg://user:password@localhost:5432/tvmt5

# OpenAI API key for GPT-4o Vision
OPENAI_API_KEY=sk-your-openai-key-here

# EA API key (generate a secure random string)
EA_API_KEY=your-secure-ea-api-key

# Trading defaults
DEFAULT_RISK_PERCENT=1.0
MAX_SLIPPAGE_PIPS=3
```

### 1.3 Set Up PostgreSQL Database

```bash
# Create database
createdb tvmt5

# Or via psql
psql -U postgres -c "CREATE DATABASE tvmt5;"
```

### 1.4 Run Database Migrations

```bash
# Apply migrations
alembic upgrade head
```

### 1.5 Run the Development Server

```bash
# Start FastAPI server
uvicorn tvmt5.main:app --reload --host 0.0.0.0 --port 8000
```

The API is now available at `http://localhost:8000`
- Web UI: http://localhost:8000
- API docs: http://localhost:8000/docs
- Health check: http://localhost:8000/health

### 1.6 Run Tests

```bash
# Run all tests
pytest -v

# Run with coverage
pytest --cov=tvmt5 --cov-report=html
```

---

## 2. MT5 Expert Advisor Installation

### 2.1 Copy EA to MT5

1. Locate your MT5 data folder:
   - In MT5: File → Open Data Folder
   - Navigate to `MQL5/Experts/`

2. Copy the EA file:
   ```bash
   cp ea/TVMT5.mq5 "<MT5_DATA_FOLDER>/MQL5/Experts/"
   ```

### 2.2 Compile the EA

1. Open MetaEditor (F4 in MT5)
2. Open `TVMT5.mq5`
3. Compile (F7)
4. Check for errors in the log

### 2.3 Allow Web Requests

1. In MT5: Tools → Options → Expert Advisors
2. Check "Allow WebRequest for listed URL"
3. Add your server URL:
   - Development: `http://localhost:8000`
   - Production: `https://your-domain.com`

### 2.4 Attach EA to Chart

1. Open any chart (e.g., EURUSD)
2. Drag TVMT5 EA from Navigator to chart
3. Configure inputs:
   - **ServerURL**: Your API server URL
   - **APIKey**: Same as `EA_API_KEY` in .env
   - **PollInterval**: 2 (seconds)
   - **MaxSlippage**: 3 (pips)
4. Click OK
5. Verify "TVMT5 EA Initialized" in Experts log

---

## 3. Telegram Bot Setup (Optional)

### 3.1 Create a Bot via BotFather

1. Open Telegram and search for `@BotFather`
2. Send `/newbot` and follow the prompts
3. Copy the bot token (e.g. `123456:ABC-DEF1234ghIkl-zyx57W2v1u123ew11`)

### 3.2 Get User IDs

Each authorized user needs to find their Telegram user ID:
1. Search for `@userinfobot` on Telegram
2. Send `/start` - it replies with your user ID
3. Collect IDs from all 2-3 users who will use the bot

### 3.3 Configure Environment

Add to your `.env`:

```env
TELEGRAM_BOT_TOKEN=123456:ABC-DEF1234ghIkl-zyx57W2v1u123ew11
TELEGRAM_ALLOWED_USERS=111111111,222222222,333333333
```

Leave `TELEGRAM_ALLOWED_USERS` empty to allow anyone (not recommended).

### 3.4 Start the Bot

```bash
# Make sure the FastAPI server is running first, then:
uv run python run_telegram_bot.py
```

The bot is now live. Send `/start` to your bot on Telegram to verify.

### 3.5 Usage

1. Send a TradingView screenshot to the bot
2. Bot replies with parsed trade details + inline buttons
3. Tap **Execute Now** or **Wait for Price** to confirm
4. Tap **Change Lot Size** to adjust, then confirm
5. Bot notifies you on execution, breakeven, and close

### 3.6 Available Commands

- `/start` - Welcome message
- `/trades` - View recent trades
- `/account` - Check MT5 account status
- `/help` - Usage instructions

---

## 4. Production Deployment

### 4.1 Using Docker (Recommended)

Create `Dockerfile`:

```dockerfile
FROM python:3.11-slim

WORKDIR /app

# Install dependencies
COPY pyproject.toml .
RUN pip install --no-cache-dir .

# Copy application
COPY src/ src/
COPY static/ static/
COPY migrations/ migrations/
COPY alembic.ini .

# Create uploads directory
RUN mkdir -p uploads

EXPOSE 8000

CMD ["uvicorn", "tvmt5.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

Create `docker-compose.yml`:

```yaml
version: '3.8'

services:
  db:
    image: postgres:15
    environment:
      POSTGRES_USER: tvmt5
      POSTGRES_PASSWORD: ${DB_PASSWORD}
      POSTGRES_DB: tvmt5
    volumes:
      - postgres_data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U tvmt5"]
      interval: 5s
      timeout: 5s
      retries: 5

  api:
    build: .
    ports:
      - "8000:8000"
    environment:
      DATABASE_URL: postgresql+asyncpg://tvmt5:${DB_PASSWORD}@db:5432/tvmt5
      OPENAI_API_KEY: ${OPENAI_API_KEY}
      EA_API_KEY: ${EA_API_KEY}
      DEFAULT_RISK_PERCENT: ${DEFAULT_RISK_PERCENT:-1.0}
      MAX_SLIPPAGE_PIPS: ${MAX_SLIPPAGE_PIPS:-3}
    depends_on:
      db:
        condition: service_healthy
    volumes:
      - uploads:/app/uploads

  telegram:
    build: .
    command: python run_telegram_bot.py
    environment:
      DATABASE_URL: postgresql+asyncpg://tvmt5:${DB_PASSWORD}@db:5432/tvmt5
      OPENAI_API_KEY: ${OPENAI_API_KEY}
      EA_API_KEY: ${EA_API_KEY}
      TELEGRAM_BOT_TOKEN: ${TELEGRAM_BOT_TOKEN}
      TELEGRAM_ALLOWED_USERS: ${TELEGRAM_ALLOWED_USERS:-}
    depends_on:
      - api

volumes:
  postgres_data:
  uploads:
```

Deploy:

```bash
# Create .env for Docker
cat > .env << EOF
DB_PASSWORD=your-secure-db-password
OPENAI_API_KEY=sk-your-openai-key
EA_API_KEY=your-secure-ea-api-key
DEFAULT_RISK_PERCENT=1.0
MAX_SLIPPAGE_PIPS=3
TELEGRAM_BOT_TOKEN=your-bot-token
TELEGRAM_ALLOWED_USERS=111111111,222222222
EOF

# Start services
docker-compose up -d

# Run migrations
docker-compose exec api alembic upgrade head

# View logs
docker-compose logs -f
```

### 4.2 Using systemd (Linux VPS)

Create `/etc/systemd/system/tvmt5.service`:

```ini
[Unit]
Description=TVMT5 API Server
After=network.target postgresql.service

[Service]
User=tvmt5
Group=tvmt5
WorkingDirectory=/opt/tvmt5
Environment="PATH=/opt/tvmt5/.venv/bin"
EnvironmentFile=/opt/tvmt5/.env
ExecStart=/opt/tvmt5/.venv/bin/uvicorn tvmt5.main:app --host 0.0.0.0 --port 8000
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

Enable and start:

```bash
sudo systemctl daemon-reload
sudo systemctl enable tvmt5
sudo systemctl start tvmt5
sudo systemctl status tvmt5
```

### 4.3 Nginx Reverse Proxy

Create `/etc/nginx/sites-available/tvmt5`:

```nginx
server {
    listen 80;
    server_name your-domain.com;
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name your-domain.com;

    ssl_certificate /etc/letsencrypt/live/your-domain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/your-domain.com/privkey.pem;

    location / {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Increase upload size for screenshots
    client_max_body_size 10M;
}
```

Enable:

```bash
sudo ln -s /etc/nginx/sites-available/tvmt5 /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

---

## 5. Security Checklist

- [ ] Use HTTPS in production (Let's Encrypt)
- [ ] Generate strong `EA_API_KEY` (32+ characters)
- [ ] Restrict database access to localhost
- [ ] Configure firewall (allow only 80, 443)
- [ ] Set `TELEGRAM_ALLOWED_USERS` to restrict bot access
- [ ] Update CORS origins in `main.py` for production
- [ ] Regular backups of PostgreSQL database
- [ ] Keep dependencies updated

---

## 6. Troubleshooting

### API Server Issues

```bash
# Check logs
journalctl -u tvmt5 -f

# Test health endpoint
curl http://localhost:8000/health

# Test database connection
python -c "from tvmt5.database import engine; print('OK')"
```

### MT5 EA Issues

1. Check Experts log in MT5 (Ctrl+Shift+E)
2. Verify URL is in allowed WebRequest list
3. Test API connectivity:
   ```
   # In MetaEditor's MQL5 script
   WebRequest("GET", "http://your-server:8000/health", ...)
   ```

### Telegram Bot Issues

```bash
# Verify bot token works
curl https://api.telegram.org/bot<YOUR_TOKEN>/getMe

# Check bot logs
uv run python run_telegram_bot.py

# Get your user ID (send /start to @userinfobot on Telegram)
# Then add to TELEGRAM_ALLOWED_USERS in .env
```

### Database Issues

```bash
# Check PostgreSQL status
sudo systemctl status postgresql

# Connect to database
psql -U tvmt5 -d tvmt5

# Check migrations
alembic current
alembic history
```

---

## 7. Updating

```bash
# Pull latest changes
git pull

# Update Python dependencies
pip install -e ".[dev]"

# Run new migrations
alembic upgrade head

# Restart services
sudo systemctl restart tvmt5

# Restart Telegram bot
# (it shares the same Python environment, no separate install needed)
```

---

## 8. Architecture Reference

```
┌─────────────────┐     ┌─────────────────┐
│   Telegram Bot  │────▶│                 │
│   (python)      │     │   FastAPI       │
└─────────────────┘     │   Server        │
                        │                 │
┌─────────────────┐     │  - Upload API   │     ┌─────────────────┐
│   Web UI        │────▶│  - GPT-4o Parse │────▶│   PostgreSQL    │
│   (browser)     │     │  - Trade API    │     │   Database      │
└─────────────────┘     │  - EA API       │     └─────────────────┘
                        └────────┬────────┘              │
                                 │                       │
                                 ▼                       │
                        ┌─────────────────┐              │
                        │   MT5 + EA      │◀─────────────┘
                        │   (polls API)   │   (every 2 seconds)
                        └─────────────────┘
```

---

## Support

For issues, check:
1. This guide's troubleshooting section
2. Application logs
3. GitHub issues
