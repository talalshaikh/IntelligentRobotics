#!/usr/bin/env python3
"""
ML-Based Parameter Selector for Walk-Forward Optimization
Uses multiple ML techniques to identify robust parameters that generalize well.
"""

import pandas as pd
import numpy as np
from sklearn.ensemble import RandomForestClassifier, GradientBoostingRegressor
from sklearn.model_selection import cross_val_score, TimeSeriesSplit
from sklearn.preprocessing import StandardScaler
from sklearn.cluster import KMeans
import xml.etree.ElementTree as ET
import warnings
import os
warnings.filterwarnings('ignore')

# Optional: For Bayesian Optimization
try:
    from skopt import BayesSearchCV
    from skopt.space import Real, Integer
    BAYESIAN_AVAILABLE = True
except ImportError:
    BAYESIAN_AVAILABLE = False
    print("Note: Install scikit-optimize for Bayesian optimization: pip install scikit-optimize")


class MLParameterSelector:
    """
    Uses ML to select robust trading parameters from optimization results.
    """

    def __init__(self):
        self.results_df = None
        self.scaler = StandardScaler()
        self.feature_cols = []
        self.param_cols = []

    def load_mt5_xml(self, xml_path: str) -> pd.DataFrame:
        """Load MT5 optimization results from XML export."""

        # Parse the XML (MT5 exports as Excel XML format)
        with open(xml_path, 'r', encoding='utf-8') as f:
            content = f.read()

        # Extract data using regex (MT5 XML is not standard)
        import re

        rows = re.findall(r'<Row>(.*?)</Row>', content, re.DOTALL)

        data = []
        headers = None

        for row in rows:
            cells = re.findall(r'<Data ss:Type="(?:Number|String)">(.*?)</Data>', row)
            if cells:
                if headers is None:
                    headers = cells
                else:
                    if len(cells) == len(headers):
                        data.append(cells)

        if not data:
            raise ValueError("No data found in XML file")

        df = pd.DataFrame(data, columns=headers)

        # Convert numeric columns
        numeric_cols = ['Pass', 'Result', 'Profit', 'Expected Payoff', 'Profit Factor',
                       'Recovery Factor', 'Sharpe Ratio', 'Custom', 'Equity DD %', 'Trades']

        for col in df.columns:
            try:
                df[col] = pd.to_numeric(df[col])
            except:
                pass

        self.results_df = df

        # Identify parameter columns (those starting with 'Inp')
        self.param_cols = [c for c in df.columns if c.startswith('Inp')]

        # Feature columns for ML
        self.feature_cols = ['Profit Factor', 'Recovery Factor', 'Sharpe Ratio',
                            'Equity DD %', 'Trades', 'Expected Payoff']

        print(f"Loaded {len(df)} optimization results")
        print(f"Parameters: {self.param_cols}")

        return df

    def calculate_robustness_score(self, df: pd.DataFrame = None) -> pd.DataFrame:
        """
        Calculate a robustness score for each parameter set.
        Higher score = more likely to generalize well.
        """
        if df is None:
            df = self.results_df.copy()

        # Filter valid results
        df = df[df['Trades'] > 0].copy()

        # Normalize metrics to 0-1 scale
        df['pf_norm'] = df['Profit Factor'].clip(0, 10) / 10
        df['rf_norm'] = df['Recovery Factor'].clip(0, 10) / 10
        df['sharpe_norm'] = (df['Sharpe Ratio'].clip(-2, 5) + 2) / 7
        df['dd_norm'] = 1 - (df['Equity DD %'].clip(0, 20) / 20)
        df['trades_norm'] = df['Trades'].clip(0, 50) / 50

        # Robustness Score formula:
        # - Emphasizes consistency over raw profit
        # - Penalizes low trade counts (not statistically significant)
        # - Rewards low drawdown

        df['robustness_score'] = (
            df['pf_norm'] * 0.25 +           # Profit Factor
            df['rf_norm'] * 0.20 +           # Recovery Factor
            df['sharpe_norm'] * 0.20 +       # Sharpe Ratio
            df['dd_norm'] * 0.20 +           # Low Drawdown
            df['trades_norm'] * 0.15         # Sufficient trades
        )

        # Bonus for trade count (statistical significance)
        df.loc[df['Trades'] >= 20, 'robustness_score'] *= 1.15
        df.loc[df['Trades'] >= 30, 'robustness_score'] *= 1.10

        # Penalty for extreme values (likely overfit)
        df.loc[df['Profit Factor'] > 50, 'robustness_score'] *= 0.5
        df.loc[df['Trades'] < 5, 'robustness_score'] *= 0.5

        return df

    def cluster_parameters(self, n_clusters: int = 10) -> pd.DataFrame:
        """
        Cluster similar parameter sets to find robust regions.
        Parameters that appear in multiple good clusters are more robust.
        """
        df = self.results_df.copy()
        df = df[df['Trades'] > 0]

        # Get parameter values
        param_data = df[self.param_cols].values

        # Standardize
        param_scaled = self.scaler.fit_transform(param_data)

        # Cluster
        kmeans = KMeans(n_clusters=n_clusters, random_state=42, n_init=10)
        df['cluster'] = kmeans.fit_predict(param_scaled)

        # Find best cluster (highest average robustness)
        df = self.calculate_robustness_score(df)
        cluster_scores = df.groupby('cluster')['robustness_score'].mean()

        print("\nCluster Analysis:")
        print("-" * 50)
        for cluster_id in cluster_scores.sort_values(ascending=False).head(5).index:
            cluster_data = df[df['cluster'] == cluster_id]
            print(f"\nCluster {cluster_id}: Avg Score = {cluster_scores[cluster_id]:.4f}")
            print(f"  Results: {len(cluster_data)}, Avg Trades: {cluster_data['Trades'].mean():.1f}")

            # Show centroid parameters
            for param in self.param_cols:
                print(f"  {param}: {cluster_data[param].mean():.2f}")

        return df

    def train_robustness_predictor(self) -> dict:
        """
        Train ML model to predict which parameter sets will be robust OOS.
        Uses the top 20% as "good" and bottom 20% as "bad" examples.
        """
        df = self.calculate_robustness_score()
        df = df[df['Trades'] >= 3]  # Minimum trades for meaningful data

        # Create binary target: top 20% = 1, bottom 20% = 0
        threshold_high = df['robustness_score'].quantile(0.80)
        threshold_low = df['robustness_score'].quantile(0.20)

        df_labeled = df[(df['robustness_score'] >= threshold_high) |
                        (df['robustness_score'] <= threshold_low)].copy()

        df_labeled['target'] = (df_labeled['robustness_score'] >= threshold_high).astype(int)

        # Features: parameter values + some derived features
        feature_cols = self.param_cols.copy()

        X = df_labeled[feature_cols].values
        y = df_labeled['target'].values

        # Train Random Forest
        rf = RandomForestClassifier(n_estimators=100, max_depth=10, random_state=42)

        # Cross-validation
        cv_scores = cross_val_score(rf, X, y, cv=5)
        print(f"\nRandom Forest CV Accuracy: {cv_scores.mean():.3f} (+/- {cv_scores.std()*2:.3f})")

        # Train on full data
        rf.fit(X, y)

        # Feature importance
        importance = pd.DataFrame({
            'feature': feature_cols,
            'importance': rf.feature_importances_
        }).sort_values('importance', ascending=False)

        print("\nFeature Importance (which parameters matter most):")
        print("-" * 50)
        for _, row in importance.head(10).iterrows():
            print(f"  {row['feature']}: {row['importance']:.4f}")

        # Predict robustness for all results
        X_all = df[feature_cols].values
        df['ml_robust_prob'] = rf.predict_proba(X_all)[:, 1]

        return {
            'model': rf,
            'importance': importance,
            'df': df
        }

    def select_best_parameters(self, method: str = 'ensemble') -> dict:
        """
        Select the best parameters using specified method.

        Methods:
        - 'robustness': Pure robustness score
        - 'ml': ML-predicted robustness
        - 'cluster': Best from top cluster
        - 'ensemble': Combination of all methods
        """

        # Calculate all scores
        df = self.calculate_robustness_score()

        # Train ML model
        ml_results = self.train_robustness_predictor()
        df = ml_results['df']

        # Cluster analysis
        df_clustered = self.cluster_parameters()
        df['cluster'] = df_clustered['cluster']

        if method == 'robustness':
            best_idx = df['robustness_score'].idxmax()
        elif method == 'ml':
            best_idx = df['ml_robust_prob'].idxmax()
        elif method == 'cluster':
            # Find best cluster, then best within it
            cluster_scores = df.groupby('cluster')['robustness_score'].mean()
            best_cluster = cluster_scores.idxmax()
            cluster_df = df[df['cluster'] == best_cluster]
            best_idx = cluster_df['robustness_score'].idxmax()
        else:  # ensemble
            # Combine scores
            df['ensemble_score'] = (
                df['robustness_score'] * 0.4 +
                df['ml_robust_prob'] * 0.4 +
                (df['Profit'] > 0).astype(float) * 0.2
            )

            # Filter to reasonable candidates
            candidates = df[
                (df['Trades'] >= 5) &
                (df['Profit'] > 0) &
                (df['Equity DD %'] < 10) &
                (df['Profit Factor'] > 1.5)
            ]

            if len(candidates) == 0:
                candidates = df[df['Trades'] >= 3]

            best_idx = candidates['ensemble_score'].idxmax()

        best_row = df.loc[best_idx]

        # Extract parameters
        best_params = {col: best_row[col] for col in self.param_cols}

        print("\n" + "=" * 60)
        print(f"BEST PARAMETERS (Method: {method})")
        print("=" * 60)

        for param, value in best_params.items():
            print(f"  {param} = {value}")

        print("\nExpected Performance:")
        print(f"  Profit: ${best_row['Profit']:.2f}")
        print(f"  Profit Factor: {best_row['Profit Factor']:.2f}")
        print(f"  Max Drawdown: {best_row['Equity DD %']:.2f}%")
        print(f"  Trades: {int(best_row['Trades'])}")
        print(f"  Sharpe Ratio: {best_row['Sharpe Ratio']:.2f}")
        print(f"  Robustness Score: {best_row['robustness_score']:.4f}")
        print(f"  ML Robust Prob: {best_row['ml_robust_prob']:.4f}")

        return {
            'params': best_params,
            'metrics': {
                'profit': best_row['Profit'],
                'profit_factor': best_row['Profit Factor'],
                'max_dd': best_row['Equity DD %'],
                'trades': best_row['Trades'],
                'sharpe': best_row['Sharpe Ratio'],
                'robustness_score': best_row['robustness_score'],
                'ml_prob': best_row['ml_robust_prob']
            }
        }

    def generate_set_file(self, params: dict, output_path: str):
        """Generate MT5 .set file with selected parameters."""

        lines = [
            "; MeanReversionEA - ML-Selected Parameters",
            "; Generated by MLParameterSelector",
            f"; Date: {pd.Timestamp.now().strftime('%Y-%m-%d %H:%M')}",
            ";",
        ]

        for param, value in params.items():
            if isinstance(value, float):
                lines.append(f"{param}={value:.2f}")
            else:
                lines.append(f"{param}={value}")

        # Add fixed parameters
        fixed_params = """
; === FIXED RISK PARAMETERS ===
InpRiskPercent=1.0
InpMaxPositions=4
InpMaxPosPerSymbol=1
InpMaxDailyLossPct=3.0
InpMaxSpreadPoints=20

; === SESSION FILTER ===
InpUseLondonSession=true
InpUseNewYorkSession=true
InpLondonStartHour=6
InpLondonEndHour=18
InpNewYorkStartHour=11
InpNewYorkEndHour=23
InpGMTOffset=0

; === TRADE SETTINGS ===
InpMagicNumber=123456
InpSlippage=10
InpTradeComment=MeanRevEA
InpCloseOnFriday=true
InpFridayCloseHour=20

; === REGIME FILTER (DISABLED) ===
InpUseRegimeFilter=false
InpATRBaselinePeriod=100
InpATRHighMultiplier=1.5
InpATRLowMultiplier=0.5

; === DRIFT DETECTION (DISABLED) ===
InpUseDriftDetection=false
InpDriftDDMultiplier=1.5
InpDriftWRThreshold=0.8
InpDriftPFThreshold=1.0
InpDriftRollingTrades=15

; === DEBUG ===
InpDebugMode=false
InpLogTrades=true
InpShowDashboard=true
"""
        lines.append(fixed_params)

        with open(output_path, 'w') as f:
            f.write('\n'.join(lines))

        print(f"\nSaved parameters to: {output_path}")

    def compare_selection_methods(self) -> pd.DataFrame:
        """Compare different parameter selection methods."""

        methods = ['robustness', 'ml', 'cluster', 'ensemble']
        results = []

        for method in methods:
            result = self.select_best_parameters(method=method)
            results.append({
                'method': method,
                **result['metrics'],
                **{f'param_{k}': v for k, v in result['params'].items()}
            })

        comparison_df = pd.DataFrame(results)

        print("\n" + "=" * 80)
        print("COMPARISON OF SELECTION METHODS")
        print("=" * 80)
        print(comparison_df[['method', 'profit', 'profit_factor', 'max_dd', 'trades',
                            'robustness_score', 'ml_prob']].to_string(index=False))

        return comparison_df


def main():
    """Main entry point."""

    # Path to MT5 optimization results
    xml_path = os.path.expanduser(
        "~/Library/Application Support/net.metaquotes.wine.metatrader5/"
        "drive_c/users/user/Desktop/ReportOptimizer-172790506.xml"
    )

    output_path = os.path.expanduser(
        "~/Development/super/MQL5/Presets/MeanReversionEA_ML_Selected.set"
    )

    print("=" * 60)
    print("ML-Based Parameter Selector")
    print("=" * 60)

    selector = MLParameterSelector()

    # Load data
    print("\n[1/4] Loading optimization results...")
    df = selector.load_mt5_xml(xml_path)

    # Analyze
    print("\n[2/4] Analyzing parameter space...")
    selector.cluster_parameters()

    # Select best
    print("\n[3/4] Selecting optimal parameters...")
    best = selector.select_best_parameters(method='ensemble')

    # Compare methods
    print("\n[4/4] Comparing selection methods...")
    comparison = selector.compare_selection_methods()

    # Generate .set file
    selector.generate_set_file(best['params'], output_path)

    print("\n" + "=" * 60)
    print("DONE! Use the generated .set file for forward testing.")
    print("=" * 60)


if __name__ == "__main__":
    main()
