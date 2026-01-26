# Remote MT5 Testing Design

## Overview

Automated backtesting solution that compiles the EA on Mac and runs tests on a remote Windows machine with high-quality tick data (99%) via Tailscale SSH.

## Architecture

```
Mac (Local)                          Windows (Remote)
─────────────                        ─────────────────
1. Compile .mq5 → .ex5
2. Transfer via SCP ──────────────→  D:\Dropbox\MT5Testing\
3. SSH: Generate INI                 4. MT5 runs backtest
5. SSH: Wait for completion
6. Download XML reports ←────────────  reports\*.xml
7. Parse & display results
```

## Remote Folder Structure

```
D:\Dropbox\MT5Testing\
├── ea\
│   └── TrendStratATR_cs.ex5
├── sets\
│   ├── test_deadband.set
│   ├── test_nb.set
│   └── test_all.set
├── configs\
│   └── current_test.ini
└── reports\
    └── *.xml
```

## Test Configuration

| Parameter | Value |
|-----------|-------|
| Symbol | EURUSD |
| Timeframe | M1 |
| Period | 2025.12.01 - 2026.01.15 |
| Model | 2 (Real ticks) |
| Deposit | $10,000 |
| Data Quality | 99% |

## MT5 Strategy Tester Models

| Model | Name | Use Case |
|-------|------|----------|
| 0 | Every tick | Good balance of speed/accuracy |
| 1 | 1 minute OHLC | Fast but less accurate |
| 2 | Real ticks | Highest accuracy (requires tick data) |
| 3 | Every tick (lightweight) | Medium accuracy |
| 4 | Open prices only | Fastest, lowest accuracy |

## Workflow

### Phase 1: Compile on Mac
1. Run MetaEditor via Wine to compile .mq5 → .ex5
2. Parse compilation log for errors
3. Abort if compilation fails

### Phase 2: Transfer to Windows
1. SCP .ex5 to `D:\Dropbox\MT5Testing\ea\`
2. SCP .set files to `D:\Dropbox\MT5Testing\sets\`

### Phase 3: Run Tests (per test)
1. Generate INI file with test parameters
2. Launch: `terminal64.exe /config:"path\to\test.ini"`
3. Wait for MT5 to exit (ShutdownTerminal=1)
4. Verify report XML exists

### Phase 4: Collect Results
1. Download XML reports to Mac
2. Parse XML for metrics
3. Display comparison table

## Error Handling

| Step | Error | Handling |
|------|-------|----------|
| Compile | Syntax errors | Show errors, abort |
| SSH | Host unreachable | Retry 3x, then abort |
| MT5 | Hangs >10min | Kill process, continue |
| Report | XML missing | Log warning, continue |

## Tests

| Test Name | Set File | Features |
|-----------|----------|----------|
| Test1b_Deadband | test_deadband.set | Signal Fixes + Tuned Deadband |
| Test2_NeckBreaker | test_nb.set | Signal Fixes + NeckBreaker |
| Test3_AllFeatures | test_all.set | All Features Combined |

## Prerequisites

- Tailscale installed on both Mac and Windows
- MT5 installed and logged in on Windows
- SSH access via Tailscale (`ssh user@hostname`)

## Usage

```bash
./remote_mt5_test.sh
```

## Output

- Console: Progress and results table
- Files: XML reports in `reports/` directory
