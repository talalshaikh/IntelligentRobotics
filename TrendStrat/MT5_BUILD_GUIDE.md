# MT5 Compilation & Testing Guide

## File Locations

### Source Files
- **EA Source:** `/Users/talalshaikh/Development/TrendStrat/TrendStratATR_cs.mq5`

### MT5 Installation (Wine on macOS)
- **MT5 App:** `/Applications/MetaTrader 5.app`
- **Wine Prefix:** `/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5`
- **Wine Binary:** `/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine64`

### MT5 Internal Paths (Windows paths via Wine)
- **Experts Folder:** `/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Experts/`
- **Compiled EA (.ex5):** `.../MQL5/Experts/TrendStratATR_cs.ex5`
- **MetaEditor:** `.../MetaTrader 5/metaeditor64.exe`
- **Terminal:** `.../MetaTrader 5/terminal64.exe`

### Log Files
- **MetaEditor Log:** `.../MetaTrader 5/Logs/metaeditor.log` (UTF-16LE encoded)
- **Compilation Log:** `.../MQL5/Experts/TrendStratATR_cs.log` (UTF-16LE encoded)
- **Tester Config:** `.../MetaTrader 5/Tester/config/metatester.ini`

---

## Compilation Process

### Step 1: Copy Source to MT5 Experts Folder
```bash
cp "/Users/talalshaikh/Development/TrendStrat/TrendStratATR_cs.mq5" \
   "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Experts/"
```

### Step 2: Compile via Wine MetaEditor
```bash
# Set Wine environment
export WINEPREFIX="/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5"
export WINEDLLPATH="/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/lib/wine"

# Navigate to MT5 folder and compile
cd "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5" && \
"/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine64" \
  metaeditor64.exe \
  /compile:"MQL5\\Experts\\TrendStratATR_cs.mq5" \
  /log 2>&1
```

### Step 3: Check Compilation Results

#### Check .ex5 file modification time:
```bash
ls -la "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Experts/TrendStratATR_cs.ex5"
```

#### Read MetaEditor log (last entries):
```bash
iconv -f UTF-16LE -t UTF-8 "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/Logs/metaeditor.log" 2>/dev/null | tail -10
```

#### Read EA-specific compilation log:
```bash
iconv -f UTF-16LE -t UTF-8 "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Experts/TrendStratATR_cs.log" 2>/dev/null
```

---

## Quick Compile Script (One-liner)

```bash
# Full compile pipeline
cp "/Users/talalshaikh/Development/TrendStrat/TrendStratATR_cs.mq5" "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Experts/" && \
WINEPREFIX="/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5" \
"/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine64" \
  "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/metaeditor64.exe" \
  /compile:"MQL5\\Experts\\TrendStratATR_cs.mq5" /log 2>&1 && \
iconv -f UTF-16LE -t UTF-8 "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Experts/TrendStratATR_cs.log" 2>/dev/null | grep -E "(error|warning|Result)"
```

---

## Expected Output

### Successful Compilation
```
Result: 0 errors, X warnings, XXXX msec elapsed, cpu='X64 Regular'
```

### Current Status (Jan 17, 2026)
- **Errors:** 0
- **Warnings:** 8 (all OrderCalcProfit return value warnings - non-critical)
- **EA File Size:** ~63KB (.ex5)

---

## Running Strategy Tester

### Option 1: Launch MT5 GUI
```bash
open "/Applications/MetaTrader 5.app"
```
Then use the Strategy Tester panel in the GUI.

### Option 2: Command-Line Tester (requires INI file)
Create a test.ini file with tester parameters, then:
```bash
WINEPREFIX="/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5" \
"/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine64" \
  "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/terminal64.exe" \
  /config:test.ini 2>&1
```

---

## Include Files Location

If the EA uses custom includes (like Timer.mqh, Ichimoku indicator), ensure they exist in:
```
/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Include/
```

To copy custom includes:
```bash
cp -r "/Users/talalshaikh/Development/TrendStrat/Include/"* \
   "/Users/talalshaikh/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Include/"
```

---

## Troubleshooting

### Wine HID Warnings
These are normal and can be ignored:
```
00cc:err:hid:handle_DeviceMatchingCallback Ignoring HID device...
```

### UTF-16 Log Files
MT5 logs are UTF-16LE encoded. Use `iconv` to convert:
```bash
iconv -f UTF-16LE -t UTF-8 logfile.log
```

### Compilation Errors
Check the EA-specific .log file in the same folder as the .mq5 source for detailed error messages with line numbers.
