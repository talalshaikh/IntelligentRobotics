import subprocess
import os
import re
from datetime import datetime
import time
import io

def detect_encoding(file_path):
    """
    Detect the encoding of the file by checking BOM.
    """
    encodings = []
    with open(file_path, 'rb') as f:
        raw = f.read(4)

    # UTF-16 LE BOM
    if raw.startswith(b'\xff\xfe'):
        return 'utf-16-le'
    # UTF-16 BE BOM
    elif raw.startswith(b'\xfe\xff'):
        return 'utf-16-be'
    # UTF-8 BOM
    elif raw.startswith(b'\xef\xbb\xbf'):
        return 'utf-8-sig'
    # No BOM, try UTF-8
    else:
        try:
            with open(file_path, 'r', encoding='utf-8') as f:
                f.read()
            return 'utf-8'
        except UnicodeDecodeError:
            pass

    # Fall back to cp1252 (Windows ANSI)
    try:
        with open(file_path, 'r', encoding='cp1252') as f:
            f.read()
        return 'cp1252'
    except UnicodeDecodeError:
        return 'cp1252'  # Default fallback

    return 'utf-8'  # Ultimate fallback

def create_hourly_set_file(template_path, output_path, fixed_hour):
    """
    Creates a new .set file with a fixed TradeHour parameter, handling encoding.
    """
    try:
        encoding = detect_encoding(template_path)
        print(f"      Detected encoding: {encoding}")

        with open(template_path, 'r', encoding=encoding) as f:
            content = f.read()

        # More robust regex pattern for TradeHour line replacement
        new_tradehour_line = f"TradeHour={fixed_hour}||{fixed_hour}||1||{fixed_hour}||N"

        # Replace the TradeHour line with proper formatting
        content = re.sub(r"^\s*TradeHour=.*$", new_tradehour_line, content, flags=re.MULTILINE)

        # Ensure the file ends with a newline
        if not content.endswith('\n'):
            content += '\n'

        # Write with the same encoding
        with open(output_path, 'w', encoding=encoding) as f:
            f.write(content)
        return True
    except FileNotFoundError:
        print(f"      ❌ ERROR: Template .set file not found at '{template_path}'")
        return False
    except Exception as e:
        print(f"      ❌ ERROR: Failed to create hourly .set file: {e}")
        # Try to print first few bytes for debugging
        try:
            with open(template_path, 'rb') as f:
                first_bytes = f.read(10)
            print(f"      First 10 bytes: {first_bytes}")
        except:
            pass
        return False

def create_ini_file(ini_path, expert_path, set_filename, symbol, timeframe,
                    from_date, to_date, model, deposit, report_name,
                    forward_date=None):  # <-- Added forward_date parameter
    """
    Creates a properly formatted INI file for MT5 optimization.
    """
    try:
        # --- Conditionally set Forward Testing parameters ---
        if forward_date:
            forward_mode = "4"  # 4 = Custom forward date
            forward_date_line = f"ForwardDate={forward_date}"
        else:
            forward_mode = "0"  # 0 = No forward testing
            forward_date_line = ""
        # ----------------------------------------------------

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
Leverage=500
ForwardMode={forward_mode}
{forward_date_line}
Optimization=2
OptimizationCriterion=6
Report={report_name}
ReplaceReport=1
ShutdownTerminal=1
Visual=0
ExecutionMode=109
"""

        # Clean up potential blank line if forward_date_line is empty
        config_content = os.linesep.join([s for s in config_content.splitlines() if s])

        with open(ini_path, 'w', encoding='utf-8') as f:
            f.write(config_content)
        return True
    except Exception as e:
        print(f"      ❌ ERROR: Failed to create INI file: {e}")
        return False

def wait_for_mt5_completion(max_wait_time=3600):
    """
    Waits for MT5 process to complete with timeout.
    """
    start_time = time.time()
    while time.time() - start_time < max_wait_time:
        try:
            # Check if terminal64.exe process is still running
            result = subprocess.run(['tasklist', '/FI', 'IMAGENAME eq terminal64.exe'],
                                    capture_output=True, text=True, shell=True)
            if 'terminal64.exe' not in result.stdout:
                return True
        except Exception:
            pass
        time.sleep(10)  # Check every 10 seconds
    return False

def cleanup_mt5_processes():
    """
    Force cleanup any lingering MT5 processes.
    """
    try:
        subprocess.run("taskkill /f /im terminal64.exe", shell=True,
                       capture_output=True, timeout=30)
        time.sleep(2)
    except Exception:
        pass

# --- 1. CONFIGURATION: PLEASE UPDATE ALL PATHS ---

# Path to the MT5 terminal executable
MT5_TERMINAL_PATH = r"C:\Program Files\MetaTrader 5 EXNESS\terminal64.exe"

# Path to your list of date ranges to test
DATE_RANGES_FILE = r"D:\development\auto\date_ranges_forward.txt"

# Path where the final .xml reports will be saved
REPORTS_FOLDER = r"D:\development\auto\Reports"

# Path to the template .set file you created in the MT5 Strategy Tester UI
TEMPLATE_SET_FILE_PATH = r"D:\development\auto\config_template.set"

# Path to your MT5 installation's Tester profiles folder
TESTER_PROFILES_PATH = r"C:\Program Files\MetaTrader 5 EXNESS\MQL5\Profiles\Tester"

# Path for temporary INI files
TEMP_INI_FOLDER = r"D:\development\auto\Configs"

# --- 2. EA & TEST SETTINGS ---
# Path to the EA relative to the MQL5\\Experts\\ folder, WITHOUT .ex5
EXPERT_RELATIVE_PATH = "TrendStratATR_cs_fwd"
SYMBOL = "EURUSD"
TIMEFRAME = "M1"
DEPOSIT = "10000"
MODEL = "4"

def run_optimizations():
    """
    Main function to execute automated MT5 optimizations.
    """
    print("--- Starting Enhanced MT5 Automated Optimizer ---")

    # Setup directories
    os.makedirs(REPORTS_FOLDER, exist_ok=True)
    os.makedirs(TEMP_INI_FOLDER, exist_ok=True)

    # Verify critical paths exist
    if not os.path.exists(MT5_TERMINAL_PATH):
        print(f"❌ ERROR: MT5 terminal not found at: {MT5_TERMINAL_PATH}")
        return

    if not os.path.exists(TEMPLATE_SET_FILE_PATH):
        print(f"❌ ERROR: Template .set file not found at: {TEMPLATE_SET_FILE_PATH}")
        return

    if not os.path.exists(TESTER_PROFILES_PATH):
        print(f"❌ ERROR: Tester profiles path not found at: {TESTER_PROFILES_PATH}")
        return

    try:
        with open(DATE_RANGES_FILE, 'r', encoding='utf-8') as f:
            date_lines = f.readlines()
    except FileNotFoundError:
        print(f"❌ ERROR: Date ranges file not found at '{DATE_RANGES_FILE}'")
        return

    successful_runs = 0
    total_runs = 0

    for line in date_lines:
        line = line.strip()
        if not line or line.startswith('#'):  # Skip empty lines and comments
            continue

        try:
            # Unpack the three dates from the line
            parts = [d.strip() for d in line.split('-')]
            if len(parts) != 3:
                print(f"⚠️  Skipping invalid date line (expected 3 dates): '{line}'")
                continue

            start_date_str, forward_start_str, end_date_str = parts

            # Convert dates to MT5 format (YYYY.MM.DD)
            from_date = datetime.strptime(start_date_str, '%d.%m.%Y').strftime('%Y.%m.%d')
            forward_date = datetime.strptime(forward_start_str, '%d.%m.%Y').strftime('%Y.%m.%d')
            to_date = datetime.strptime(end_date_str, '%d.%m.%Y').strftime('%Y.%m.%d')

            print(f"\n--- Processing Range: Optimize {from_date} to {forward_date}, Forward Test to {to_date} ---")

        except ValueError as e:
            print(f"⚠️  Skipping invalid date line: '{line}'. Error: {e}")
            continue

        for hour in range(7, 23):
            total_runs += 1
            print(f"  > Starting optimization {total_runs} - TradeHour = {hour}")

            # Generate unique identifiers
            run_identifier = f"Opt_{from_date.replace('.', '')}_{to_date.replace('.', '')}_H{hour:02d}"
            set_filename = f"{run_identifier}.set"
            ini_filename = f"{run_identifier}.ini"

            # File paths
            hourly_set_filepath = os.path.join(TESTER_PROFILES_PATH, set_filename)
            ini_filepath = os.path.join(TEMP_INI_FOLDER, ini_filename)
            report_name = run_identifier # Report will be saved in MT5 root folder

            # Clean up any previous processes
            cleanup_mt5_processes()

            # 1. Create the .set file with fixed hour
            if not create_hourly_set_file(TEMPLATE_SET_FILE_PATH, hourly_set_filepath, hour):
                print(f"      ❌ Failed to create .set file for hour {hour}")
                continue

            # 2. Create the INI file
            if not create_ini_file(ini_filepath, EXPERT_RELATIVE_PATH, set_filename,
                                   SYMBOL, TIMEFRAME, from_date, to_date, MODEL,
                                   DEPOSIT, report_name, forward_date=forward_date): # <-- Pass forward_date
                print(f"      ❌ Failed to create INI file for hour {hour}")
                continue

            # 3. Run the optimization
            command = f'"{MT5_TERMINAL_PATH}" /config:"{ini_filepath}"'
            print(f"      🚀 Executing: {command}")

            try:
                # Start the process
                process = subprocess.Popen(command, shell=True,
                                           stdout=subprocess.PIPE,
                                           stderr=subprocess.PIPE)

                # Wait for completion with timeout
                if wait_for_mt5_completion(max_wait_time=1800):  # 30 minutes max
                    print(f"      ✅ Optimization completed for H{hour:02d}")
                    successful_runs += 1

                    # Verify report was created
                    if os.path.exists(os.path.join(os.path.dirname(MT5_TERMINAL_PATH), f"{report_name}.xml")):
                        print(f"      📊 Report saved: {report_name}.xml")
                    else:
                        print(f"      ⚠️  Warning: Report file not found")
                else:
                    print(f"      ❌ Optimization timed out for H{hour:02d}")
                    cleanup_mt5_processes()

            except Exception as e:
                print(f"      ❌ Error during optimization for H{hour:02d}: {e}")
                cleanup_mt5_processes()

            # Brief pause between runs
            time.sleep(5)

            # Optional: Clean up temporary files
            try:
                if os.path.exists(hourly_set_filepath):
                    # os.remove(hourly_set_filepath)
                    pass
                if os.path.exists(ini_filepath):
                    # os.remove(ini_filepath)
                    pass
            except Exception:
                pass

    print(f"\n--- Optimization Summary ---")
    print(f"Total runs attempted: {total_runs}")
    print(f"Successful runs: {successful_runs}")
    print(f"Success rate: {(successful_runs/total_runs*100):.1f}% " if total_runs > 0 else "N/A")
    print("--- All automated optimizations complete! ---")

if __name__ == "__main__":
    # Enhanced path validation
    critical_paths = [
        ("MT5_TERMINAL_PATH", MT5_TERMINAL_PATH),
        ("TESTER_PROFILES_PATH", TESTER_PROFILES_PATH),
        ("TEMPLATE_SET_FILE_PATH", TEMPLATE_SET_FILE_PATH),
        ("DATE_RANGES_FILE", DATE_RANGES_FILE)
    ]

    missing_paths = []
    for name, path in critical_paths:
        if "YourUsername" in path or "YOUR_TERMINAL_ID" in path or not os.path.exists(path):
            missing_paths.append(name)

    if missing_paths:
        print("!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!")
        print("!!! CRITICAL: Please update the following paths before running: !!!")
        for path_name in missing_paths:
            print(f"!!! - {path_name}")
        print("!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!")
    else:
        run_optimizations()