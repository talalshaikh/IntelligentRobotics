import pandas as pd
from datetime import datetime
# We might need math.trunc, but int() conversion is often clearer
# import math 

def format_week_string(week_str):
    """
    Converts a week string from 'YYYY-MM-DD_to_YYYY-MM-DD' format
    to 'DD.MM.YYYY - DD.MM.YYYY'.
    """
    try:
        # Split the string into start and end date parts
        start_date_str, end_date_str = week_str.split('_to_')

        # Convert string dates to datetime objects
        start_date = datetime.strptime(start_date_str, '%Y-%m-%d')
        end_date = datetime.strptime(end_date_str, '%Y-%m-%d')

        # Format datetime objects into the desired string format
        return f"{start_date.strftime('%d.%m.%Y')} - {end_date.strftime('%d.%m.%Y')}"
    except (ValueError, IndexError):
        # Return the original string if parsing fails
        print(f"Warning: Could not parse date format for '{week_str}'.")
        return week_str

def parse_atr_data(file_path, sheet_name):
    """
    Parses an Excel file to find weeks matching two different ATR criteria,
    truncating to 4 decimal places for comparison.

    Criteria 1: 15Min ATR is greater than or equal to both 1H and 4H ATRs.
    Criteria 2: 1H ATR is greater than or equal to both 15Min and 4H ATRs.

    Args:
        file_path (str): The path to the Excel file.
        sheet_name (str): The name of the sheet containing the data.

    Returns:
        dict: A dictionary containing two lists of dictionaries:
              '15m_volatile': List for Criteria 1
              '1h_volatile': List for Criteria 2
    """
    try:
        # Read the specified sheet from the Excel file into a pandas DataFrame
        df = pd.read_excel(file_path, sheet_name=sheet_name)
    except FileNotFoundError:
        print(f"Error: The file was not found at '{file_path}'.")
        return {'15m_volatile': [], '1h_volatile': []}
    except Exception as e:
        print(f"An error occurred while reading the Excel file: {e}")
        return {'15m_volatile': [], '1h_volatile': []}

    # Group the data by the 'Week' column
    grouped = df.groupby('Week')
    
    volatile_15m_weeks = []
    volatile_1h_weeks = []

    # Iterate over each week's group of data
    for week, group in grouped:
        # Pivot and create a dictionary
        timeframe_data = group.set_index('Timeframe')['ATR_Range'].to_dict()

        # Check if all required timeframes are present
        required_timeframes = ['15Min', '1H', '4H']
        if all(tf in timeframe_data for tf in required_timeframes):
            # Get original ATR values
            atr_15m = timeframe_data['15Min']
            atr_1h = timeframe_data['1H']
            atr_4h = timeframe_data['4H']

            # --- MODIFICATION START ---
            # Truncate the values to 4 decimal places for comparison
            # We do this by multiplying by 10^4, converting to int (which truncates),
            # and dividing back by 10^4.
            atr_15m_trunc = int(atr_15m * 10000) / 10000.0
            atr_1h_trunc = int(atr_1h * 10000) / 10000.0
            atr_4h_trunc = int(atr_4h * 10000) / 10000.0
            # --- MODIFICATION END ---

            # Format the date string and create the data dictionary
            formatted_date = format_week_string(week)
            week_data = {
                'date': formatted_date,
                '15m_ATR': atr_15m,
                '1h_ATR': atr_1h,
                '4h_ATR': atr_4h
            }

            # --- MODIFICATION: Use truncated values for comparison ---

            # Condition 1: 15m ATR is the largest (or equal)
            if atr_15m_trunc >= atr_1h_trunc and atr_15m_trunc >= atr_4h_trunc:
                volatile_15m_weeks.append(week_data)

            # Condition 2: 1H ATR is the largest (or equal)
            if atr_1h_trunc >= atr_15m_trunc and atr_1h_trunc >= atr_4h_trunc:
                volatile_1h_weeks.append(week_data)

    # Return a dictionary containing both lists
    return {
        '15m_volatile': volatile_15m_weeks,
        '1h_volatile': volatile_1h_weeks
    }

# --- Main execution block ---
if __name__ == "__main__":
    # !!! IMPORTANT !!!
    # Replace 'Book1.xlsx' with the actual path to your Excel file.
    # Replace 'Sheet1' with the name of the sheet you want to analyze.
    EXCEL_FILE_PATH = 'Weekly_ATR_Volatility_Analysis_EURUSD_mt5.xlsx'
    SHEET_NAME = 'Summary'

    # Run the analysis
    results = parse_atr_data(EXCEL_FILE_PATH, SHEET_NAME)

    valid_15m_weeks = results['15m_volatile']
    valid_1h_weeks = results['1h_volatile']

    # --- Print results for Condition 1 (15m Volatile) ---
    print("\n--- Condition 1: Weeks where 15m ATR >= 1H AND 15m ATR >= 4H ---")
    print("(Comparison truncated to 4 decimal places)")
    if valid_15m_weeks:
        print(f"Found {len(valid_15m_weeks)} matching weeks:")
        for week_data in valid_15m_weeks:
            print(f"  Week: {week_data['date']} | "
                  f"15m ATR: {week_data['15m_ATR']:.5f} | "
                  f"1H ATR: {week_data['1h_ATR']:.5f} | "
                  f"4H ATR: {week_data['4h_ATR']:.5f}")
        for week_data in valid_15m_weeks:
            print(f"{week_data['date']}")
    else:
        print("No weeks matching the 15m ATR criteria were found.")

    # --- Print results for Condition 2 (1H Volatile) ---
    print("\n--- Condition 2: Weeks where 1H ATR >= 15m AND 1H ATR >= 4H ---")
    print("(Comparison truncated to 4 decimal places)")
    if valid_1h_weeks:
        print(f"Found {len(valid_1h_weeks)} matching weeks:")
        for week_data in valid_1h_weeks:
            print(f"  Week: {week_data['date']} | "
                  f"15m ATR: {week_data['15m_ATR']:.5f} | "
                  f"1H ATR: {week_data['1h_ATR']:.5f} | "
                  f"4H ATR: {week_data['4h_ATR']:.5f}")
        for week_data in valid_1h_weeks:
            print(f"{week_data['date']}")    
    else:
        print("No weeks matching the 1H ATR criteria were found.")
# import pandas as pd
# from datetime import datetime

# def format_week_string(week_str):
#     """
#     Converts a week string from 'YYYY-MM-DD_to_YYYY-MM-DD' format
#     to 'DD.MM.YYYY - DD.MM.YYYY'.
#     """
#     try:
#         # Split the string into start and end date parts
#         start_date_str, end_date_str = week_str.split('_to_')

#         # Convert string dates to datetime objects
#         start_date = datetime.strptime(start_date_str, '%Y-%m-%d')
#         end_date = datetime.strptime(end_date_str, '%Y-%m-%d')

#         # Format datetime objects into the desired string format
#         return f"{start_date.strftime('%d.%m.%Y')} - {end_date.strftime('%d.%m.%Y')}"
#     except (ValueError, IndexError):
#         # Return the original string if parsing fails
#         print(f"Warning: Could not parse date format for '{week_str}'.")
#         return week_str

# def parse_atr_data(file_path, sheet_name):
#     """
#     Parses an Excel file to find weeks where the 15Min ATR is greater than
#     or equal to both the 1H and 4H ATRs.

#     Args:
#         file_path (str): The path to the Excel file.
#         sheet_name (str): The name of the sheet containing the data.

#     Returns:
#         list: A list of formatted date strings that match the criteria.
#     """
#     try:
#         # Read the specified sheet from the Excel file into a pandas DataFrame
#         df = pd.read_excel(file_path, sheet_name=sheet_name)
#     except FileNotFoundError:
#         print(f"Error: The file was not found at '{file_path}'.")
#         return []
#     except Exception as e:
#         print(f"An error occurred while reading the Excel file: {e}")
#         return []

#     # Group the data by the 'Week' column to process each week's data together
#     grouped = df.groupby('Week')
    
#     matching_weeks = []

#     # Iterate over each week's group of data
#     for week, group in grouped:
#         # Pivot the data to make it easier to access ATR values by timeframe
#         # and convert it to a dictionary.
#         timeframe_data = group.set_index('Timeframe')['ATR_Range'].to_dict()

#         # Check if all required timeframes are present for the current week
#         required_timeframes = ['15Min', '1H', '4H']
#         if all(tf in timeframe_data for tf in required_timeframes):
#             atr_15m = timeframe_data['15Min']
#             atr_1h = timeframe_data['1H']
#             atr_4h = timeframe_data['4H']

#             # Apply the specified condition
#             if atr_15m >= atr_1h and atr_15m >= atr_4h:
#                 # If the condition is met, format the date string and add it to our list
#                 formatted_date = format_week_string(week)
#                 matching_weeks.append(formatted_date)

#     return matching_weeks

# # --- Main execution block ---
# if __name__ == "__main__":
#     # !!! IMPORTANT !!!
#     # Replace 'Book1.xlsx' with the actual path to your Excel file.
#     # Replace 'Sheet1' with the name of the sheet you want to analyze.
#     EXCEL_FILE_PATH = 'Weekly_ATR_Volatility_Analysis_EURUSD_old.xlsx'
#     SHEET_NAME = 'Summary'

#     # Run the analysis
#     valid_weeks = parse_atr_data(EXCEL_FILE_PATH, SHEET_NAME)

#     # Print the results
#     if valid_weeks:
#         print("Found weeks that match the ATR criteria:")
#         for week_date in valid_weeks:
#             print(week_date)
#     else:
#         print("No weeks matching the criteria were found.")
# https://gemini.google.com/share/19eccbcb5a01
