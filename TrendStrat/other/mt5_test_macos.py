#!/usr/bin/env python3
"""
MT5 Strategy Tester Runner for macOS (Wine)
Adapted from mt5_test_v2_forward.py for TrendStratATR_cs testing
"""

import subprocess
import os
import re
from datetime import datetime
import time

# --- macOS Wine Configuration ---
WINEPREFIX = os.path.expanduser("~/Library/Application Support/net.metaquotes.wine.metatrader5")
WINE_BIN = "/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine64"
MT5_ROOT = os.path.join(WINEPREFIX, "drive_c/Program Files/MetaTrader 5")

# MT5 paths (Unix filesystem paths)
MT5_TERMINAL_PATH = os.path.join(MT5_ROOT, "terminal64.exe")
TESTER_PROFILES_PATH = os.path.join(MT5_ROOT, "MQL5/Profiles/Tester")
REPORTS_FOLDER = os.path.join(MT5_ROOT, "Reports")
TEMP_INI_FOLDER = os.path.join(MT5_ROOT, "Configs")

# --- EA & Test Settings ---
EXPERT_NAME = "TrendStratATR_cs"  # Without .ex5
SYMBOL = "EURUSD"
TIMEFRAME = "M1"
DEPOSIT = "10000"
MODEL = "4"  # Every tick based on real ticks

# Template .set file path
TEMPLATE_SET_FILE_PATH = os.path.join(TESTER_PROFILES_PATH, f"{EXPERT_NAME}.set")


def detect_encoding(file_path):
    """Detect the encoding of the file by checking BOM."""
    with open(file_path, 'rb') as f:
        raw = f.read(4)

    if raw.startswith(b'\xff\xfe'):
        return 'utf-16-le'
    elif raw.startswith(b'\xfe\xff'):
        return 'utf-16-be'
    elif raw.startswith(b'\xef\xbb\xbf'):
        return 'utf-8-sig'
    else:
        try:
            with open(file_path, 'r', encoding='utf-8') as f:
                f.read()
            return 'utf-8'
        except UnicodeDecodeError:
            return 'cp1252'


def create_set_file_with_hour(template_path, output_path, fixed_hour):
    """Creates a new .set file with a fixed TradeHour parameter."""
    try:
        encoding = detect_encoding(template_path)
        print(f"      Detected encoding: {encoding}")

        with open(template_path, 'r', encoding=encoding) as f:
            content = f.read()

        # Replace TradeHour line
        new_tradehour_line = f"TradeHour={fixed_hour}||{fixed_hour}||1||{fixed_hour}||N"
        content = re.sub(r"^\s*TradeHour=.*$", new_tradehour_line, content, flags=re.MULTILINE)

        if not content.endswith('\n'):
            content += '\n'

        with open(output_path, 'w', encoding=encoding) as f:
            f.write(content)
        return True
    except Exception as e:
        print(f"      ERROR: Failed to create .set file: {e}")
        return False


def create_ini_file(ini_path, expert_path, set_filename, symbol, timeframe,
                    from_date, to_date, model, deposit, report_name,
                    forward_date=None, optimization=False):
    """Creates a properly formatted INI file for MT5."""
    try:
        if forward_date:
            forward_mode = "4"  # Custom forward date
            forward_date_line = f"ForwardDate={forward_date}"
        else:
            forward_mode = "0"
            forward_date_line = ""

        # Optimization mode: 0=disabled, 2=slow complete algorithm
        opt_mode = "2" if optimization else "0"

        config_content = f"""[Tester]
Expert={expert_path}
ExpertParameters={set_filename}
Symbol={symbol}
Period={timeframe}
FromDate={from_date}
ToDate={to_date}
Model={model}
Deposit={deposit}
Currency=USD
Leverage=100
ForwardMode={forward_mode}
{forward_date_line}
Optimization={opt_mode}
OptimizationCriterion=6
Report={report_name}
ReplaceReport=1
ShutdownTerminal=1
Visual=0
ExecutionMode=109
"""
        # Remove blank lines
        config_content = os.linesep.join([s for s in config_content.splitlines() if s])

        with open(ini_path, 'w', encoding='utf-8') as f:
            f.write(config_content)
        return True
    except Exception as e:
        print(f"      ERROR: Failed to create INI file: {e}")
        return False


def wait_for_mt5_completion(max_wait_time=3600):
    """Waits for MT5 process to complete with timeout (macOS version)."""
    start_time = time.time()
    while time.time() - start_time < max_wait_time:
        try:
            result = subprocess.run(['pgrep', '-f', 'terminal64.exe'],
                                    capture_output=True, text=True)
            if result.returncode != 0:  # No process found
                return True
        except Exception:
            pass
        time.sleep(10)
    return False


def cleanup_mt5_processes():
    """Force cleanup any lingering MT5 processes (macOS version)."""
    try:
        subprocess.run(['pkill', '-9', '-f', 'terminal64.exe'],
                       capture_output=True, timeout=30)
        time.sleep(2)
    except Exception:
        pass


def run_single_backtest(hour=15, from_date="2025.12.01", to_date="2026.01.15"):
    """
    Run a single backtest for the EA at a specific hour.
    """
    print(f"\n=== Running Single Backtest ===")
    print(f"EA: {EXPERT_NAME}")
    print(f"Symbol: {SYMBOL} | Timeframe: {TIMEFRAME}")
    print(f"Period: {from_date} to {to_date}")
    print(f"TradeHour: {hour}")
    print("=" * 40)

    # Setup directories
    os.makedirs(REPORTS_FOLDER, exist_ok=True)
    os.makedirs(TEMP_INI_FOLDER, exist_ok=True)

    # Verify paths
    if not os.path.exists(MT5_TERMINAL_PATH):
        print(f"ERROR: MT5 terminal not found at: {MT5_TERMINAL_PATH}")
        return False

    if not os.path.exists(TEMPLATE_SET_FILE_PATH):
        print(f"ERROR: Template .set file not found at: {TEMPLATE_SET_FILE_PATH}")
        print("Creating default .set file...")
        create_default_set_file()

    # Generate identifiers
    date_str = from_date.replace('.', '') + "_" + to_date.replace('.', '')
    run_identifier = f"{EXPERT_NAME}_{date_str}_H{hour:02d}"
    set_filename = f"{run_identifier}.set"
    ini_filename = f"{run_identifier}.ini"

    # File paths
    set_filepath = os.path.join(TESTER_PROFILES_PATH, set_filename)
    ini_filepath = os.path.join(TEMP_INI_FOLDER, ini_filename)
    report_name = run_identifier

    # Cleanup previous MT5 processes
    cleanup_mt5_processes()

    # Create .set file with specific hour
    print(f"  Creating .set file for hour {hour}...")
    if not create_set_file_with_hour(TEMPLATE_SET_FILE_PATH, set_filepath, hour):
        return False

    # Create INI file (single backtest, no optimization)
    print(f"  Creating INI file...")
    if not create_ini_file(ini_filepath, f"{EXPERT_NAME}.ex5", set_filename,
                           SYMBOL, TIMEFRAME, from_date, to_date, MODEL,
                           DEPOSIT, report_name, optimization=False):
        return False

    # Build Wine command
    # Windows path for INI file
    ini_windows_path = ini_filepath.replace(WINEPREFIX + "/drive_c", "C:").replace("/", "\\")

    env = os.environ.copy()
    env['WINEPREFIX'] = WINEPREFIX
    env['WINEDLLPATH'] = "/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/lib/wine"

    command = [WINE_BIN, MT5_TERMINAL_PATH, f'/config:{ini_windows_path}']

    print(f"  Launching MT5 Strategy Tester...")
    print(f"  Command: {' '.join(command)}")

    try:
        # Start the process
        process = subprocess.Popen(
            command,
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            cwd=MT5_ROOT
        )

        print(f"  MT5 started with PID: {process.pid}")
        print(f"  Waiting for backtest to complete (timeout: 30 minutes)...")

        # Wait for completion
        start_time = time.time()
        check_interval = 30  # seconds

        while True:
            elapsed = int(time.time() - start_time)

            # Check if process still running
            poll = process.poll()
            if poll is not None:
                print(f"\n  MT5 process completed after {elapsed} seconds (exit code: {poll})")
                break

            # Timeout check
            if elapsed > 1800:  # 30 minutes
                print(f"\n  Timeout reached ({elapsed}s). Terminating...")
                cleanup_mt5_processes()
                return False

            print(f"  ... running ({elapsed}s elapsed)")
            time.sleep(check_interval)

        # Check for report
        report_xml = os.path.join(MT5_ROOT, f"{report_name}.xml")
        report_htm = os.path.join(MT5_ROOT, f"{report_name}.htm")

        if os.path.exists(report_xml) or os.path.exists(report_htm):
            print(f"\n  SUCCESS: Backtest completed!")
            if os.path.exists(report_xml):
                print(f"  Report (XML): {report_xml}")
            if os.path.exists(report_htm):
                print(f"  Report (HTM): {report_htm}")
            return True
        else:
            print(f"\n  WARNING: Backtest finished but no report found")
            # Check tester logs
            check_tester_logs()
            return False

    except Exception as e:
        print(f"  ERROR during backtest: {e}")
        cleanup_mt5_processes()
        return False


def check_tester_logs():
    """Check recent tester logs for errors."""
    logs_dir = os.path.join(MT5_ROOT, "Tester/logs")
    if os.path.exists(logs_dir):
        log_files = sorted([f for f in os.listdir(logs_dir) if f.endswith('.log')],
                           reverse=True)[:3]
        if log_files:
            print("\n  Recent tester logs:")
            for log_file in log_files:
                log_path = os.path.join(logs_dir, log_file)
                print(f"    - {log_file}")
                try:
                    # Try to read last few lines
                    with open(log_path, 'rb') as f:
                        content = f.read()
                    # Try UTF-16LE first (common for MT5)
                    try:
                        text = content.decode('utf-16-le')
                    except:
                        text = content.decode('utf-8', errors='ignore')
                    lines = text.strip().split('\n')[-5:]
                    for line in lines:
                        print(f"      {line.strip()}")
                except Exception as e:
                    print(f"      (Could not read: {e})")


def create_default_set_file():
    """Create a default .set file with all EA parameters."""
    content = """; TrendStratATR_cs Settings
EndDate=
SetName=
TradeHour=15||7||1||22||N
TradeMinute=0||0||1||59||N
RegularDayBars=10||5||1||20||N
FridayBars=5||3||1||10||N
AnalysisPeriod=1||1||0||1||N
TradingHourLimit=23||15||1||23||N
MONDAY_RULE=true||false||0||true||N
USE_ATR_BOUND=false||false||0||true||N
LOWER_ATR_BOUND=0.0||0||0||0||N
UPPER_ATR_BOUND=0.0||0||0||0||N
TenkanSen=9||5||1||15||N
KijunSen=26||15||1||35||N
SenkouSpanB=52||35||1||65||N
RiskPercent=0.3||0.1||0.1||1.0||N
RiskRewardRatio=2.0||1.0||0.5||4.0||N
RecoveryMode=true||false||0||true||N
RecoveryRiskRewardRatio=2.0||1.0||0.5||4.0||N
MinCandleSize=2||1||1||5||N
MinBodySizePercent=0.25||0.1||0.05||0.5||N
atrPeriod=14||7||1||21||N
atrSLMultiplier=1.0||0.5||0.25||2.0||N
"""
    os.makedirs(TESTER_PROFILES_PATH, exist_ok=True)
    with open(TEMPLATE_SET_FILE_PATH, 'w', encoding='utf-8') as f:
        f.write(content)
    print(f"  Created default .set file at: {TEMPLATE_SET_FILE_PATH}")


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description='MT5 Strategy Tester for macOS')
    parser.add_argument('--hour', type=int, default=15,
                        help='Trading hour to test (default: 15)')
    parser.add_argument('--from-date', type=str, default='2025.12.01',
                        help='Start date (YYYY.MM.DD)')
    parser.add_argument('--to-date', type=str, default='2026.01.15',
                        help='End date (YYYY.MM.DD)')

    args = parser.parse_args()

    print("=" * 60)
    print("MT5 Strategy Tester for macOS (Wine)")
    print("=" * 60)

    # Verify Wine and MT5 exist
    if not os.path.exists(WINE_BIN):
        print(f"ERROR: Wine not found at: {WINE_BIN}")
        exit(1)

    if not os.path.exists(MT5_TERMINAL_PATH):
        print(f"ERROR: MT5 Terminal not found at: {MT5_TERMINAL_PATH}")
        exit(1)

    print(f"Wine: {WINE_BIN}")
    print(f"MT5: {MT5_TERMINAL_PATH}")
    print(f"WINEPREFIX: {WINEPREFIX}")

    success = run_single_backtest(
        hour=args.hour,
        from_date=args.from_date,
        to_date=args.to_date
    )

    if success:
        print("\n" + "=" * 60)
        print("BACKTEST COMPLETED SUCCESSFULLY")
        print("=" * 60)
    else:
        print("\n" + "=" * 60)
        print("BACKTEST FAILED - Check logs above for details")
        print("=" * 60)
        exit(1)
