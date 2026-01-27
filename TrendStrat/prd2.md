Review this PRD and tell me what do you think 

Here is a comprehensive Product Requirements Document (PRD) for building an Expert Advisor (EA) based on the Neural Net Strategy detailed in the video.
Since "Expert Advisor" typically refers to the MetaTrader (MT4/MT5) ecosystem, this PRD assumes a modern architecture using MT5 (which supports Python integration or ONNX models) to handle the deep learning requirements effectively.
Product Requirements Document: NeuralNet TCN-Risk EA
Version: 1.0
Status: Draft
Date: January 17, 2026
1. Executive Summary
The NeuralNet TCN-Risk EA is an automated trading system designed to trade equity indices (specifically S&P 500 / SPY). It utilizes a deep learning model (Temporal Convolutional Network) to predict price direction and overlays a proprietary "Risk Map" to dynamically size positions based on volatility forecasts.
Core Objective: Replicate the high Sharpe Ratio (>3.0) and low Drawdown (<2.0%) seen in the prototype by strictly adhering to the "Deadband" and "Inverse Volatility Scaling" logic.
2. Technical Architecture
Due to the complexity of TCNs, the system requires a hybrid architecture:
 * Execution Layer (MT5/C++): Handles market data subscription, order sending, and account management.
 * Inference Layer (Python/ONNX): Handles the TCN model processing and complex matrix operations for feature engineering.
Recommended Approach: MT5 with Python API (or importing the model via ONNX directly into MQL5).
3. Functional Requirements
3.1 Data Ingestion & Pre-processing (The "Feature Window")
The system must construct a rolling window of market data for the model.
 * FR-01 (Window Size): The system must buffer the last 64 bars (time steps) at all times.
 * FR-02 (Feature Engineering): For each bar, calculate 12 specific features.
   * Note: While not fully specified in the video, typical features for this architecture include:
     * Log Returns
     * Rolling Volatility (e.g., std dev)
     * RSI / MACD / Bollinger Band width
     * Volume Delta
     * Time-of-day encoding
 * FR-03 (Normalization): Real-time Z-score normalization (or MinMax scaling) of features to match the training data distribution.
3.2 Model Inference Engine (The "Brain")
 * FR-04 (Model Architecture):
   * Type: Causal Temporal Convolutional Network (TCN).
   * Padding: Causal (No look-ahead bias).
   * Pooling: Global Average Pooling layer.
   * Output Head: Calibrated Sigmoid (\sigma).
 * FR-05 (Output): The model must output a probability scalar \hat{p}_{t+1} between 0.0 and 1.0 representing the confidence of the next bar being UP.
3.3 Risk Management Engine (The "Secret Sauce")
This is the most critical logic to implement from the video.
 * FR-06 (Volatility Forecast): Calculate \hat{\sigma}_{t+1} (Forecasted Volatility).
   * Implementation: Use a GARCH(1,1) model or simple EWMA (Exponentially Weighted Moving Average) of recent True Range.
 * FR-07 (Deadband Filter):
   * Define a "Neutral Zone" (e.g., Probability between 0.45 and 0.55).
   * Logic: If \hat{p}_{t+1} falls inside the neutral zone, Position Size = 0 (Flat).
 * FR-08 (Inverse Volatility Scaling):
   * Logic: Weight = \frac{\text{Target Volatility}}{\text{Forecasted Volatility}} \times \text{Direction}
   * High forecasted volatility must result in reduced position size.
 * FR-09 (Exposure Capping):
   * Apply hard limits (w_{min}, w_{max}) to the final calculated weight.
   * Example: Max leverage capped at 2x.
3.4 Execution Logic
 * FR-10 (Signal Translation):
   * Signal > 0.5 + Deadband \rightarrow Buy
   * Signal < 0.5 - Deadband \rightarrow Sell (or Close Long)
 * FR-11 (Rebalancing):
   * The EA must check signals on Bar Close (to confirm the 64th bar).
   * Orders should be executed as Market Orders at the Open of the next bar.
4. User Interface & Reporting (Dashboard)
The on-chart dashboard (MT5 Panel) must display real-time logic transparency.
 * UI-01 (Model State):
   * Current Probability Output (e.g., "Bullish: 62%").
   * Current Volatility Regime (e.g., "High Vol - Sizing Down").
 * UI-02 (Risk Map Visual):
   * A visualization of the Deadband (like the green bar in the video).
   * Current position of the signal relative to the Deadband.
 * UI-03 (Performance Stats): Live tracking of Sharpe Ratio and Max Drawdown for the current session.
5. Non-Functional Requirements (Constraints)
 * NFR-01 (Latency): Inference time (from Bar Close \rightarrow Order Send) must be < 100ms to avoid slippage.
 * NFR-02 (Robustness): If the Python bridge fails or the Model returns NaN, the EA must default to "Close All Positions" and alert the user.
 * NFR-03 (Backtest Accuracy): The EA must support "Math Mode" logging to CSV, allowing comparison between MT5 strategy tester results and the Python research backtest to ensure logic parity.
6. Logic Flow (Pseudocode for Developer)
# On Every New Bar
def on_bar_close():
    # 1. Get Data
    raw_data = get_last_64_candles()

    # 2. Preprocess
    features = calculate_12_features(raw_data) # Returns 64x12 matrix

    # 3. Model Inference
    raw_prob = TCN_Model.predict(features) # Returns float 0.0 to 1.0

    # 4. Volatility Calculation
    forecast_vol = GARCH_model.predict(raw_data)
    target_vol = 0.01 # 1% daily volatility target

    # 5. Risk Map Calculation
    raw_signal = (raw_prob * 2) - 1 # Convert 0..1 to -1..1
    
    # Deadband Check
    if abs(raw_signal) < DEADBAND_THRESHOLD:
        target_position = 0
    else:
        # Inv Vol Scaling
        vol_scalar = target_vol / forecast_vol
        target_position = raw_signal * vol_scalar

    # 6. Clip Exposure
    target_position = clip(target_position, -MAX_LEVERAGE, MAX_LEVERAGE)

    # 7. Execute
    send_order_to_match_position(target_position)

