//+------------------------------------------------------------------+
//|                                                       TVMT5.mq5  |
//|                                        TVMT5 Trade Executor EA   |
//|                             TradingView to MT5 Execution Bridge  |
//+------------------------------------------------------------------+
#property copyright "TVMT5"
#property version   "1.00"
#property description "Expert Advisor for executing trades from TVMT5 server"
#property strict

#include <Trade\Trade.mqh>

//--- Input parameters
input string   ServerURL = "http://localhost:8000";  // API Server URL
input string   APIKey = "";                          // EA API Key
input int      PollInterval = 2;                     // Poll interval (seconds)
input int      MaxSlippage = 3;                      // Max slippage (pips)
input int      MagicNumber = 123456;                 // Magic number for EA trades

//--- Global objects
CTrade trade;

//--- Structures
struct PendingTrade {
    string id;
    string instrument;
    string direction;
    double entry_price;
    double stop_loss;
    double take_profit;
    double lot_size;
    string execution_mode;
};

struct WatchedTrade {
    string id;
    string instrument;
    string direction;
    double entry_price;
    double stop_loss;
    double take_profit;
    double lot_size;
};

//--- Watchlist for wait_for_price trades
WatchedTrade WatchList[];
int WatchListCount = 0;

//--- Track reported closed trades to avoid duplicate reports
ulong ReportedClosedTickets[];
int ReportedClosedCount = 0;

//+------------------------------------------------------------------+
//| Expert initialization function                                     |
//+------------------------------------------------------------------+
int OnInit() {
    //--- Validate API key
    if(APIKey == "") {
        Print("ERROR: API Key not configured. Please set the EA API Key input parameter.");
        return INIT_PARAMETERS_INCORRECT;
    }

    //--- Validate server URL
    if(ServerURL == "") {
        Print("ERROR: Server URL not configured.");
        return INIT_PARAMETERS_INCORRECT;
    }

    //--- Configure trade object
    trade.SetExpertMagicNumber(MagicNumber);
    trade.SetDeviationInPoints(MaxSlippage * 10);
    trade.SetTypeFilling(ORDER_FILLING_IOC);

    //--- Initialize timer for periodic polling
    EventSetTimer(PollInterval);

    Print("=========================================");
    Print("TVMT5 EA Initialized Successfully");
    Print("Server URL: ", ServerURL);
    Print("Poll Interval: ", PollInterval, " seconds");
    Print("Magic Number: ", MagicNumber);
    Print("Max Slippage: ", MaxSlippage, " pips");
    Print("=========================================");

    //--- Send initial heartbeat
    SendHeartbeat();

    return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                   |
//+------------------------------------------------------------------+
void OnDeinit(const int reason) {
    EventKillTimer();
    Print("TVMT5 EA deinitialized. Reason: ", reason);
}

//+------------------------------------------------------------------+
//| Timer function - main polling loop                                 |
//+------------------------------------------------------------------+
void OnTimer() {
    //--- 1. Send heartbeat with account info
    SendHeartbeat();

    //--- 2. Check for pending trades from server
    CheckPendingTrades();

    //--- 3. Check watchlist for price triggers (wait_for_price trades)
    CheckWatchList();

    //--- 4. Monitor active positions for breakeven
    MonitorBreakeven();

    //--- 5. Check for closed positions and report
    CheckClosedPositions();
}

//+------------------------------------------------------------------+
//| Send heartbeat with account information                            |
//+------------------------------------------------------------------+
void SendHeartbeat() {
    string url = ServerURL + "/api/ea/heartbeat";
    string headers = "Content-Type: application/json\r\nX-EA-API-Key: " + APIKey;

    //--- Build JSON payload
    string body = StringFormat(
        "{\"balance\": %.2f, \"equity\": %.2f, \"margin\": %.2f, \"free_margin\": %.2f}",
        AccountInfoDouble(ACCOUNT_BALANCE),
        AccountInfoDouble(ACCOUNT_EQUITY),
        AccountInfoDouble(ACCOUNT_MARGIN),
        AccountInfoDouble(ACCOUNT_MARGIN_FREE)
    );

    char post[];
    char result[];
    string result_headers;

    StringToCharArray(body, post, 0, WHOLE_ARRAY, CP_UTF8);
    ArrayResize(post, ArraySize(post) - 1);  // Remove null terminator

    int res = WebRequest("POST", url, headers, 5000, post, result, result_headers);

    if(res == -1) {
        int error = GetLastError();
        if(error == 4060) {
            Print("ERROR: WebRequest failed. Please add '", ServerURL, "' to allowed URLs in Tools > Options > Expert Advisors");
        } else {
            Print("Heartbeat failed. Error: ", error);
        }
    }
}

//+------------------------------------------------------------------+
//| Check server for pending trades                                    |
//+------------------------------------------------------------------+
void CheckPendingTrades() {
    string url = ServerURL + "/api/ea/pending";
    string headers = "X-EA-API-Key: " + APIKey;

    char post[];
    char result[];
    string result_headers;

    int res = WebRequest("GET", url, headers, 5000, post, result, result_headers);

    if(res == -1) {
        int error = GetLastError();
        if(error != 4060) {  // Don't spam the log with URL not allowed error
            Print("Failed to fetch pending trades. Error: ", error);
        }
        return;
    }

    string response = CharArrayToString(result, 0, WHOLE_ARRAY, CP_UTF8);

    //--- Parse JSON array of trades
    if(StringFind(response, "[") == 0 && StringLen(response) > 2) {
        ParseAndProcessTrades(response);
    }
}

//+------------------------------------------------------------------+
//| Parse JSON response and process each trade                         |
//+------------------------------------------------------------------+
void ParseAndProcessTrades(string json) {
    int start = 0;

    while((start = StringFind(json, "{\"id\":", start)) != -1) {
        int end = StringFind(json, "}", start);
        if(end == -1) break;

        string tradeJson = StringSubstr(json, start, end - start + 1);

        PendingTrade pt;
        if(ParseTradeJson(tradeJson, pt)) {
            ProcessPendingTrade(pt);
        }

        start = end + 1;
    }
}

//+------------------------------------------------------------------+
//| Parse individual trade JSON object                                 |
//+------------------------------------------------------------------+
bool ParseTradeJson(string json, PendingTrade &pt) {
    pt.id = ExtractJsonString(json, "id");
    pt.instrument = ExtractJsonString(json, "instrument");
    pt.direction = ExtractJsonString(json, "direction");
    pt.entry_price = ExtractJsonDouble(json, "entry_price");
    pt.stop_loss = ExtractJsonDouble(json, "stop_loss");
    pt.take_profit = ExtractJsonDouble(json, "take_profit");
    pt.lot_size = ExtractJsonDouble(json, "lot_size");
    pt.execution_mode = ExtractJsonString(json, "execution_mode");

    //--- Validate required fields
    if(pt.id == "" || pt.instrument == "") {
        Print("Failed to parse trade JSON: missing required fields");
        return false;
    }

    return true;
}

//+------------------------------------------------------------------+
//| Extract string value from JSON                                     |
//+------------------------------------------------------------------+
string ExtractJsonString(string json, string key) {
    //--- Try with no space after colon
    string search = "\"" + key + "\":\"";
    int start = StringFind(json, search);

    //--- Try with space after colon
    if(start == -1) {
        search = "\"" + key + "\": \"";
        start = StringFind(json, search);
    }

    if(start == -1) return "";

    start += StringLen(search);
    int end = StringFind(json, "\"", start);

    if(end == -1) return "";

    return StringSubstr(json, start, end - start);
}

//+------------------------------------------------------------------+
//| Extract double value from JSON                                     |
//+------------------------------------------------------------------+
double ExtractJsonDouble(string json, string key) {
    //--- Try with no space after colon
    string search = "\"" + key + "\":";
    int start = StringFind(json, search);

    //--- Try with space after colon
    if(start == -1) {
        search = "\"" + key + "\": ";
        start = StringFind(json, search);
    }

    if(start == -1) return 0;

    start += StringLen(search);

    //--- Find end of number (until non-numeric character)
    int end = start;
    while(end < StringLen(json)) {
        ushort c = StringGetCharacter(json, end);
        if(c != '.' && c != '-' && (c < '0' || c > '9')) break;
        end++;
    }

    string numStr = StringSubstr(json, start, end - start);
    return StringToDouble(numStr);
}

//+------------------------------------------------------------------+
//| Process a pending trade based on execution mode                    |
//+------------------------------------------------------------------+
void ProcessPendingTrade(PendingTrade &pt) {
    Print("Processing trade: ", pt.id, " ", pt.instrument, " ", pt.direction, " mode=", pt.execution_mode);

    if(pt.execution_mode == "immediate") {
        ExecuteTrade(pt);
    } else {
        //--- Add to watchlist for price monitoring
        AddToWatchList(pt);
    }
}

//+------------------------------------------------------------------+
//| Execute a trade immediately                                        |
//+------------------------------------------------------------------+
void ExecuteTrade(PendingTrade &pt) {
    string symbol = pt.instrument;

    //--- Ensure symbol is available
    if(!SymbolSelect(symbol, true)) {
        Print("ERROR: Symbol not found or cannot be selected: ", symbol);
        return;
    }

    //--- Refresh rates
    MqlTick tick;
    if(!SymbolInfoTick(symbol, tick)) {
        Print("ERROR: Cannot get tick for ", symbol);
        return;
    }

    //--- Determine order type and execution price
    ENUM_ORDER_TYPE orderType;
    double price;

    if(pt.direction == "BUY") {
        orderType = ORDER_TYPE_BUY;
        price = tick.ask;
    } else {
        orderType = ORDER_TYPE_SELL;
        price = tick.bid;
    }

    //--- Normalize price values
    int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
    price = NormalizeDouble(price, digits);
    double sl = NormalizeDouble(pt.stop_loss, digits);
    double tp = NormalizeDouble(pt.take_profit, digits);
    double lots = NormalizeDouble(pt.lot_size, 2);

    //--- Execute the trade
    string comment = "TVMT5: " + pt.id;

    bool success = trade.PositionOpen(
        symbol,
        orderType,
        lots,
        price,
        sl,
        tp,
        comment
    );

    if(success) {
        ulong ticket = trade.ResultOrder();
        double executedPrice = trade.ResultPrice();

        Print("Trade EXECUTED: ", symbol, " ", pt.direction,
              " Lots: ", lots,
              " Price: ", executedPrice,
              " SL: ", sl,
              " TP: ", tp,
              " Ticket: ", ticket);

        //--- Report to server
        ReportExecuted(pt.id, ticket, executedPrice);
    } else {
        Print("Trade FAILED: ", symbol, " ", pt.direction,
              " Error: ", trade.ResultRetcode(),
              " - ", trade.ResultRetcodeDescription());
    }
}

//+------------------------------------------------------------------+
//| Add trade to watchlist for price monitoring                        |
//+------------------------------------------------------------------+
void AddToWatchList(PendingTrade &pt) {
    //--- Check if already in watchlist
    for(int i = 0; i < WatchListCount; i++) {
        if(WatchList[i].id == pt.id) {
            return;  // Already watching this trade
        }
    }

    //--- Add to watchlist
    ArrayResize(WatchList, WatchListCount + 1);
    WatchList[WatchListCount].id = pt.id;
    WatchList[WatchListCount].instrument = pt.instrument;
    WatchList[WatchListCount].direction = pt.direction;
    WatchList[WatchListCount].entry_price = pt.entry_price;
    WatchList[WatchListCount].stop_loss = pt.stop_loss;
    WatchList[WatchListCount].take_profit = pt.take_profit;
    WatchList[WatchListCount].lot_size = pt.lot_size;
    WatchListCount++;

    Print("Added to WATCHLIST: ", pt.instrument, " ", pt.direction,
          " waiting for price ", pt.entry_price);
}

//+------------------------------------------------------------------+
//| Check watchlist for price triggers                                 |
//+------------------------------------------------------------------+
void CheckWatchList() {
    for(int i = WatchListCount - 1; i >= 0; i--) {
        string symbol = WatchList[i].instrument;

        //--- Get current prices
        MqlTick tick;
        if(!SymbolInfoTick(symbol, tick)) continue;

        double entry = WatchList[i].entry_price;
        bool triggered = false;

        //--- Check if price has reached entry level
        if(WatchList[i].direction == "BUY") {
            //--- For BUY, trigger when ask price drops to or below entry
            triggered = (tick.ask <= entry);
        } else {
            //--- For SELL, trigger when bid price rises to or above entry
            triggered = (tick.bid >= entry);
        }

        if(triggered) {
            Print("Price trigger for ", symbol, ": ", WatchList[i].direction,
                  " entry ", entry, " reached");

            //--- Convert watchlist item to pending trade and execute
            PendingTrade pt;
            pt.id = WatchList[i].id;
            pt.instrument = WatchList[i].instrument;
            pt.direction = WatchList[i].direction;
            pt.entry_price = WatchList[i].entry_price;
            pt.stop_loss = WatchList[i].stop_loss;
            pt.take_profit = WatchList[i].take_profit;
            pt.lot_size = WatchList[i].lot_size;
            pt.execution_mode = "immediate";

            ExecuteTrade(pt);
            RemoveFromWatchList(i);
        }
    }
}

//+------------------------------------------------------------------+
//| Remove trade from watchlist by index                               |
//+------------------------------------------------------------------+
void RemoveFromWatchList(int index) {
    //--- Shift elements down
    for(int i = index; i < WatchListCount - 1; i++) {
        WatchList[i] = WatchList[i + 1];
    }
    WatchListCount--;
    ArrayResize(WatchList, WatchListCount);
}

//+------------------------------------------------------------------+
//| Monitor positions for breakeven trigger (1:1 risk/reward)          |
//+------------------------------------------------------------------+
void MonitorBreakeven() {
    for(int i = PositionsTotal() - 1; i >= 0; i--) {
        ulong ticket = PositionGetTicket(i);
        if(ticket == 0) continue;

        if(!PositionSelectByTicket(ticket)) continue;

        //--- Only manage our positions
        if(PositionGetInteger(POSITION_MAGIC) != MagicNumber) continue;

        string symbol = PositionGetString(POSITION_SYMBOL);
        double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
        double currentSL = PositionGetDouble(POSITION_SL);
        double tp = PositionGetDouble(POSITION_TP);
        long posType = PositionGetInteger(POSITION_TYPE);

        //--- Skip if already at breakeven (SL is close to open price)
        double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
        if(MathAbs(currentSL - openPrice) < point * 10) continue;

        //--- Calculate distances
        double slDistance = MathAbs(openPrice - currentSL);

        //--- Get current price based on position type
        MqlTick tick;
        if(!SymbolInfoTick(symbol, tick)) continue;

        double currentPrice;
        if(posType == POSITION_TYPE_BUY) {
            currentPrice = tick.bid;  // Use bid for closing BUY
        } else {
            currentPrice = tick.ask;  // Use ask for closing SELL
        }

        //--- Calculate profit distance
        double profitDistance;
        if(posType == POSITION_TYPE_BUY) {
            profitDistance = currentPrice - openPrice;
        } else {
            profitDistance = openPrice - currentPrice;
        }

        //--- Check if profit >= risk (1:1)
        if(profitDistance >= slDistance) {
            //--- Move SL to breakeven (entry price)
            int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
            double newSL = NormalizeDouble(openPrice, digits);

            if(trade.PositionModify(ticket, newSL, tp)) {
                Print("BREAKEVEN set for ticket ", ticket,
                      " SL moved to ", newSL);

                //--- Report to server
                ReportBreakeven(ticket);
            } else {
                Print("Failed to set breakeven for ticket ", ticket,
                      " Error: ", trade.ResultRetcode());
            }
        }
    }
}

//+------------------------------------------------------------------+
//| Check for closed positions and report to server                    |
//+------------------------------------------------------------------+
void CheckClosedPositions() {
    //--- Look at recent history
    datetime from = TimeCurrent() - PollInterval * 3;
    datetime to = TimeCurrent();

    if(!HistorySelect(from, to)) return;

    for(int i = HistoryDealsTotal() - 1; i >= 0; i--) {
        ulong dealTicket = HistoryDealGetTicket(i);
        if(dealTicket == 0) continue;

        //--- Only process our trades
        if(HistoryDealGetInteger(dealTicket, DEAL_MAGIC) != MagicNumber) continue;

        //--- Only process exit deals
        if(HistoryDealGetInteger(dealTicket, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue;

        //--- Get position ticket
        ulong posTicket = HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);

        //--- Check if already reported
        if(IsAlreadyReported(posTicket)) continue;

        //--- Get close details
        double profit = HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
        double closePrice = HistoryDealGetDouble(dealTicket, DEAL_PRICE);

        //--- Determine close reason
        string reason;
        if(profit >= 0) {
            reason = "tp";
        } else {
            reason = "sl";
        }

        //--- Report to server
        ReportClosed(posTicket, closePrice, profit, reason);

        //--- Mark as reported
        MarkAsReported(posTicket);

        Print("Position CLOSED: ticket ", posTicket,
              " Price: ", closePrice,
              " P/L: ", profit,
              " Reason: ", reason);
    }
}

//+------------------------------------------------------------------+
//| Check if position was already reported as closed                   |
//+------------------------------------------------------------------+
bool IsAlreadyReported(ulong ticket) {
    for(int i = 0; i < ReportedClosedCount; i++) {
        if(ReportedClosedTickets[i] == ticket) return true;
    }
    return false;
}

//+------------------------------------------------------------------+
//| Mark position as reported                                          |
//+------------------------------------------------------------------+
void MarkAsReported(ulong ticket) {
    ArrayResize(ReportedClosedTickets, ReportedClosedCount + 1);
    ReportedClosedTickets[ReportedClosedCount] = ticket;
    ReportedClosedCount++;

    //--- Keep array size reasonable (last 1000 tickets)
    if(ReportedClosedCount > 1000) {
        for(int i = 0; i < ReportedClosedCount - 500; i++) {
            ReportedClosedTickets[i] = ReportedClosedTickets[i + 500];
        }
        ReportedClosedCount -= 500;
        ArrayResize(ReportedClosedTickets, ReportedClosedCount);
    }
}

//+------------------------------------------------------------------+
//| Report trade execution to server                                   |
//+------------------------------------------------------------------+
void ReportExecuted(string tradeId, ulong ticket, double price) {
    string url = ServerURL + "/api/ea/executed";
    string headers = "Content-Type: application/json\r\nX-EA-API-Key: " + APIKey;

    string body = StringFormat(
        "{\"trade_id\": \"%s\", \"mt5_ticket\": %I64u, \"executed_price\": %.5f}",
        tradeId, ticket, price
    );

    char post[];
    char result[];
    string result_headers;

    StringToCharArray(body, post, 0, WHOLE_ARRAY, CP_UTF8);
    ArrayResize(post, ArraySize(post) - 1);

    int res = WebRequest("POST", url, headers, 5000, post, result, result_headers);

    if(res == -1) {
        Print("Failed to report execution. Error: ", GetLastError());
    } else {
        Print("Execution reported for trade ", tradeId);
    }
}

//+------------------------------------------------------------------+
//| Report breakeven trigger to server                                 |
//+------------------------------------------------------------------+
void ReportBreakeven(ulong ticket) {
    string url = ServerURL + "/api/ea/breakeven";
    string headers = "Content-Type: application/json\r\nX-EA-API-Key: " + APIKey;

    string body = StringFormat("{\"mt5_ticket\": %I64u}", ticket);

    char post[];
    char result[];
    string result_headers;

    StringToCharArray(body, post, 0, WHOLE_ARRAY, CP_UTF8);
    ArrayResize(post, ArraySize(post) - 1);

    int res = WebRequest("POST", url, headers, 5000, post, result, result_headers);

    if(res == -1) {
        Print("Failed to report breakeven. Error: ", GetLastError());
    } else {
        Print("Breakeven reported for ticket ", ticket);
    }
}

//+------------------------------------------------------------------+
//| Report position closed to server                                   |
//+------------------------------------------------------------------+
void ReportClosed(ulong ticket, double closePrice, double profit, string reason) {
    string url = ServerURL + "/api/ea/closed";
    string headers = "Content-Type: application/json\r\nX-EA-API-Key: " + APIKey;

    string body = StringFormat(
        "{\"mt5_ticket\": %I64u, \"close_price\": %.5f, \"profit_loss\": %.2f, \"close_reason\": \"%s\"}",
        ticket, closePrice, profit, reason
    );

    char post[];
    char result[];
    string result_headers;

    StringToCharArray(body, post, 0, WHOLE_ARRAY, CP_UTF8);
    ArrayResize(post, ArraySize(post) - 1);

    int res = WebRequest("POST", url, headers, 5000, post, result, result_headers);

    if(res == -1) {
        Print("Failed to report closed position. Error: ", GetLastError());
    } else {
        Print("Closed position reported for ticket ", ticket);
    }
}

//+------------------------------------------------------------------+
//| OnTick function - not used (timer-based polling)                   |
//+------------------------------------------------------------------+
void OnTick() {
    //--- Timer-based polling is used instead
}
//+------------------------------------------------------------------+
