# BCI Research Analytics Design Document

## Executive Summary

This document provides comprehensive specifications for advanced analytics features in the BCI-Playback research application. The design builds upon existing data structures (`BCI_COLUMNS`, session storage) and integrates with the current React/MUI/Chart.js stack.

---

## 1. Statistical Analysis Module

### 1.1 Descriptive Statistics

Building on your existing `calculateStats` function, extend with additional measures:

```javascript
// /src/utils/statistics.js

/**
 * Comprehensive descriptive statistics calculator
 * @param {number[]} values - Array of numeric values
 * @returns {Object} Statistical summary
 */
export const calculateDescriptiveStats = (values) => {
  const validValues = values.filter(v => v !== null && v !== undefined && !isNaN(v));
  if (validValues.length === 0) return null;

  const n = validValues.length;
  const sorted = [...validValues].sort((a, b) => a - b);

  // Central tendency
  const sum = validValues.reduce((a, b) => a + b, 0);
  const mean = sum / n;
  const median = n % 2 === 0
    ? (sorted[n / 2 - 1] + sorted[n / 2]) / 2
    : sorted[Math.floor(n / 2)];

  // Mode (most frequent value, binned for continuous data)
  const binSize = 5; // Group into 5-unit bins
  const bins = {};
  validValues.forEach(v => {
    const bin = Math.floor(v / binSize) * binSize;
    bins[bin] = (bins[bin] || 0) + 1;
  });
  const mode = Number(Object.entries(bins).sort((a, b) => b[1] - a[1])[0][0]) + binSize / 2;

  // Dispersion
  const squaredDiffs = validValues.map(v => Math.pow(v - mean, 2));
  const variance = squaredDiffs.reduce((a, b) => a + b, 0) / (n - 1); // Sample variance (n-1)
  const stdDev = Math.sqrt(variance);
  const sem = stdDev / Math.sqrt(n); // Standard Error of Mean

  // Range statistics
  const min = sorted[0];
  const max = sorted[n - 1];
  const range = max - min;

  // Quartiles (IQR)
  const q1 = sorted[Math.floor(n * 0.25)];
  const q3 = sorted[Math.floor(n * 0.75)];
  const iqr = q3 - q1;

  // Shape statistics
  const cubedDiffs = validValues.map(v => Math.pow((v - mean) / stdDev, 3));
  const skewness = cubedDiffs.reduce((a, b) => a + b, 0) / n;

  const fourthDiffs = validValues.map(v => Math.pow((v - mean) / stdDev, 4));
  const kurtosis = fourthDiffs.reduce((a, b) => a + b, 0) / n - 3; // Excess kurtosis

  // Coefficient of Variation (relative variability)
  const cv = mean !== 0 ? (stdDev / Math.abs(mean)) * 100 : 0;

  // 95% Confidence Interval for mean
  const tCritical = 1.96; // For large samples, use z-score
  const ci95Lower = mean - tCritical * sem;
  const ci95Upper = mean + tCritical * sem;

  return {
    n,
    mean: round(mean, 2),
    median: round(median, 2),
    mode: round(mode, 2),
    stdDev: round(stdDev, 2),
    variance: round(variance, 2),
    sem: round(sem, 3),
    min: round(min, 2),
    max: round(max, 2),
    range: round(range, 2),
    q1: round(q1, 2),
    q3: round(q3, 2),
    iqr: round(iqr, 2),
    skewness: round(skewness, 3),
    kurtosis: round(kurtosis, 3),
    cv: round(cv, 2),
    ci95: { lower: round(ci95Lower, 2), upper: round(ci95Upper, 2) },
  };
};

const round = (value, decimals) =>
  Math.round(value * Math.pow(10, decimals)) / Math.pow(10, decimals);
```

#### Interpretation Guidelines

| Statistic | Research Interpretation |
|-----------|------------------------|
| **Skewness** | 0 = symmetric, >0 = right-skewed, <0 = left-skewed. Values > |1| suggest non-normality |
| **Kurtosis** | 0 = normal, >0 = heavy tails, <0 = light tails. Values > |2| suggest non-normality |
| **CV** | <20% = low variability (stable), 20-40% = moderate, >40% = high variability |
| **IQR** | Robust measure of spread, less affected by outliers than range |

---

### 1.2 Time-Series Analysis

```javascript
// /src/utils/timeSeries.js

/**
 * Simple Moving Average (SMA)
 * @param {number[]} data - Time series data
 * @param {number} window - Window size in samples
 * @returns {number[]} Smoothed data (null-padded at start)
 */
export const simpleMovingAverage = (data, window = 10) => {
  return data.map((_, i, arr) => {
    if (i < window - 1) return null;
    const windowData = arr.slice(i - window + 1, i + 1);
    return windowData.reduce((a, b) => a + b, 0) / window;
  });
};

/**
 * Exponential Moving Average (EMA) - more responsive to recent changes
 * @param {number[]} data - Time series data
 * @param {number} alpha - Smoothing factor (0-1), higher = more responsive
 * @returns {number[]} Smoothed data
 */
export const exponentialMovingAverage = (data, alpha = 0.2) => {
  const result = [data[0]];
  for (let i = 1; i < data.length; i++) {
    result.push(alpha * data[i] + (1 - alpha) * result[i - 1]);
  }
  return result;
};

/**
 * Detect trend using linear regression
 * @param {number[]} data - Time series data
 * @returns {Object} Trend analysis results
 */
export const analyzeTrend = (data) => {
  const n = data.length;
  const xMean = (n - 1) / 2;
  const yMean = data.reduce((a, b) => a + b, 0) / n;

  let numerator = 0;
  let denominator = 0;
  data.forEach((y, x) => {
    numerator += (x - xMean) * (y - yMean);
    denominator += Math.pow(x - xMean, 2);
  });

  const slope = denominator !== 0 ? numerator / denominator : 0;
  const intercept = yMean - slope * xMean;

  // R-squared (coefficient of determination)
  const predicted = data.map((_, i) => intercept + slope * i);
  const ssRes = data.reduce((sum, y, i) => sum + Math.pow(y - predicted[i], 2), 0);
  const ssTot = data.reduce((sum, y) => sum + Math.pow(y - yMean, 2), 0);
  const rSquared = 1 - ssRes / ssTot;

  // Calculate statistical significance of slope
  const slopeStdError = Math.sqrt(ssRes / (n - 2)) / Math.sqrt(denominator);
  const tStatistic = slope / slopeStdError;
  const pValue = 2 * (1 - tDistributionCDF(Math.abs(tStatistic), n - 2));

  return {
    slope: round(slope, 4),
    intercept: round(intercept, 2),
    rSquared: round(rSquared, 4),
    direction: slope > 0.01 ? 'increasing' : slope < -0.01 ? 'decreasing' : 'stable',
    trendStrength: rSquared > 0.5 ? 'strong' : rSquared > 0.2 ? 'moderate' : 'weak',
    significantTrend: pValue < 0.05,
    pValue: round(pValue, 4),
    trendLine: predicted,
  };
};

/**
 * Detect change points using CUSUM algorithm
 * @param {number[]} data - Time series data
 * @param {number} threshold - Detection sensitivity (in SDs)
 * @returns {number[]} Indices of detected change points
 */
export const detectChangePoints = (data, threshold = 2) => {
  const n = data.length;
  const mean = data.reduce((a, b) => a + b, 0) / n;
  const sd = Math.sqrt(data.reduce((sum, v) => sum + Math.pow(v - mean, 2), 0) / n);

  const changePoints = [];
  let cumSum = 0;
  let cumSumMin = 0;
  let cumSumMax = 0;

  data.forEach((value, i) => {
    cumSum += (value - mean) / sd;

    if (cumSum > cumSumMax + threshold) {
      changePoints.push({ index: i, type: 'increase', magnitude: cumSum - cumSumMax });
      cumSumMax = cumSum;
    } else if (cumSum < cumSumMin - threshold) {
      changePoints.push({ index: i, type: 'decrease', magnitude: cumSumMin - cumSum });
      cumSumMin = cumSum;
    }
  });

  return changePoints;
};

// Helper: Approximate t-distribution CDF
const tDistributionCDF = (t, df) => {
  // Using approximation for large df
  if (df > 30) {
    return 0.5 * (1 + erf(t / Math.sqrt(2)));
  }
  // Beta regularized function approximation for smaller df
  const x = df / (df + t * t);
  return 1 - 0.5 * incompleteBeta(df / 2, 0.5, x);
};

// Error function approximation
const erf = (x) => {
  const a1 = 0.254829592, a2 = -0.284496736, a3 = 1.421413741;
  const a4 = -1.453152027, a5 = 1.061405429, p = 0.3275911;
  const sign = x < 0 ? -1 : 1;
  x = Math.abs(x);
  const t = 1.0 / (1.0 + p * x);
  const y = 1.0 - (((((a5 * t + a4) * t) + a3) * t + a2) * t + a1) * t * Math.exp(-x * x);
  return sign * y;
};
```

---

### 1.3 Pre-Post Comparison with Effect Sizes

```javascript
// /src/utils/prePostAnalysis.js

/**
 * Cohen's d effect size calculation
 * Formula: d = (M1 - M2) / SDpooled
 * @param {number[]} pre - Pre-intervention data
 * @param {number[]} post - Post-intervention data
 * @returns {Object} Effect size analysis
 */
export const calculateCohensD = (pre, post) => {
  const n1 = pre.length;
  const n2 = post.length;

  const mean1 = pre.reduce((a, b) => a + b, 0) / n1;
  const mean2 = post.reduce((a, b) => a + b, 0) / n2;

  const var1 = pre.reduce((sum, v) => sum + Math.pow(v - mean1, 2), 0) / (n1 - 1);
  const var2 = post.reduce((sum, v) => sum + Math.pow(v - mean2, 2), 0) / (n2 - 1);

  // Pooled standard deviation (for independent samples)
  const sdPooled = Math.sqrt(((n1 - 1) * var1 + (n2 - 1) * var2) / (n1 + n2 - 2));

  const d = (mean2 - mean1) / sdPooled;

  // 95% CI for Cohen's d
  const se = Math.sqrt((n1 + n2) / (n1 * n2) + (d * d) / (2 * (n1 + n2)));
  const ci95Lower = d - 1.96 * se;
  const ci95Upper = d + 1.96 * se;

  return {
    d: round(d, 3),
    magnitude: interpretCohensD(d),
    ci95: { lower: round(ci95Lower, 3), upper: round(ci95Upper, 3) },
    preMean: round(mean1, 2),
    postMean: round(mean2, 2),
    change: round(mean2 - mean1, 2),
    changePercent: round(((mean2 - mean1) / mean1) * 100, 1),
  };
};

const interpretCohensD = (d) => {
  const absD = Math.abs(d);
  if (absD < 0.2) return { level: 'negligible', color: 'default' };
  if (absD < 0.5) return { level: 'small', color: 'info' };
  if (absD < 0.8) return { level: 'medium', color: 'warning' };
  return { level: 'large', color: 'success' };
};

/**
 * Paired t-test for pre-post comparison
 * @param {number[]} pre - Pre values (must match post length)
 * @param {number[]} post - Post values
 * @returns {Object} Test results
 */
export const pairedTTest = (pre, post) => {
  if (pre.length !== post.length) {
    throw new Error('Pre and post arrays must have equal length for paired test');
  }

  const n = pre.length;
  const diffs = pre.map((v, i) => post[i] - v);
  const meanDiff = diffs.reduce((a, b) => a + b, 0) / n;
  const sdDiff = Math.sqrt(diffs.reduce((sum, d) => sum + Math.pow(d - meanDiff, 2), 0) / (n - 1));
  const seDiff = sdDiff / Math.sqrt(n);

  const tStatistic = meanDiff / seDiff;
  const df = n - 1;
  const pValue = 2 * (1 - tDistributionCDF(Math.abs(tStatistic), df));

  return {
    tStatistic: round(tStatistic, 3),
    df,
    pValue: round(pValue, 4),
    significant: pValue < 0.05,
    meanDifference: round(meanDiff, 2),
    ci95: {
      lower: round(meanDiff - 2.045 * seDiff, 2), // t-critical for df=30 approx
      upper: round(meanDiff + 2.045 * seDiff, 2),
    },
  };
};

/**
 * Wilcoxon Signed-Rank Test (non-parametric alternative)
 * Use when data is not normally distributed
 * @param {number[]} pre - Pre values
 * @param {number[]} post - Post values
 * @returns {Object} Test results
 */
export const wilcoxonSignedRankTest = (pre, post) => {
  const n = pre.length;
  const diffs = pre.map((v, i) => ({ diff: post[i] - v, index: i }))
    .filter(d => d.diff !== 0);

  // Rank absolute differences
  const ranked = diffs
    .map(d => ({ ...d, absDiff: Math.abs(d.diff) }))
    .sort((a, b) => a.absDiff - b.absDiff)
    .map((d, i) => ({ ...d, rank: i + 1 }));

  // Sum of positive and negative ranks
  const wPlus = ranked.filter(d => d.diff > 0).reduce((sum, d) => sum + d.rank, 0);
  const wMinus = ranked.filter(d => d.diff < 0).reduce((sum, d) => sum + d.rank, 0);
  const w = Math.min(wPlus, wMinus);

  // Normal approximation for n > 20
  const nRanked = ranked.length;
  const expectedW = nRanked * (nRanked + 1) / 4;
  const sdW = Math.sqrt(nRanked * (nRanked + 1) * (2 * nRanked + 1) / 24);
  const zScore = (w - expectedW) / sdW;
  const pValue = 2 * (1 - normalCDF(Math.abs(zScore)));

  return {
    wStatistic: w,
    wPlus,
    wMinus,
    zScore: round(zScore, 3),
    pValue: round(pValue, 4),
    significant: pValue < 0.05,
    effectSize: round(zScore / Math.sqrt(nRanked), 3), // r = z / sqrt(n)
  };
};

const normalCDF = (x) => 0.5 * (1 + erf(x / Math.sqrt(2)));
```

---

### 1.4 Correlation Analysis

```javascript
// /src/utils/correlation.js

/**
 * Pearson correlation coefficient
 * @param {number[]} x - First variable
 * @param {number[]} y - Second variable
 * @returns {Object} Correlation analysis
 */
export const pearsonCorrelation = (x, y) => {
  const n = Math.min(x.length, y.length);
  const xSlice = x.slice(0, n);
  const ySlice = y.slice(0, n);

  const xMean = xSlice.reduce((a, b) => a + b, 0) / n;
  const yMean = ySlice.reduce((a, b) => a + b, 0) / n;

  let numerator = 0;
  let denomX = 0;
  let denomY = 0;

  for (let i = 0; i < n; i++) {
    const xDiff = xSlice[i] - xMean;
    const yDiff = ySlice[i] - yMean;
    numerator += xDiff * yDiff;
    denomX += xDiff * xDiff;
    denomY += yDiff * yDiff;
  }

  const r = numerator / Math.sqrt(denomX * denomY);

  // Statistical significance
  const t = r * Math.sqrt((n - 2) / (1 - r * r));
  const pValue = 2 * (1 - tDistributionCDF(Math.abs(t), n - 2));

  // Effect size interpretation
  const absR = Math.abs(r);

  return {
    r: round(r, 3),
    rSquared: round(r * r, 3),
    tStatistic: round(t, 3),
    df: n - 2,
    pValue: round(pValue, 4),
    significant: pValue < 0.05,
    strength: absR < 0.3 ? 'weak' : absR < 0.7 ? 'moderate' : 'strong',
    direction: r > 0 ? 'positive' : r < 0 ? 'negative' : 'none',
  };
};

/**
 * Spearman rank correlation (non-parametric)
 * Use when relationship may be monotonic but not linear
 */
export const spearmanCorrelation = (x, y) => {
  const n = Math.min(x.length, y.length);

  // Convert to ranks
  const rankArray = (arr) => {
    const sorted = arr.map((v, i) => ({ v, i })).sort((a, b) => a.v - b.v);
    const ranks = new Array(arr.length);
    sorted.forEach((item, rank) => { ranks[item.i] = rank + 1; });
    return ranks;
  };

  const xRanks = rankArray(x.slice(0, n));
  const yRanks = rankArray(y.slice(0, n));

  // Calculate Pearson on ranks
  return {
    ...pearsonCorrelation(xRanks, yRanks),
    type: 'spearman',
  };
};

/**
 * Correlation matrix for multiple BCI metrics
 * @param {Object[]} data - BCI data array
 * @param {string[]} columns - Column names to correlate
 * @returns {Object} Correlation matrix
 */
export const correlationMatrix = (data, columns) => {
  const matrix = {};
  const pValues = {};

  columns.forEach(col1 => {
    matrix[col1] = {};
    pValues[col1] = {};
    columns.forEach(col2 => {
      if (col1 === col2) {
        matrix[col1][col2] = 1;
        pValues[col1][col2] = 0;
      } else {
        const result = pearsonCorrelation(
          data.map(d => d[col1]),
          data.map(d => d[col2])
        );
        matrix[col1][col2] = result.r;
        pValues[col1][col2] = result.pValue;
      }
    });
  });

  return { matrix, pValues };
};
```

---

## 2. BCI-Specific Analytics

### 2.1 Engagement Index

```javascript
// /src/utils/bciIndices.js

import { BCI_COLUMNS } from '../constants/brainwaves';

/**
 * Engagement Index = Beta / (Alpha + Theta)
 * Higher values indicate more engagement/alertness
 * Based on: Pope, A. T., Bogart, E. H., & Bartolome, D. S. (1995)
 *
 * @param {Object} dataPoint - Single BCI reading
 * @returns {number} Engagement index value
 */
export const calculateEngagementIndex = (dataPoint) => {
  const beta = (dataPoint[BCI_COLUMNS.LOW_BETA] || 0) + (dataPoint[BCI_COLUMNS.HIGH_BETA] || 0);
  const alpha = (dataPoint[BCI_COLUMNS.LOW_ALPHA] || 0) + (dataPoint[BCI_COLUMNS.HIGH_ALPHA] || 0);
  const theta = dataPoint[BCI_COLUMNS.THETA] || 0;

  const denominator = alpha + theta;
  return denominator > 0 ? beta / denominator : 0;
};

/**
 * Cognitive Load Index = Theta / Alpha
 * Higher values indicate higher cognitive load/working memory use
 * Based on: Gevins, A., & Smith, M. E. (2003)
 *
 * @param {Object} dataPoint - Single BCI reading
 * @returns {number} Cognitive load index
 */
export const calculateCognitiveLoadIndex = (dataPoint) => {
  const alpha = (dataPoint[BCI_COLUMNS.LOW_ALPHA] || 0) + (dataPoint[BCI_COLUMNS.HIGH_ALPHA] || 0);
  const theta = dataPoint[BCI_COLUMNS.THETA] || 0;

  return alpha > 0 ? theta / alpha : 0;
};

/**
 * Relaxation Index = Alpha / (Beta + Gamma)
 * Higher values indicate more relaxed state
 *
 * @param {Object} dataPoint - Single BCI reading
 * @returns {number} Relaxation index
 */
export const calculateRelaxationIndex = (dataPoint) => {
  const alpha = (dataPoint[BCI_COLUMNS.LOW_ALPHA] || 0) + (dataPoint[BCI_COLUMNS.HIGH_ALPHA] || 0);
  const beta = (dataPoint[BCI_COLUMNS.LOW_BETA] || 0) + (dataPoint[BCI_COLUMNS.HIGH_BETA] || 0);
  const gamma = (dataPoint[BCI_COLUMNS.LOW_GAMMA] || 0) + (dataPoint[BCI_COLUMNS.MIDDLE_GAMMA] || 0);

  const denominator = beta + gamma;
  return denominator > 0 ? alpha / denominator : 0;
};

/**
 * Drowsiness Index = (Theta + Delta) / Beta
 * Higher values indicate drowsiness/fatigue
 *
 * @param {Object} dataPoint - Single BCI reading
 * @returns {number} Drowsiness index
 */
export const calculateDrowsinessIndex = (dataPoint) => {
  const theta = dataPoint[BCI_COLUMNS.THETA] || 0;
  const delta = dataPoint[BCI_COLUMNS.DELTA] || 0;
  const beta = (dataPoint[BCI_COLUMNS.LOW_BETA] || 0) + (dataPoint[BCI_COLUMNS.HIGH_BETA] || 0);

  return beta > 0 ? (theta + delta) / beta : 0;
};

/**
 * Calculate all indices for entire session
 * @param {Object[]} data - Array of BCI readings
 * @returns {Object} All indices time series
 */
export const calculateAllIndices = (data) => {
  return {
    engagement: data.map(calculateEngagementIndex),
    cognitiveLoad: data.map(calculateCognitiveLoadIndex),
    relaxation: data.map(calculateRelaxationIndex),
    drowsiness: data.map(calculateDrowsinessIndex),
    timestamps: data.map(d => d.time || d[BCI_COLUMNS.TIMESTAMP]),
  };
};

/**
 * Index normalization (0-100 scale) for visualization
 * Uses session min-max normalization
 */
export const normalizeIndex = (values) => {
  const min = Math.min(...values);
  const max = Math.max(...values);
  const range = max - min;

  return values.map(v => range > 0 ? ((v - min) / range) * 100 : 50);
};
```

### 2.2 Attention Stability Analysis

```javascript
// /src/utils/stabilityAnalysis.js

/**
 * Attention stability metrics
 * @param {number[]} attentionValues - Attention time series
 * @returns {Object} Stability analysis
 */
export const analyzeAttentionStability = (attentionValues) => {
  const n = attentionValues.length;
  if (n === 0) return null;

  const mean = attentionValues.reduce((a, b) => a + b, 0) / n;
  const variance = attentionValues.reduce((sum, v) => sum + Math.pow(v - mean, 2), 0) / n;
  const stdDev = Math.sqrt(variance);

  // Coefficient of Variation - lower is more stable
  const cv = (stdDev / mean) * 100;

  // Mean Absolute Deviation from Mean
  const mad = attentionValues.reduce((sum, v) => sum + Math.abs(v - mean), 0) / n;

  // Successive Difference Variance (captures moment-to-moment changes)
  let successiveDiffSum = 0;
  for (let i = 1; i < n; i++) {
    successiveDiffSum += Math.pow(attentionValues[i] - attentionValues[i - 1], 2);
  }
  const rmssd = Math.sqrt(successiveDiffSum / (n - 1)); // Root Mean Square of Successive Differences

  // Percentage of time above threshold
  const threshold60 = attentionValues.filter(v => v >= 60).length / n * 100;
  const threshold75 = attentionValues.filter(v => v >= 75).length / n * 100;

  // Count transitions (crossing mean)
  let transitions = 0;
  for (let i = 1; i < n; i++) {
    if ((attentionValues[i] >= mean && attentionValues[i - 1] < mean) ||
        (attentionValues[i] < mean && attentionValues[i - 1] >= mean)) {
      transitions++;
    }
  }
  const transitionRate = transitions / (n / 60); // Transitions per minute

  // Stability score (0-100, higher is more stable)
  const stabilityScore = Math.max(0, Math.min(100,
    100 - (cv * 0.5) - (rmssd * 0.3) - (transitionRate * 2)
  ));

  return {
    mean: round(mean, 1),
    stdDev: round(stdDev, 2),
    cv: round(cv, 1),
    mad: round(mad, 2),
    rmssd: round(rmssd, 2),
    threshold60Percent: round(threshold60, 1),
    threshold75Percent: round(threshold75, 1),
    transitionRate: round(transitionRate, 2),
    stabilityScore: round(stabilityScore, 0),
    stabilityGrade: stabilityScore >= 80 ? 'Excellent' :
                    stabilityScore >= 60 ? 'Good' :
                    stabilityScore >= 40 ? 'Moderate' : 'Needs Improvement',
  };
};
```

### 2.3 State Transition Detection

```javascript
// /src/utils/stateTransitions.js

/**
 * Define cognitive states based on BCI metrics
 */
export const CognitiveStates = {
  FLOW: 'flow',           // High attention + moderate meditation
  FOCUSED: 'focused',     // High attention + low meditation
  RELAXED: 'relaxed',     // Low attention + high meditation
  MEDITATIVE: 'meditative', // Very low attention + very high meditation
  DISTRACTED: 'distracted', // Low attention + low meditation
  HYPERFOCUS: 'hyperfocus', // Very high attention (potentially unsustainable)
};

/**
 * Classify current cognitive state
 * @param {Object} dataPoint - Single BCI reading
 * @returns {string} Cognitive state
 */
export const classifyCognitiveState = (dataPoint) => {
  const attention = dataPoint.Attention || 0;
  const meditation = dataPoint.Meditation || 0;

  // Flow state: balanced high attention with moderate relaxation
  if (attention >= 60 && attention <= 85 && meditation >= 40 && meditation <= 70) {
    return CognitiveStates.FLOW;
  }

  // Hyperfocus: very high attention (often unsustainable)
  if (attention >= 85) {
    return CognitiveStates.HYPERFOCUS;
  }

  // Focused: high attention, low meditation
  if (attention >= 60 && meditation < 40) {
    return CognitiveStates.FOCUSED;
  }

  // Meditative: very high meditation, low attention
  if (meditation >= 70 && attention < 40) {
    return CognitiveStates.MEDITATIVE;
  }

  // Relaxed: moderate-high meditation
  if (meditation >= 50 && attention < 60) {
    return CognitiveStates.RELAXED;
  }

  // Distracted: neither focused nor relaxed
  return CognitiveStates.DISTRACTED;
};

/**
 * Detect state transitions in session
 * @param {Object[]} data - BCI data array
 * @returns {Object} State analysis
 */
export const analyzeStateTransitions = (data) => {
  const states = data.map(classifyCognitiveState);
  const transitions = [];

  // Track state durations
  const stateDurations = {};
  Object.values(CognitiveStates).forEach(state => {
    stateDurations[state] = 0;
  });

  // Detect transitions
  for (let i = 1; i < states.length; i++) {
    stateDurations[states[i]]++;

    if (states[i] !== states[i - 1]) {
      transitions.push({
        index: i,
        time: data[i].time,
        from: states[i - 1],
        to: states[i],
      });
    }
  }

  // Find flow state entries and durations
  const flowEpisodes = [];
  let currentFlowStart = null;

  states.forEach((state, i) => {
    if (state === CognitiveStates.FLOW && currentFlowStart === null) {
      currentFlowStart = i;
    } else if (state !== CognitiveStates.FLOW && currentFlowStart !== null) {
      flowEpisodes.push({
        startIndex: currentFlowStart,
        endIndex: i - 1,
        duration: i - currentFlowStart,
        startTime: data[currentFlowStart].time,
        endTime: data[i - 1].time,
      });
      currentFlowStart = null;
    }
  });

  // Calculate state percentages
  const total = data.length;
  const statePercentages = {};
  Object.entries(stateDurations).forEach(([state, duration]) => {
    statePercentages[state] = round((duration / total) * 100, 1);
  });

  return {
    states,
    transitions,
    transitionCount: transitions.length,
    transitionsPerMinute: round((transitions.length / total) * 60, 2),
    stateDurations,
    statePercentages,
    flowEpisodes,
    totalFlowTime: flowEpisodes.reduce((sum, ep) => sum + ep.duration, 0),
    longestFlowDuration: flowEpisodes.length > 0
      ? Math.max(...flowEpisodes.map(ep => ep.duration))
      : 0,
    dominantState: Object.entries(stateDurations)
      .sort((a, b) => b[1] - a[1])[0][0],
  };
};

const round = (value, decimals) =>
  Math.round(value * Math.pow(10, decimals)) / Math.pow(10, decimals);
```

---

## 3. Event/Marker Analysis

### 3.1 Event-Related Analysis

```javascript
// /src/utils/eventAnalysis.js

/**
 * Event-Related Potential (ERP) style analysis for BCI metrics
 * Analyzes what happens to metrics around marked events
 *
 * @param {Object[]} data - Full BCI data
 * @param {number[]} eventIndices - Indices where events occurred
 * @param {number} windowBefore - Samples before event (baseline)
 * @param {number} windowAfter - Samples after event
 * @param {string} metric - Which metric to analyze
 * @returns {Object} Event-related analysis
 */
export const eventRelatedAnalysis = (data, eventIndices, windowBefore = 10, windowAfter = 30, metric = 'Attention') => {
  const epochs = [];

  eventIndices.forEach(eventIndex => {
    if (eventIndex >= windowBefore && eventIndex + windowAfter < data.length) {
      const epoch = [];
      for (let i = -windowBefore; i <= windowAfter; i++) {
        epoch.push(data[eventIndex + i][metric]);
      }
      epochs.push(epoch);
    }
  });

  if (epochs.length === 0) {
    return { error: 'No valid epochs found' };
  }

  // Time-locked averaging
  const epochLength = windowBefore + windowAfter + 1;
  const grandAverage = [];
  const standardErrors = [];

  for (let t = 0; t < epochLength; t++) {
    const values = epochs.map(ep => ep[t]);
    const mean = values.reduce((a, b) => a + b, 0) / values.length;
    const variance = values.reduce((sum, v) => sum + Math.pow(v - mean, 2), 0) / values.length;
    const se = Math.sqrt(variance / values.length);
    grandAverage.push(mean);
    standardErrors.push(se);
  }

  // Baseline comparison
  const baseline = grandAverage.slice(0, windowBefore);
  const baselineMean = baseline.reduce((a, b) => a + b, 0) / baseline.length;
  const baselineSD = Math.sqrt(baseline.reduce((sum, v) => sum + Math.pow(v - baselineMean, 2), 0) / baseline.length);

  // Post-event response
  const postEvent = grandAverage.slice(windowBefore + 1);
  const postEventMean = postEvent.reduce((a, b) => a + b, 0) / postEvent.length;
  const peakResponse = Math.max(...postEvent);
  const peakLatency = postEvent.indexOf(peakResponse);

  // Z-scored response (relative to baseline)
  const zScored = grandAverage.map(v => (v - baselineMean) / baselineSD);

  // Significance: was there a significant change?
  const tStatistic = (postEventMean - baselineMean) /
    Math.sqrt((baselineSD ** 2 / baseline.length) + (Math.sqrt(postEvent.reduce((sum, v) => sum + Math.pow(v - postEventMean, 2), 0) / postEvent.length) ** 2 / postEvent.length));

  return {
    epochCount: epochs.length,
    grandAverage,
    standardErrors,
    zScored,
    timePoints: Array.from({ length: epochLength }, (_, i) => i - windowBefore),
    baseline: {
      mean: round(baselineMean, 2),
      sd: round(baselineSD, 2),
    },
    postEvent: {
      mean: round(postEventMean, 2),
      peak: round(peakResponse, 2),
      peakLatency, // samples after event
    },
    change: round(postEventMean - baselineMean, 2),
    changePercent: round(((postEventMean - baselineMean) / baselineMean) * 100, 1),
    tStatistic: round(tStatistic, 3),
    significant: Math.abs(tStatistic) > 2.0, // Approximate t-critical
    ci95Upper: grandAverage.map((v, i) => v + 1.96 * standardErrors[i]),
    ci95Lower: grandAverage.map((v, i) => v - 1.96 * standardErrors[i]),
  };
};

/**
 * Detect automatic markers based on metric changes
 * @param {Object[]} data - BCI data
 * @param {string} metric - Metric to analyze
 * @param {number} threshold - SD threshold for detection
 * @returns {number[]} Detected event indices
 */
export const autoDetectEvents = (data, metric = 'Attention', threshold = 2) => {
  const values = data.map(d => d[metric]);
  const mean = values.reduce((a, b) => a + b, 0) / values.length;
  const sd = Math.sqrt(values.reduce((sum, v) => sum + Math.pow(v - mean, 2), 0) / values.length);

  const events = [];
  let inEvent = false;

  values.forEach((v, i) => {
    const zScore = (v - mean) / sd;
    if (Math.abs(zScore) > threshold && !inEvent) {
      events.push({
        index: i,
        value: v,
        zScore: round(zScore, 2),
        type: zScore > 0 ? 'spike' : 'dip',
      });
      inEvent = true;
    } else if (Math.abs(zScore) < threshold / 2) {
      inEvent = false;
    }
  });

  return events;
};

const round = (value, decimals) =>
  Math.round(value * Math.pow(10, decimals)) / Math.pow(10, decimals);
```

---

## 4. Visualization Recommendations

### 4.1 Chart Type Selection Matrix

| Analysis Type | Primary Chart | Secondary Chart | Rationale |
|--------------|---------------|-----------------|-----------|
| **Time Series** | Line Chart | Area Chart (stacked) | Shows temporal evolution clearly |
| **Distributions** | Histogram + KDE | Box Plot | Shows spread and normality |
| **Correlations** | Scatter Plot | Heatmap (matrix) | Shows relationships |
| **Comparisons** | Grouped Bar | Radar Chart | Direct metric comparison |
| **State Analysis** | Timeline/Gantt | Pie Chart (durations) | Shows state sequences |
| **Event-Related** | Line + CI ribbon | Bar (pre vs post) | Shows response with uncertainty |
| **Brainwave Bands** | Stacked Area | Radar (ratios) | Shows relative power |

### 4.2 Color Coding for Statistical Significance

```javascript
// /src/utils/visualizationHelpers.js

export const SignificanceColors = {
  HIGHLY_SIGNIFICANT: '#2E7D32', // p < 0.001
  SIGNIFICANT: '#4CAF50',        // p < 0.05
  MARGINAL: '#FFC107',           // p < 0.1
  NOT_SIGNIFICANT: '#9E9E9E',    // p >= 0.1
};

export const getSignificanceColor = (pValue) => {
  if (pValue < 0.001) return SignificanceColors.HIGHLY_SIGNIFICANT;
  if (pValue < 0.05) return SignificanceColors.SIGNIFICANT;
  if (pValue < 0.1) return SignificanceColors.MARGINAL;
  return SignificanceColors.NOT_SIGNIFICANT;
};

export const getSignificanceLabel = (pValue) => {
  if (pValue < 0.001) return '***';
  if (pValue < 0.01) return '**';
  if (pValue < 0.05) return '*';
  return 'ns';
};

// Effect size colors
export const EffectSizeColors = {
  LARGE: '#1565C0',    // |d| >= 0.8
  MEDIUM: '#42A5F5',   // |d| >= 0.5
  SMALL: '#90CAF9',    // |d| >= 0.2
  NEGLIGIBLE: '#E0E0E0',
};

export const getEffectSizeColor = (cohensD) => {
  const absD = Math.abs(cohensD);
  if (absD >= 0.8) return EffectSizeColors.LARGE;
  if (absD >= 0.5) return EffectSizeColors.MEDIUM;
  if (absD >= 0.2) return EffectSizeColors.SMALL;
  return EffectSizeColors.NEGLIGIBLE;
};

// Correlation strength colors
export const CorrelationColors = {
  STRONG_POSITIVE: '#1B5E20',
  MODERATE_POSITIVE: '#66BB6A',
  WEAK_POSITIVE: '#C8E6C9',
  NONE: '#FFFFFF',
  WEAK_NEGATIVE: '#FFCDD2',
  MODERATE_NEGATIVE: '#EF5350',
  STRONG_NEGATIVE: '#B71C1C',
};

export const getCorrelationColor = (r) => {
  if (r >= 0.7) return CorrelationColors.STRONG_POSITIVE;
  if (r >= 0.4) return CorrelationColors.MODERATE_POSITIVE;
  if (r >= 0.2) return CorrelationColors.WEAK_POSITIVE;
  if (r > -0.2) return CorrelationColors.NONE;
  if (r > -0.4) return CorrelationColors.WEAK_NEGATIVE;
  if (r > -0.7) return CorrelationColors.MODERATE_NEGATIVE;
  return CorrelationColors.STRONG_NEGATIVE;
};
```

### 4.3 Confidence Interval Display

```javascript
// For Chart.js - CI ribbon plugin configuration
export const createCIDataset = (meanData, lowerCI, upperCI, color) => ({
  datasets: [
    {
      label: 'Mean',
      data: meanData,
      borderColor: color,
      backgroundColor: 'transparent',
      borderWidth: 2,
      pointRadius: 0,
      tension: 0.4,
    },
    {
      label: '95% CI Upper',
      data: upperCI,
      borderColor: 'transparent',
      backgroundColor: `${color}30`, // 30% opacity
      fill: '+1', // Fill to next dataset
      pointRadius: 0,
      tension: 0.4,
    },
    {
      label: '95% CI Lower',
      data: lowerCI,
      borderColor: 'transparent',
      backgroundColor: 'transparent',
      fill: false,
      pointRadius: 0,
      tension: 0.4,
    },
  ],
});
```

### 4.4 Component: Statistical Summary Card

```jsx
// /src/components/analytics/StatisticalCard.jsx

import { Card, CardContent, Typography, Box, Chip, Tooltip, Divider } from '@mui/material';
import { TrendingUp, TrendingDown, Remove } from '@mui/icons-material';

export const StatisticalCard = ({
  title,
  stats,
  pValue = null,
  effectSize = null,
  interpretation = null
}) => {
  const getTrendIcon = () => {
    if (!stats.skewness) return null;
    if (stats.skewness > 0.5) return <TrendingUp fontSize="small" />;
    if (stats.skewness < -0.5) return <TrendingDown fontSize="small" />;
    return <Remove fontSize="small" />;
  };

  return (
    <Card variant="outlined">
      <CardContent>
        <Typography variant="subtitle2" gutterBottom>{title}</Typography>

        {/* Central Tendency */}
        <Box display="flex" justifyContent="space-between" mb={1}>
          <Tooltip title="Arithmetic mean">
            <Typography variant="body2">Mean: <strong>{stats.mean}</strong></Typography>
          </Tooltip>
          <Tooltip title="Middle value">
            <Typography variant="body2">Median: <strong>{stats.median}</strong></Typography>
          </Tooltip>
        </Box>

        {/* Dispersion */}
        <Box display="flex" gap={1} flexWrap="wrap" mb={1}>
          <Tooltip title="Standard Deviation - typical distance from mean">
            <Chip label={`SD: ${stats.stdDev}`} size="small" variant="outlined" />
          </Tooltip>
          <Tooltip title="Standard Error of Mean - precision of estimate">
            <Chip label={`SEM: ${stats.sem}`} size="small" variant="outlined" />
          </Tooltip>
          <Tooltip title="Interquartile Range - robust spread measure">
            <Chip label={`IQR: ${stats.iqr}`} size="small" variant="outlined" />
          </Tooltip>
        </Box>

        {/* 95% CI */}
        <Tooltip title="95% Confidence Interval for the mean">
          <Typography variant="caption" color="text.secondary">
            95% CI: [{stats.ci95.lower}, {stats.ci95.upper}]
          </Typography>
        </Tooltip>

        {/* Statistical Significance */}
        {pValue !== null && (
          <>
            <Divider sx={{ my: 1 }} />
            <Box display="flex" alignItems="center" gap={1}>
              <Chip
                label={pValue < 0.05 ? 'Significant' : 'Not Significant'}
                color={pValue < 0.05 ? 'success' : 'default'}
                size="small"
              />
              <Typography variant="caption">
                p = {pValue.toFixed(4)}
              </Typography>
            </Box>
          </>
        )}

        {/* Effect Size */}
        {effectSize !== null && (
          <Box mt={1}>
            <Tooltip title="Cohen's d - magnitude of effect">
              <Chip
                label={`d = ${effectSize.d} (${effectSize.magnitude.level})`}
                color={effectSize.magnitude.color}
                size="small"
              />
            </Tooltip>
          </Box>
        )}

        {/* Interpretation */}
        {interpretation && (
          <Box mt={1} p={1} bgcolor="action.hover" borderRadius={1}>
            <Typography variant="caption">{interpretation}</Typography>
          </Box>
        )}
      </CardContent>
    </Card>
  );
};
```

---

## 5. Export for Research

### 5.1 Summary Statistics Table Export

```javascript
// /src/utils/exportUtils.js

/**
 * Generate APA-style statistics table
 * @param {Object[]} sessions - Session data
 * @param {string[]} metrics - Metrics to include
 * @returns {Object} Table data and CSV string
 */
export const generateStatisticsTable = (sessions, metrics = ['Attention', 'Meditation']) => {
  const tableData = sessions.map((session, idx) => {
    const row = {
      session: session.fileName || `Session ${idx + 1}`,
      n: session.data.length,
    };

    metrics.forEach(metric => {
      const values = session.data.map(d => d[metric]).filter(v => !isNaN(v));
      const stats = calculateDescriptiveStats(values);

      row[`${metric}_mean`] = stats.mean;
      row[`${metric}_sd`] = stats.stdDev;
      row[`${metric}_median`] = stats.median;
      row[`${metric}_iqr`] = stats.iqr;
      row[`${metric}_ci_lower`] = stats.ci95.lower;
      row[`${metric}_ci_upper`] = stats.ci95.upper;
    });

    return row;
  });

  // Generate CSV
  const headers = Object.keys(tableData[0]);
  const csvRows = [
    headers.join(','),
    ...tableData.map(row => headers.map(h => row[h]).join(','))
  ];

  return {
    data: tableData,
    csv: csvRows.join('\n'),
    apaFormat: formatAPATable(tableData, metrics),
  };
};

/**
 * Format as APA-style table (for copy-paste into papers)
 */
const formatAPATable = (data, metrics) => {
  let table = 'Table 1\nDescriptive Statistics for BCI Metrics\n\n';
  table += 'Session\tn\t';
  metrics.forEach(m => {
    table += `${m} M (SD)\t${m} Mdn [IQR]\t`;
  });
  table += '\n';

  data.forEach(row => {
    table += `${row.session}\t${row.n}\t`;
    metrics.forEach(m => {
      table += `${row[`${m}_mean`]} (${row[`${m}_sd`]})\t`;
      table += `${row[`${m}_median`]} [${row[`${m}_iqr`]}]\t`;
    });
    table += '\n';
  });

  table += '\nNote. M = mean; SD = standard deviation; Mdn = median; IQR = interquartile range.';
  return table;
};

/**
 * Export raw data with computed metrics
 * @param {Object[]} data - BCI data
 * @returns {string} CSV string
 */
export const exportEnhancedData = (data) => {
  const enhanced = data.map((point, idx) => ({
    index: idx,
    timestamp: point.Timestamp,
    time: point.time,

    // Original metrics
    attention: point.Attention,
    meditation: point.Meditation,
    signal: point.Signal,

    // Brainwave bands
    delta: point.Delta,
    theta: point.Theta,
    lowAlpha: point['Low Alpha'],
    highAlpha: point['High Alpha'],
    lowBeta: point['Low Beta'],
    highBeta: point['High Beta'],
    lowGamma: point['Low Gamma'],
    midGamma: point['Middle Gamma'],

    // Computed indices
    engagementIndex: calculateEngagementIndex(point).toFixed(3),
    cognitiveLoadIndex: calculateCognitiveLoadIndex(point).toFixed(3),
    relaxationIndex: calculateRelaxationIndex(point).toFixed(3),
    drowsinessIndex: calculateDrowsinessIndex(point).toFixed(3),

    // State classification
    cognitiveState: classifyCognitiveState(point),
  }));

  const headers = Object.keys(enhanced[0]);
  const csvRows = [
    headers.join(','),
    ...enhanced.map(row => headers.map(h => row[h]).join(','))
  ];

  return csvRows.join('\n');
};

/**
 * Export analysis report as structured JSON
 */
export const exportAnalysisReport = (session) => {
  return {
    metadata: {
      fileName: session.fileName,
      exportDate: new Date().toISOString(),
      dataPoints: session.data.length,
      durationSeconds: session.metrics.duration,
    },
    descriptiveStatistics: {
      attention: calculateDescriptiveStats(session.data.map(d => d.Attention)),
      meditation: calculateDescriptiveStats(session.data.map(d => d.Meditation)),
    },
    bciIndices: {
      engagement: calculateDescriptiveStats(session.data.map(calculateEngagementIndex)),
      cognitiveLoad: calculateDescriptiveStats(session.data.map(calculateCognitiveLoadIndex)),
      relaxation: calculateDescriptiveStats(session.data.map(calculateRelaxationIndex)),
    },
    stability: analyzeAttentionStability(session.data.map(d => d.Attention)),
    stateAnalysis: analyzeStateTransitions(session.data),
    trendAnalysis: {
      attention: analyzeTrend(session.data.map(d => d.Attention)),
      meditation: analyzeTrend(session.data.map(d => d.Meditation)),
    },
  };
};
```

### 5.2 Chart Export Utilities

```javascript
// /src/utils/chartExport.js

/**
 * Export Chart.js chart as image
 * @param {Object} chartRef - React ref to Chart component
 * @param {string} filename - Output filename
 * @param {string} format - 'png' or 'jpeg'
 */
export const exportChartAsImage = (chartRef, filename, format = 'png') => {
  if (!chartRef.current) return;

  const canvas = chartRef.current.canvas;
  const link = document.createElement('a');
  link.download = `${filename}.${format}`;
  link.href = canvas.toDataURL(`image/${format}`, 1.0);
  link.click();
};

/**
 * Export multiple charts as a report
 * Creates a composite image or zip of images
 */
export const exportChartsAsReport = async (chartRefs, sessionName) => {
  const images = [];

  for (const [name, ref] of Object.entries(chartRefs)) {
    if (ref.current) {
      const canvas = ref.current.canvas;
      images.push({
        name: `${sessionName}_${name}.png`,
        data: canvas.toDataURL('image/png', 1.0),
      });
    }
  }

  // If using JSZip library
  // const zip = new JSZip();
  // images.forEach(img => {
  //   zip.file(img.name, img.data.split(',')[1], { base64: true });
  // });
  // const blob = await zip.generateAsync({ type: 'blob' });
  // saveAs(blob, `${sessionName}_charts.zip`);

  return images;
};

/**
 * Generate publication-ready chart configuration
 */
export const publicationChartOptions = {
  responsive: true,
  maintainAspectRatio: false,
  animation: false, // Disable for consistent exports
  plugins: {
    legend: {
      display: true,
      position: 'bottom',
      labels: {
        font: { family: 'Arial', size: 12 },
        usePointStyle: true,
      },
    },
    title: {
      display: true,
      font: { family: 'Arial', size: 14, weight: 'bold' },
    },
  },
  scales: {
    x: {
      title: {
        display: true,
        font: { family: 'Arial', size: 12 },
      },
      ticks: { font: { family: 'Arial', size: 10 } },
      grid: { display: false },
    },
    y: {
      title: {
        display: true,
        font: { family: 'Arial', size: 12 },
      },
      ticks: { font: { family: 'Arial', size: 10 } },
      grid: { color: 'rgba(0,0,0,0.1)' },
    },
  },
};
```

---

## 6. Implementation Roadmap

### Phase 1: Core Statistics (Week 1-2)
1. Implement `/src/utils/statistics.js` with comprehensive descriptive stats
2. Update `StatisticalSummary.jsx` to use new calculations
3. Add skewness/kurtosis display with normality interpretation
4. Implement 95% CI visualization

### Phase 2: BCI Indices (Week 2-3)
1. Create `/src/utils/bciIndices.js` with engagement, cognitive load, relaxation indices
2. Add new analytics component: `BCIIndicesChart.jsx`
3. Implement index normalization and visualization
4. Add stability analysis component

### Phase 3: Advanced Analysis (Week 3-4)
1. Implement time-series analysis (trend, change points)
2. Add state transition detection and visualization
3. Create correlation matrix component
4. Implement pre-post comparison with effect sizes

### Phase 4: Event Analysis (Week 4-5)
1. Add marker/event input capability
2. Implement event-related analysis
3. Create epoch visualization component
4. Add auto-detection of significant events

### Phase 5: Export & Polish (Week 5-6)
1. Implement comprehensive export utilities
2. Add APA-format table generation
3. Create publication-ready chart export
4. Add PDF report generation (using jsPDF)
5. Final testing and documentation

---

## 7. Testing Recommendations

### Statistical Function Tests

```javascript
// /src/utils/__tests__/statistics.test.js

describe('calculateDescriptiveStats', () => {
  it('should calculate mean correctly', () => {
    const result = calculateDescriptiveStats([1, 2, 3, 4, 5]);
    expect(result.mean).toBe(3);
  });

  it('should calculate median for odd n', () => {
    const result = calculateDescriptiveStats([1, 3, 5, 7, 9]);
    expect(result.median).toBe(5);
  });

  it('should calculate median for even n', () => {
    const result = calculateDescriptiveStats([1, 2, 3, 4]);
    expect(result.median).toBe(2.5);
  });

  it('should handle empty array', () => {
    const result = calculateDescriptiveStats([]);
    expect(result).toBeNull();
  });

  it('should calculate skewness ~0 for normal distribution', () => {
    // Generate pseudo-normal data
    const normal = Array.from({ length: 1000 }, () =>
      (Math.random() + Math.random() + Math.random()) / 3 * 100
    );
    const result = calculateDescriptiveStats(normal);
    expect(Math.abs(result.skewness)).toBeLessThan(0.5);
  });
});

describe('pairedTTest', () => {
  it('should detect significant difference', () => {
    const pre = [50, 52, 48, 55, 53, 51, 49, 54];
    const post = [65, 68, 62, 70, 67, 66, 64, 69];
    const result = pairedTTest(pre, post);
    expect(result.significant).toBe(true);
    expect(result.pValue).toBeLessThan(0.05);
  });

  it('should not detect difference when none exists', () => {
    const pre = [50, 52, 48, 55, 53, 51, 49, 54];
    const post = [51, 50, 49, 54, 52, 53, 48, 55];
    const result = pairedTTest(pre, post);
    expect(result.significant).toBe(false);
  });
});
```

---

## 8. References

### Statistical Methods
- Cohen, J. (1988). Statistical Power Analysis for the Behavioral Sciences.
- Wilcoxon, F. (1945). Individual comparisons by ranking methods.
- Page, E. S. (1954). Continuous inspection schemes. Biometrika.

### BCI Research
- Pope, A. T., Bogart, E. H., & Bartolome, D. S. (1995). Biocybernetic system evaluates indices of operator engagement in automated task.
- Gevins, A., & Smith, M. E. (2003). Neurophysiological measures of cognitive workload during human-computer interaction.
- Freeman, F. G., Mikulka, P. J., Prinzel, L. J., & Scerbo, M. W. (1999). Evaluation of an adaptive automation system using three EEG indices.

### VR/BCI Integration
- Kerous, B., & Liarokapis, F. (2017). BCI and VR: A comprehensive survey on brain-computer interfaces and virtual reality systems.
