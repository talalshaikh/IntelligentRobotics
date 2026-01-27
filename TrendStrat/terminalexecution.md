You can run the MetaTrader 5 Strategy Tester via the command prompt by passing specific parameters to the terminal64.exe executable file using a configuration file (.ini). MT5 does not have direct command-line arguments for all tester parameters, relying instead on the configuration file method for automation. 
Step-by-Step Guide
Locate the MT5 Terminal: Find the path to your MetaTrader 5 terminal executable (e.g., "C:\Program Files\MetaTrader 5\terminal64.exe").
Create a Configuration File:
Open MetaTrader 5, go to the Strategy Tester (View -> Strategy Tester or Ctrl+R), and set up all your desired testing parameters (EA, symbol, timeframe, dates, etc.).
On the "Settings" tab, use the menu to save these settings as a .ini file in a location of your choice (e.g., C:\MT5_Tests\my_test_settings.ini).
Open this .ini file with a text editor to verify the settings. You may need to add or edit the following keys for full automation:
TestExpert=<full path to .ex5 file>
TestExpertParameters=<full path to .set file or leave empty>
TestSymbol=EURUSD
TestPeriod=H1
TestModel=0 (0 for Every tick, 1 for 1 minute OHLC, etc.)
TestOptimization=false (or true for optimization)
TestDateEnable=true
TestFromDate=YYYY.MM.DD
TestToDate=YYYY.MM.DD
TestReport=<full path to non-existing file for report output>
TestReplaceReport=true
TestShutdownTerminal=true (crucial for batch processing; closes MT5 when the test finishes)
Run from Command Prompt:
Open your Command Prompt or PowerShell.
Execute the MT5 terminal using the /config: parameter, specifying the path to your .ini file.
The basic command structure is:
bash
"C:\Path\To\Your\MetaTrader5\terminal64.exe" /config:"C:\MT5_Tests\my_test_settings.ini"
Ensure you use quotation marks around paths that contain spaces. 
Advanced Method (Batch Script)
For running multiple tests sequentially, a batch (.bat) file can list multiple commands. The TestShutdownTerminal=true setting in each .ini file ensures the process moves to the next command automatically. 