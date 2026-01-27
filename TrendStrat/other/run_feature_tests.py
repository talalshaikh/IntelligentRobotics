#!/usr/bin/env python3
"""
Feature Test Runner for TrendStratATR_cs
Runs backtests with specific .set files for feature comparison.
"""

import subprocess
import os
import re
import time
from datetime import datetime

# --- macOS Wine Configuration ---
WINEPREFIX = os.path.expanduser("~/Library/Application Support/net.metaquotes.wine.metatrader5")
WINE_BIN = "/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine64"
MT5_ROOT = os.path.join(WINEPREFIX, "drive_c/Program Files/MetaTrader 5")

MT5_TERMINAL_PATH = os.path.join(MT5_ROOT, "terminal64.exe")
TESTER_PROFILES_PATH = os.path.join(MT5_ROOT, "MQL5/Profiles/Tester")
TEMP_INI_FOLDER = os.path.join(MT5_ROOT, "Configs")

# --- EA & Test Settings ---
EXPERT_NAME = "TrendStratATR_cs"
SYMBOL = "EURUSD"
TIMEFRAME = "M1"
DEPOSIT = "10000"
MODEL = "4"

# Test date range
FROM_DATE = "2025.12.01"
TO_DATE = "2026.01.15"


def cleanup_mt5_processes():
    """Force cleanup any lingering MT5 processes including tester agents."""
    try:
        subprocess.run(['pkill', '-9', '-f', 'terminal64.exe'],
                       capture_output=True, timeout=30)
        # Kill tester agents specifically (fixes zombie agent issues)
        subprocess.run(['pkill', '-9', '-f', 'metatester64.exe'],
                       capture_output=True, timeout=30)
        time.sleep(2)
    except Exception:
        pass


def clean_tester_auth_files():
    """Removes agent authorization files to force fresh handshake."""
    try:
        config_dir = os.path.join(MT5_ROOT, "config")
        agents_dat = os.path.join(config_dir, "agents.dat")
        if os.path.exists(agents_dat):
            os.remove(agents_dat)
            print(f"  Deleted {agents_dat}")

        # Also clean agent directories
        tester_dir = os.path.join(MT5_ROOT, "Tester")
        for item in os.listdir(tester_dir):
            if item.startswith("Agent-127.0.0.1"):
                agent_path = os.path.join(tester_dir, item)
                import shutil
                shutil.rmtree(agent_path, ignore_errors=True)
                print(f"  Removed {agent_path}")
    except Exception as e:
        print(f"  Warning: Could not clean tester files: {e}")


def warm_up_mt5():
    """Start MT5 without config to establish login session, then close gracefully."""
    print("\n=== Warming up MT5 (establishing login session) ===")

    env = os.environ.copy()
    env['WINEPREFIX'] = WINEPREFIX
    env['WINEDLLPATH'] = "/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/lib/wine"

    # Start MT5 without any config - let it login normally
    command = [WINE_BIN, MT5_TERMINAL_PATH]

    print("Starting MT5 for session initialization...")
    process = subprocess.Popen(
        command,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        cwd=MT5_ROOT
    )

    # Wait for MT5 to fully initialize and login (30 seconds)
    print("Waiting 30 seconds for full initialization and broker login...")
    time.sleep(30)

    # Gracefully close MT5
    print("Closing MT5 gracefully...")
    try:
        subprocess.run(['pkill', '-f', 'terminal64.exe'], capture_output=True, timeout=10)
    except:
        pass

    time.sleep(5)
    print("MT5 warm-up complete. Session should be cached.\n")


def create_ini_file(ini_path, set_filename, report_name):
    """Creates INI file for MT5 backtest with login credentials."""
    # MT5 credentials - set via environment variables for security
    mt5_login = os.environ.get("MT5_LOGIN", "")
    mt5_password = os.environ.get("MT5_PASSWORD", "")
    mt5_server = os.environ.get("MT5_SERVER", "")

    # Common section with login credentials is REQUIRED for command-line mode
    config_content = f"""[Common]
Login={mt5_login}
Password={mt5_password}
Server={mt5_server}

[Tester]
Expert={EXPERT_NAME}.ex5
ExpertParameters={set_filename}
Symbol={SYMBOL}
Period={TIMEFRAME}
FromDate={FROM_DATE}
ToDate={TO_DATE}
Model={MODEL}
Deposit={DEPOSIT}
Currency=USD
Leverage=100
ForwardMode=0
Optimization=0
OptimizationCriterion=6
Report={report_name}
ReplaceReport=1
ShutdownTerminal=1
Visual=0
ExecutionMode=109
"""
    config_content = os.linesep.join([s for s in config_content.splitlines() if s])

    with open(ini_path, 'w', encoding='utf-8') as f:
        f.write(config_content)
    return True


def run_backtest(test_name, set_filename):
    """Run a single backtest with specified .set file."""
    print(f"\n{'='*60}")
    print(f"TEST: {test_name}")
    print(f"Set File: {set_filename}")
    print(f"Period: {FROM_DATE} to {TO_DATE}")
    print(f"{'='*60}")

    # Verify set file exists
    set_path = os.path.join(TESTER_PROFILES_PATH, set_filename)
    if not os.path.exists(set_path):
        print(f"ERROR: Set file not found: {set_path}")
        return None

    # Create INI
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    report_name = f"{test_name}_{timestamp}"
    ini_filename = f"{test_name}_{timestamp}.ini"
    ini_path = os.path.join(TEMP_INI_FOLDER, ini_filename)

    os.makedirs(TEMP_INI_FOLDER, exist_ok=True)

    if not create_ini_file(ini_path, set_filename, report_name):
        print("ERROR: Failed to create INI file")
        return None

    # Cleanup previous MT5 processes and auth files
    cleanup_mt5_processes()
    clean_tester_auth_files()

    # Build Wine command
    ini_windows_path = ini_path.replace(WINEPREFIX + "/drive_c", "C:").replace("/", "\\")

    env = os.environ.copy()
    env['WINEPREFIX'] = WINEPREFIX
    env['WINEDLLPATH'] = "/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/lib/wine"

    # Run without /portable - keep existing profile/login
    command = [WINE_BIN, MT5_TERMINAL_PATH, f'/config:{ini_windows_path}']

    print(f"Launching MT5...")

    try:
        process = subprocess.Popen(
            command,
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            cwd=MT5_ROOT
        )

        print(f"MT5 started (PID: {process.pid})")
        print("Waiting for completion...")

        start_time = time.time()
        check_interval = 30

        while True:
            elapsed = int(time.time() - start_time)

            poll = process.poll()
            if poll is not None:
                print(f"MT5 completed after {elapsed}s (exit: {poll})")
                break

            if elapsed > 1800:  # 30 minutes timeout
                print(f"Timeout reached. Terminating...")
                cleanup_mt5_processes()
                return None

            print(f"  ... running ({elapsed}s)")
            time.sleep(check_interval)

        # Check for report
        report_xml = os.path.join(MT5_ROOT, f"{report_name}.xml")
        report_htm = os.path.join(MT5_ROOT, f"{report_name}.htm")

        if os.path.exists(report_xml) or os.path.exists(report_htm):
            print(f"SUCCESS: Report generated")
            report_path = report_xml if os.path.exists(report_xml) else report_htm
            return report_path
        else:
            print("WARNING: No report found")
            return None

    except Exception as e:
        print(f"ERROR: {e}")
        cleanup_mt5_processes()
        return None


def parse_xml_report(xml_path):
    """Extract key metrics from XML report."""
    try:
        with open(xml_path, 'r', encoding='utf-8') as f:
            content = f.read()

        metrics = {}

        # Extract key values using regex
        patterns = {
            'profit': r'<Profit>([-\d.]+)</Profit>',
            'profit_factor': r'<ProfitFactor>([\d.]+)</ProfitFactor>',
            'trades': r'<Trades>(\d+)</Trades>',
            'short_trades': r'<ShortTrades>(\d+)</ShortTrades>',
            'short_trades_won': r'<ShortTradesWon>(\d+)</ShortTradesWon>',
            'long_trades': r'<LongTrades>(\d+)</LongTrades>',
            'long_trades_won': r'<LongTradesWon>(\d+)</LongTradesWon>',
            'max_drawdown': r'<MaxDrawdown>([\d.]+)</MaxDrawdown>',
            'max_drawdown_pct': r'<MaxDrawdownPercent>([\d.]+)</MaxDrawdownPercent>',
        }

        for key, pattern in patterns.items():
            match = re.search(pattern, content, re.IGNORECASE)
            if match:
                metrics[key] = float(match.group(1))

        # Calculate win rates
        total_trades = metrics.get('trades', 0)
        short_won = metrics.get('short_trades_won', 0)
        short_total = metrics.get('short_trades', 0)
        long_won = metrics.get('long_trades_won', 0)
        long_total = metrics.get('long_trades', 0)

        total_won = short_won + long_won
        metrics['win_rate'] = (total_won / total_trades * 100) if total_trades > 0 else 0
        metrics['short_win_rate'] = (short_won / short_total * 100) if short_total > 0 else 0
        metrics['long_win_rate'] = (long_won / long_total * 100) if long_total > 0 else 0

        return metrics
    except Exception as e:
        print(f"Error parsing report: {e}")
        return None


def print_results_table(results):
    """Print comparison table of all test results."""
    print("\n" + "="*80)
    print("FEATURE TEST RESULTS COMPARISON")
    print("="*80)

    # Header
    headers = ["Metric"] + list(results.keys())
    col_width = 20

    print(f"{'Metric':<25}", end="")
    for name in results.keys():
        print(f"{name:<{col_width}}", end="")
    print()
    print("-" * (25 + len(results) * col_width))

    # Metrics to display
    metric_labels = {
        'profit': 'Net Profit',
        'profit_factor': 'Profit Factor',
        'trades': 'Total Trades',
        'win_rate': 'Win Rate %',
        'short_win_rate': 'Short Win %',
        'long_win_rate': 'Long Win %',
        'max_drawdown': 'Max Drawdown',
        'max_drawdown_pct': 'Max DD %',
    }

    for metric_key, label in metric_labels.items():
        print(f"{label:<25}", end="")
        for test_name, metrics in results.items():
            if metrics and metric_key in metrics:
                value = metrics[metric_key]
                if metric_key in ['win_rate', 'short_win_rate', 'long_win_rate', 'max_drawdown_pct']:
                    print(f"{value:.2f}%{'':<{col_width-6}}", end="")
                elif metric_key == 'profit':
                    print(f"${value:.2f}{'':<{col_width-8}}", end="")
                elif metric_key == 'profit_factor':
                    print(f"{value:.2f}{'':<{col_width-5}}", end="")
                elif metric_key == 'trades':
                    print(f"{int(value):<{col_width}}", end="")
                else:
                    print(f"{value:.2f}{'':<{col_width-5}}", end="")
            else:
                print(f"N/A{'':<{col_width-3}}", end="")
        print()

    print("="*80)


def main():
    """Run all feature tests."""
    print("="*60)
    print("TRENDSTRAT FEATURE TEST SUITE")
    print(f"Date: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print(f"Test Period: {FROM_DATE} to {TO_DATE}")
    print("="*60)

    # Skip warm-up - MT5 GUI should already be running
    # cleanup_mt5_processes()
    # warm_up_mt5()

    # Define tests
    tests = [
        ("Test1b_Tuned_Deadband", "test_deadband.set"),
        ("Test2_NeckBreaker", "test_nb.set"),
        ("Test3_All_Features", "test_all.set"),
    ]

    results = {}

    for test_name, set_file in tests:
        report_path = run_backtest(test_name, set_file)

        if report_path and report_path.endswith('.xml'):
            metrics = parse_xml_report(report_path)
            results[test_name] = metrics
        else:
            results[test_name] = None

        # Small pause between tests
        time.sleep(5)

    # Print comparison
    print_results_table(results)

    return results


if __name__ == "__main__":
    main()
