#!/bin/bash
#
# Remote MT5 Testing Script
# Compiles EA on Mac, runs backtests on Windows via Tailscale SSH
#

set -e

# ============================================================
# CONFIGURATION - EDIT THESE VALUES
# ============================================================

# Tailscale connection (run 'tailscale status' to find hostname)
WINDOWS_HOST=""  # e.g., "windows-pc" or "windows-pc.tailnet-name.ts.net"
WINDOWS_USER=""  # e.g., "YourUsername"

# Local paths (Mac)
LOCAL_MQ5="/Users/talalshaikh/Development/TrendStrat/TrendStratATR_cs.mq5"
LOCAL_SETS_DIR="/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Profiles/Tester"
LOCAL_REPORTS_DIR="/Users/talalshaikh/Development/TrendStrat/reports"

# Wine/MT5 paths (Mac)
WINEPREFIX="$HOME/Library/Application Support/net.metaquotes.wine.metatrader5"
WINE_BIN="/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine64"
MT5_PATH="$WINEPREFIX/drive_c/Program Files/MetaTrader 5"
METAEDITOR="$MT5_PATH/MetaEditor64.exe"

# Remote paths (Windows) - Use forward slashes for SCP, backslashes for Windows commands
REMOTE_BASE_SCP="D:/Dropbox/MT5Testing"
REMOTE_BASE_WIN="D:\\Dropbox\\MT5Testing"

# Test parameters
SYMBOL="EURUSD"
TIMEFRAME="M1"
FROM_DATE="2025.12.01"
TO_DATE="2026.01.15"
MODEL=2  # Real ticks (99% quality data)
DEPOSIT=10000
TIMEOUT=600  # 10 minutes max per test

# Tests to run: "TestName:set_file.set"
TESTS=(
    "Test1b_Deadband:test_deadband.set"
    "Test2_NeckBreaker:test_nb.set"
    "Test3_AllFeatures:test_all.set"
)

# ============================================================
# COLORS AND FORMATTING
# ============================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[✓]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# ============================================================
# VALIDATION
# ============================================================

validate_config() {
    log_info "Validating configuration..."

    if [ -z "$WINDOWS_HOST" ] || [ -z "$WINDOWS_USER" ]; then
        log_error "WINDOWS_HOST and WINDOWS_USER must be set in the script"
        log_info "Edit this script and set:"
        log_info "  WINDOWS_HOST=\"your-windows-hostname\""
        log_info "  WINDOWS_USER=\"your-username\""
        log_info ""
        log_info "Run 'tailscale status' to find your Windows machine's hostname"
        exit 1
    fi

    if [ ! -f "$LOCAL_MQ5" ]; then
        log_error "Source file not found: $LOCAL_MQ5"
        exit 1
    fi

    if [ ! -f "$WINE_BIN" ]; then
        log_error "Wine not found: $WINE_BIN"
        exit 1
    fi

    # Test SSH connection
    log_info "Testing SSH connection to $WINDOWS_USER@$WINDOWS_HOST..."
    if ! ssh -o ConnectTimeout=10 "$WINDOWS_USER@$WINDOWS_HOST" "echo Connected" &>/dev/null; then
        log_error "Cannot connect to Windows machine via SSH"
        log_info "Make sure Tailscale SSH is enabled on the Windows machine"
        log_info "Run: tailscale up --ssh"
        exit 1
    fi
    log_success "SSH connection successful"
}

# ============================================================
# COMPILATION
# ============================================================

compile_ea() {
    log_info "Compiling TrendStratATR_cs.mq5..."

    # Convert path for Wine
    local wine_mq5_path="C:\\Users\\talalshaikh\\Development\\TrendStrat\\TrendStratATR_cs.mq5"

    # Create a Windows-style path
    local mq5_dir=$(dirname "$LOCAL_MQ5")
    local mq5_name=$(basename "$LOCAL_MQ5")

    export WINEPREFIX

    # Run MetaEditor to compile
    # MetaEditor64.exe /compile:"path\to\file.mq5" /log
    cd "$mq5_dir"

    "$WINE_BIN" "$METAEDITOR" /compile:"$mq5_name" /log 2>/dev/null || true

    # Check for compiled file
    local ex5_file="${LOCAL_MQ5%.mq5}.ex5"

    # Wait a moment for compilation
    sleep 2

    if [ -f "$ex5_file" ]; then
        local ex5_size=$(ls -lh "$ex5_file" | awk '{print $5}')
        log_success "Compilation successful: $(basename "$ex5_file") ($ex5_size)"
        return 0
    else
        # Check compilation log
        local log_file="${LOCAL_MQ5%.mq5}.log"
        if [ -f "$log_file" ]; then
            log_error "Compilation failed. Log output:"
            cat "$log_file"
        else
            log_error "Compilation failed. No .ex5 file generated."
        fi
        return 1
    fi
}

# ============================================================
# FILE TRANSFER
# ============================================================

setup_remote_dirs() {
    log_info "Setting up remote directories..."

    ssh "$WINDOWS_USER@$WINDOWS_HOST" "
        if not exist \"D:\\Dropbox\\MT5Testing\\ea\" mkdir \"D:\\Dropbox\\MT5Testing\\ea\"
        if not exist \"D:\\Dropbox\\MT5Testing\\sets\" mkdir \"D:\\Dropbox\\MT5Testing\\sets\"
        if not exist \"D:\\Dropbox\\MT5Testing\\configs\" mkdir \"D:\\Dropbox\\MT5Testing\\configs\"
        if not exist \"D:\\Dropbox\\MT5Testing\\reports\" mkdir \"D:\\Dropbox\\MT5Testing\\reports\"
    " 2>/dev/null || {
        # Try PowerShell if cmd fails
        ssh "$WINDOWS_USER@$WINDOWS_HOST" "powershell -Command \"
            New-Item -ItemType Directory -Force -Path 'D:\\Dropbox\\MT5Testing\\ea' | Out-Null
            New-Item -ItemType Directory -Force -Path 'D:\\Dropbox\\MT5Testing\\sets' | Out-Null
            New-Item -ItemType Directory -Force -Path 'D:\\Dropbox\\MT5Testing\\configs' | Out-Null
            New-Item -ItemType Directory -Force -Path 'D:\\Dropbox\\MT5Testing\\reports' | Out-Null
        \""
    }

    log_success "Remote directories ready"
}

transfer_files() {
    log_info "Transferring files to Windows..."

    # Transfer EA
    local ex5_file="${LOCAL_MQ5%.mq5}.ex5"
    local ex5_size=$(ls -lh "$ex5_file" | awk '{print $5}')
    scp -q "$ex5_file" "$WINDOWS_USER@$WINDOWS_HOST:$REMOTE_BASE_SCP/ea/"
    log_success "TrendStratATR_cs.ex5 ($ex5_size)"

    # Transfer set files
    for test in "${TESTS[@]}"; do
        local set_file="${test#*:}"
        local set_path="$LOCAL_SETS_DIR/$set_file"

        if [ -f "$set_path" ]; then
            scp -q "$set_path" "$WINDOWS_USER@$WINDOWS_HOST:$REMOTE_BASE_SCP/sets/"
            log_success "$set_file"
        else
            log_warning "Set file not found: $set_file"
        fi
    done
}

# ============================================================
# MT5 PATH DISCOVERY
# ============================================================

find_mt5_path() {
    log_info "Locating MT5 on Windows..."

    # Try common paths
    local paths=(
        "C:\\Program Files\\MetaTrader 5\\terminal64.exe"
        "C:\\Program Files (x86)\\MetaTrader 5\\terminal64.exe"
        "D:\\Program Files\\MetaTrader 5\\terminal64.exe"
        "C:\\MT5\\terminal64.exe"
    )

    for path in "${paths[@]}"; do
        if ssh "$WINDOWS_USER@$WINDOWS_HOST" "if exist \"$path\" echo found" 2>/dev/null | grep -q "found"; then
            MT5_TERMINAL="$path"
            log_success "Found MT5 at: $path"
            return 0
        fi
    done

    # Search for it
    log_info "Searching for MT5..."
    MT5_TERMINAL=$(ssh "$WINDOWS_USER@$WINDOWS_HOST" "powershell -Command \"
        Get-ChildItem -Path 'C:\\','D:\\' -Recurse -Filter 'terminal64.exe' -ErrorAction SilentlyContinue |
        Where-Object { \$_.DirectoryName -like '*MetaTrader*' } |
        Select-Object -First 1 -ExpandProperty FullName
    \"" 2>/dev/null | tr -d '\r')

    if [ -n "$MT5_TERMINAL" ]; then
        log_success "Found MT5 at: $MT5_TERMINAL"
        return 0
    else
        log_error "Could not find MT5 terminal64.exe on Windows"
        return 1
    fi
}

# ============================================================
# RUN TESTS
# ============================================================

generate_ini() {
    local test_name="$1"
    local set_file="$2"

    local ini_content="[Tester]
Expert=${REMOTE_BASE_WIN}\\ea\\TrendStratATR_cs.ex5
ExpertParameters=${REMOTE_BASE_WIN}\\sets\\${set_file}
Symbol=${SYMBOL}
Period=${TIMEFRAME}
FromDate=${FROM_DATE}
ToDate=${TO_DATE}
Model=${MODEL}
Deposit=${DEPOSIT}
Report=${REMOTE_BASE_WIN}\\reports\\${test_name}.xml
ReplaceReport=1
ShutdownTerminal=1
Visual=0"

    # Write INI file on Windows
    ssh "$WINDOWS_USER@$WINDOWS_HOST" "powershell -Command \"
        Set-Content -Path '${REMOTE_BASE_WIN}\\configs\\current_test.ini' -Value @'
${ini_content}
'@
    \""
}

run_single_test() {
    local test_name="$1"
    local set_file="$2"
    local test_num="$3"
    local total_tests="$4"

    echo ""
    log_info "[TEST $test_num/$total_tests] $test_name"

    # Generate INI
    echo "  → Generating INI config..."
    generate_ini "$test_name" "$set_file"

    # Clear any existing report
    ssh "$WINDOWS_USER@$WINDOWS_HOST" "del /q \"${REMOTE_BASE_WIN}\\reports\\${test_name}.xml\" 2>nul" 2>/dev/null || true

    # Launch MT5
    echo "  → Launching MT5 Strategy Tester..."
    ssh "$WINDOWS_USER@$WINDOWS_HOST" "start \"\" \"$MT5_TERMINAL\" /config:\"${REMOTE_BASE_WIN}\\configs\\current_test.ini\"" 2>/dev/null

    # Wait for completion
    echo "  → Running (Model: Real Ticks)..."
    local elapsed=0
    local start_time=$(date +%s)

    while true; do
        sleep 5
        elapsed=$(($(date +%s) - start_time))

        # Check if MT5 is still running
        if ! ssh "$WINDOWS_USER@$WINDOWS_HOST" "tasklist /FI \"IMAGENAME eq terminal64.exe\" 2>nul | findstr terminal64" &>/dev/null; then
            break
        fi

        # Timeout check
        if [ $elapsed -ge $TIMEOUT ]; then
            log_warning "Test timed out after ${TIMEOUT}s, killing MT5..."
            ssh "$WINDOWS_USER@$WINDOWS_HOST" "taskkill /IM terminal64.exe /F" 2>/dev/null || true
            break
        fi

        printf "\r  → Running... (%ds)" $elapsed
    done

    printf "\r  → Completed in %ds                    \n" $elapsed

    # Check for report
    if ssh "$WINDOWS_USER@$WINDOWS_HOST" "if exist \"${REMOTE_BASE_WIN}\\reports\\${test_name}.xml\" echo found" 2>/dev/null | grep -q "found"; then
        log_success "Report saved: ${test_name}.xml"
        return 0
    else
        log_warning "No report generated for $test_name"
        return 1
    fi
}

run_all_tests() {
    local total=${#TESTS[@]}
    local num=0

    for test in "${TESTS[@]}"; do
        num=$((num + 1))
        local test_name="${test%%:*}"
        local set_file="${test#*:}"

        run_single_test "$test_name" "$set_file" "$num" "$total"
    done
}

# ============================================================
# COLLECT RESULTS
# ============================================================

fetch_reports() {
    log_info "Downloading reports..."

    mkdir -p "$LOCAL_REPORTS_DIR"

    scp -q "$WINDOWS_USER@$WINDOWS_HOST:$REMOTE_BASE_SCP/reports/*.xml" "$LOCAL_REPORTS_DIR/" 2>/dev/null || {
        log_warning "No reports to download"
    }

    log_success "Reports saved to: $LOCAL_REPORTS_DIR"
}

parse_xml_value() {
    local file="$1"
    local tag="$2"

    if [ -f "$file" ]; then
        grep -oP "(?<=<$tag>)[^<]+" "$file" 2>/dev/null | head -1 || echo "N/A"
    else
        echo "N/A"
    fi
}

display_results() {
    echo ""
    echo "============================================================"
    echo "RESULTS COMPARISON"
    echo "============================================================"

    # Header
    printf "%-20s" "Metric"
    for test in "${TESTS[@]}"; do
        local test_name="${test%%:*}"
        printf "%-18s" "$test_name"
    done
    echo ""
    echo "------------------------------------------------------------"

    # Metrics to extract
    local metrics=("Profit" "TotalTrades" "ProfitFactor" "MaxDrawdown" "WinRate")
    local labels=("Net Profit" "Total Trades" "Profit Factor" "Max Drawdown" "Win Rate %")

    for i in "${!metrics[@]}"; do
        printf "%-20s" "${labels[$i]}"

        for test in "${TESTS[@]}"; do
            local test_name="${test%%:*}"
            local report="$LOCAL_REPORTS_DIR/${test_name}.xml"

            if [ -f "$report" ]; then
                local value=$(parse_xml_value "$report" "${metrics[$i]}")
                printf "%-18s" "$value"
            else
                printf "%-18s" "N/A"
            fi
        done
        echo ""
    done

    echo "============================================================"
    echo ""
    echo "Reports saved to: $LOCAL_REPORTS_DIR"
}

# ============================================================
# MAIN
# ============================================================

main() {
    echo ""
    echo "============================================================"
    echo "TRENDSTRAT REMOTE TEST SUITE"
    echo "============================================================"
    echo ""

    validate_config

    echo ""
    if ! compile_ea; then
        log_error "Compilation failed, aborting"
        exit 1
    fi

    echo ""
    setup_remote_dirs
    transfer_files

    echo ""
    find_mt5_path

    run_all_tests

    echo ""
    fetch_reports
    display_results
}

# Run main
main "$@"
