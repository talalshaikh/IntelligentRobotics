import sys
from datetime import datetime, timedelta

def process_date_file(filename="dates.txt"):
    """
    Reads a file containing date ranges and prints them in a new format.

    The input format per line is: "DD.MM.YYYY - DD.MM.YYYY"
    The output format per line is: "DD.MM.YYYY - DD.MM.YYYY - DD.MM.YYYY"
    
    Where:
    - Date 1 is the original start date.
    - Date 2 is the original end date + 2 days.
    - Date 3 is Date 2 + 12 days.
    """
    
    # Define the format for parsing and formatting dates
    date_format = "%d.%m.%Y"
    
    print(f"--- Processing file: {filename} ---")
    
    try:
        # Open the file for reading
        with open(filename, 'r') as f:
            # Read each line in the file
            for line in f:
                # Remove any leading/trailing whitespace (like newlines)
                line = line.strip()
                
                # Skip empty lines
                if not line:
                    continue
                
                try:
                    # Split the line into two date strings
                    # e.g., "02.01.2023 - 07.01.2023" becomes
                    # start_date_str = "02.01.2023"
                    # end_date_str = "07.01.2023"
                    start_date_str, end_date_str = line.split(' - ')
                    
                    # --- Date Calculation ---
                    
                    # 1. Parse the end date string into a datetime object
                    end_date_obj = datetime.strptime(end_date_str, date_format)
                    
                    # 2. Calculate the second date (end_date + 2 days)
                    date_2_obj = end_date_obj + timedelta(days=2)
                    
                    # 3. Calculate the third date (date_2 + 12 days)
                    date_3_obj = date_2_obj + timedelta(days=12)
                    
                    # 4. Format the new dates back into strings
                    date_2_str = date_2_obj.strftime(date_format)
                    date_3_str = date_3_obj.strftime(date_format)
                    
                    # Print the final formatted string
                    print(f"{start_date_str} - {date_2_str} - {date_3_str}")
                    
                except ValueError as e:
                    # Handle lines that don't match the expected format
                    print(f"Skipping malformed line: '{line}' ({e})", file=sys.stderr)
                    
    except FileNotFoundError:
        print(f"Error: The file '{filename}' was not found.", file=sys.stderr)
    except Exception as e:
        print(f"An unexpected error occurred: {e}", file=sys.stderr)

# --- Main execution ---
if __name__ == "__main__":
    # You can optionally pass a different filename as a command-line argument
    # Example: python process_dates.py my_other_dates.txt
    if len(sys.argv) > 1:
        input_file = sys.argv[1]
    else:
        input_file = "dates.txt"
        
    process_date_file(input_file)