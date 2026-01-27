/**
 * Time Series Analysis Utilities for BCI Data
 *
 * Provides trend analysis, smoothing, change point detection, and
 * other temporal analysis methods for EEG time series data.
 */

import { round, tDistributionCDF, normalCDF } from './statistics';

// ============================================================================
// SMOOTHING METHODS
// ============================================================================

/**
 * Simple Moving Average (SMA)
 * Smooths data by averaging over a rolling window.
 *
 * @param {number[]} data - Time series data
 * @param {number} window - Window size in samples (default 10 = ~10 seconds)
 * @returns {number[]} Smoothed data (null-padded at start)
 */
export const simpleMovingAverage = (data, window = 10) => {
  if (!data || data.length === 0) return [];
  if (window < 1) window = 1;

  return data.map((_, i, arr) => {
    if (i < window - 1) return null;
    const windowData = arr.slice(i - window + 1, i + 1);
    const validData = windowData.filter(v => v !== null && !isNaN(v));
    return validData.length > 0
      ? validData.reduce((a, b) => a + b, 0) / validData.length
      : null;
  });
};

/**
 * Exponential Moving Average (EMA)
 * More responsive to recent changes than SMA.
 *
 * @param {number[]} data - Time series data
 * @param {number} alpha - Smoothing factor (0-1), higher = more responsive
 * @returns {number[]} Smoothed data
 */
export const exponentialMovingAverage = (data, alpha = 0.2) => {
  if (!data || data.length === 0) return [];

  const result = [data[0]];
  for (let i = 1; i < data.length; i++) {
    if (data[i] === null || isNaN(data[i])) {
      result.push(result[i - 1]);
    } else {
      result.push(alpha * data[i] + (1 - alpha) * result[i - 1]);
    }
  }
  return result;
};

/**
 * Weighted Moving Average
 * Gives more weight to recent observations.
 *
 * @param {number[]} data - Time series data
 * @param {number[]} weights - Weight array (should sum to 1)
 * @returns {number[]} Smoothed data
 */
export const weightedMovingAverage = (data, weights = null) => {
  if (!data || data.length === 0) return [];

  // Default triangular weights
  const windowSize = weights ? weights.length : 5;
  if (!weights) {
    const sum = (windowSize * (windowSize + 1)) / 2;
    weights = Array.from({ length: windowSize }, (_, i) => (i + 1) / sum);
  }

  return data.map((_, i, arr) => {
    if (i < windowSize - 1) return null;
    const windowData = arr.slice(i - windowSize + 1, i + 1);
    let weightedSum = 0;
    let totalWeight = 0;

    windowData.forEach((v, j) => {
      if (v !== null && !isNaN(v)) {
        weightedSum += v * weights[j];
        totalWeight += weights[j];
      }
    });

    return totalWeight > 0 ? weightedSum / totalWeight : null;
  });
};

// ============================================================================
// TREND ANALYSIS
// ============================================================================

/**
 * Linear Regression Trend Analysis
 * Fits a linear model to detect overall trend.
 *
 * @param {number[]} data - Time series data
 * @returns {Object} Trend analysis results
 */
export const analyzeTrend = (data) => {
  const validData = data.map((v, i) => ({ x: i, y: v }))
    .filter(d => d.y !== null && !isNaN(d.y));

  if (validData.length < 3) {
    return { error: 'Insufficient data for trend analysis' };
  }

  const n = validData.length;
  const xMean = validData.reduce((sum, d) => sum + d.x, 0) / n;
  const yMean = validData.reduce((sum, d) => sum + d.y, 0) / n;

  // Calculate slope and intercept
  let numerator = 0;
  let denominator = 0;
  validData.forEach(d => {
    numerator += (d.x - xMean) * (d.y - yMean);
    denominator += Math.pow(d.x - xMean, 2);
  });

  const slope = denominator !== 0 ? numerator / denominator : 0;
  const intercept = yMean - slope * xMean;

  // Predicted values and residuals
  const predicted = data.map((_, i) => intercept + slope * i);
  const residuals = validData.map(d => d.y - (intercept + slope * d.x));

  // R-squared (coefficient of determination)
  const ssRes = residuals.reduce((sum, r) => sum + Math.pow(r, 2), 0);
  const ssTot = validData.reduce((sum, d) => sum + Math.pow(d.y - yMean, 2), 0);
  const rSquared = ssTot !== 0 ? 1 - ssRes / ssTot : 0;

  // Standard error of slope for significance testing
  const mse = ssRes / (n - 2);
  const slopeStdError = Math.sqrt(mse / denominator);
  const tStatistic = slope / slopeStdError;
  const pValue = 2 * (1 - tDistributionCDF(Math.abs(tStatistic), n - 2));

  // Confidence interval for slope
  const tCritical = 1.96; // For 95% CI
  const slopeCILower = slope - tCritical * slopeStdError;
  const slopeCIUpper = slope + tCritical * slopeStdError;

  // Per-minute change (assuming 1 sample per second)
  const changePerMinute = slope * 60;

  return {
    slope: round(slope, 4),
    intercept: round(intercept, 2),
    rSquared: round(rSquared, 4),
    direction: slope > 0.05 ? 'increasing' : slope < -0.05 ? 'decreasing' : 'stable',
    trendStrength: rSquared > 0.5 ? 'strong' : rSquared > 0.2 ? 'moderate' : 'weak',
    significantTrend: pValue < 0.05,
    pValue: round(pValue, 4),
    tStatistic: round(tStatistic, 3),
    slopeCI: { lower: round(slopeCILower, 4), upper: round(slopeCIUpper, 4) },
    changePerMinute: round(changePerMinute, 2),
    trendLine: predicted,
    residuals,
    interpretation: generateTrendInterpretation(slope, rSquared, pValue, changePerMinute),
  };
};

/**
 * Generate human-readable trend interpretation
 */
const generateTrendInterpretation = (slope, rSquared, pValue, changePerMinute) => {
  const direction = slope > 0 ? 'increasing' : slope < 0 ? 'decreasing' : 'stable';
  const strength = rSquared > 0.5 ? 'strongly' : rSquared > 0.2 ? 'moderately' : 'weakly';
  const significance = pValue < 0.05 ? 'statistically significant' : 'not statistically significant';
  const rate = Math.abs(changePerMinute).toFixed(1);

  if (Math.abs(slope) < 0.05) {
    return `The metric remains stable over time (no significant trend detected).`;
  }

  return `The metric is ${strength} ${direction} at a rate of ${rate} units per minute. ` +
    `This trend is ${significance} (p=${pValue.toFixed(3)}, R²=${rSquared.toFixed(2)}).`;
};

/**
 * Polynomial Trend Analysis
 * Fits polynomial models to capture non-linear trends.
 *
 * @param {number[]} data - Time series data
 * @param {number} degree - Polynomial degree (2 = quadratic, 3 = cubic)
 * @returns {Object} Polynomial fit results
 */
export const polynomialTrend = (data, degree = 2) => {
  const validData = data.map((v, i) => ({ x: i, y: v }))
    .filter(d => d.y !== null && !isNaN(d.y));

  if (validData.length < degree + 2) {
    return { error: 'Insufficient data for polynomial fit' };
  }

  // Simple least squares for quadratic (degree 2)
  if (degree === 2) {
    const n = validData.length;
    let sumX = 0, sumX2 = 0, sumX3 = 0, sumX4 = 0;
    let sumY = 0, sumXY = 0, sumX2Y = 0;

    validData.forEach(d => {
      const x = d.x / n; // Normalize x to prevent numerical issues
      const x2 = x * x;
      sumX += x;
      sumX2 += x2;
      sumX3 += x2 * x;
      sumX4 += x2 * x2;
      sumY += d.y;
      sumXY += x * d.y;
      sumX2Y += x2 * d.y;
    });

    // Solve system using Cramer's rule (simplified for degree 2)
    const det = n * (sumX2 * sumX4 - sumX3 * sumX3) -
      sumX * (sumX * sumX4 - sumX2 * sumX3) +
      sumX2 * (sumX * sumX3 - sumX2 * sumX2);

    if (Math.abs(det) < 1e-10) {
      return { error: 'Matrix is singular, cannot fit polynomial' };
    }

    const a = (sumY * (sumX2 * sumX4 - sumX3 * sumX3) -
      sumX * (sumXY * sumX4 - sumX2Y * sumX3) +
      sumX2 * (sumXY * sumX3 - sumX2Y * sumX2)) / det;

    const b = (n * (sumXY * sumX4 - sumX2Y * sumX3) -
      sumY * (sumX * sumX4 - sumX2 * sumX3) +
      sumX2 * (sumX * sumX2Y - sumX2 * sumXY)) / det;

    const c = (n * (sumX2 * sumX2Y - sumX3 * sumXY) -
      sumX * (sumX * sumX2Y - sumX3 * sumY) +
      sumY * (sumX * sumX3 - sumX2 * sumX2)) / det;

    const predicted = data.map((_, i) => {
      const x = i / n;
      return a + b * x + c * x * x;
    });

    // R-squared
    const yMean = sumY / n;
    const ssTot = validData.reduce((sum, d) => sum + Math.pow(d.y - yMean, 2), 0);
    const ssRes = validData.reduce((sum, d) => {
      const x = d.x / n;
      const pred = a + b * x + c * x * x;
      return sum + Math.pow(d.y - pred, 2);
    }, 0);
    const rSquared = 1 - ssRes / ssTot;

    return {
      coefficients: { a: round(a, 4), b: round(b, 4), c: round(c, 4) },
      rSquared: round(rSquared, 4),
      predicted,
      curvature: c > 0.1 ? 'accelerating' : c < -0.1 ? 'decelerating' : 'linear',
    };
  }

  return { error: 'Only degree 2 (quadratic) currently supported' };
};

// ============================================================================
// CHANGE POINT DETECTION
// ============================================================================

/**
 * CUSUM (Cumulative Sum) Change Point Detection
 * Detects points where the mean level shifts.
 *
 * @param {number[]} data - Time series data
 * @param {number} threshold - Detection sensitivity (in standard deviations)
 * @returns {Object[]} Detected change points with metadata
 */
export const detectChangePoints = (data, threshold = 2) => {
  const validData = data.filter(v => v !== null && !isNaN(v));
  if (validData.length < 10) return [];

  const mean = validData.reduce((a, b) => a + b, 0) / validData.length;
  const sd = Math.sqrt(validData.reduce((sum, v) => sum + Math.pow(v - mean, 2), 0) / validData.length);

  if (sd === 0) return [];

  const changePoints = [];
  let cumSum = 0;
  let cumSumMin = 0;
  let cumSumMax = 0;
  let lastChangeIndex = -10;

  data.forEach((value, i) => {
    if (value === null || isNaN(value)) return;

    cumSum += (value - mean) / sd;

    // Minimum gap between change points
    if (i - lastChangeIndex < 5) return;

    if (cumSum > cumSumMax + threshold) {
      changePoints.push({
        index: i,
        type: 'increase',
        magnitude: round(cumSum - cumSumMax, 2),
        valueBefore: round(mean + cumSumMax * sd, 2),
        valueAfter: round(mean + cumSum * sd, 2),
      });
      cumSumMax = cumSum;
      lastChangeIndex = i;
    } else if (cumSum < cumSumMin - threshold) {
      changePoints.push({
        index: i,
        type: 'decrease',
        magnitude: round(cumSumMin - cumSum, 2),
        valueBefore: round(mean + cumSumMin * sd, 2),
        valueAfter: round(mean + cumSum * sd, 2),
      });
      cumSumMin = cumSum;
      lastChangeIndex = i;
    }
  });

  return changePoints;
};

/**
 * Sliding Window Change Detection
 * Compares adjacent windows to detect local changes.
 *
 * @param {number[]} data - Time series data
 * @param {number} windowSize - Size of comparison windows
 * @param {number} minChange - Minimum change to report (in %)
 * @returns {Object[]} Detected change points
 */
export const detectLocalChanges = (data, windowSize = 15, minChange = 20) => {
  const changes = [];

  for (let i = windowSize; i < data.length - windowSize; i++) {
    const windowBefore = data.slice(i - windowSize, i).filter(v => !isNaN(v));
    const windowAfter = data.slice(i, i + windowSize).filter(v => !isNaN(v));

    if (windowBefore.length < windowSize / 2 || windowAfter.length < windowSize / 2) continue;

    const meanBefore = windowBefore.reduce((a, b) => a + b, 0) / windowBefore.length;
    const meanAfter = windowAfter.reduce((a, b) => a + b, 0) / windowAfter.length;

    const percentChange = meanBefore !== 0
      ? ((meanAfter - meanBefore) / Math.abs(meanBefore)) * 100
      : 0;

    if (Math.abs(percentChange) >= minChange) {
      // Check if this is the most significant point in a ±5 sample window
      const isLocalPeak = !changes.some(c => Math.abs(c.index - i) < 10);

      if (isLocalPeak) {
        changes.push({
          index: i,
          type: percentChange > 0 ? 'increase' : 'decrease',
          percentChange: round(percentChange, 1),
          valueBefore: round(meanBefore, 1),
          valueAfter: round(meanAfter, 1),
        });
      }
    }
  }

  return changes;
};

// ============================================================================
// SEGMENTATION
// ============================================================================

/**
 * Segment time series into distinct periods based on value levels
 * @param {number[]} data - Time series data
 * @param {Object} thresholds - { low: 40, high: 60 } for 3-level segmentation
 * @returns {Object[]} Segments with start, end, level, and duration
 */
export const segmentByLevel = (data, thresholds = { low: 40, high: 60 }) => {
  if (!data || data.length === 0) return [];

  const getLevel = (value) => {
    if (value === null || isNaN(value)) return null;
    if (value < thresholds.low) return 'low';
    if (value >= thresholds.high) return 'high';
    return 'medium';
  };

  const segments = [];
  let currentSegment = null;

  data.forEach((value, i) => {
    const level = getLevel(value);
    if (level === null) return;

    if (!currentSegment || currentSegment.level !== level) {
      // End current segment
      if (currentSegment) {
        currentSegment.endIndex = i - 1;
        currentSegment.duration = currentSegment.endIndex - currentSegment.startIndex + 1;
        segments.push(currentSegment);
      }
      // Start new segment
      currentSegment = {
        startIndex: i,
        level,
        values: [value],
      };
    } else {
      currentSegment.values.push(value);
    }
  });

  // Close final segment
  if (currentSegment) {
    currentSegment.endIndex = data.length - 1;
    currentSegment.duration = currentSegment.endIndex - currentSegment.startIndex + 1;
    currentSegment.avgValue = round(
      currentSegment.values.reduce((a, b) => a + b, 0) / currentSegment.values.length, 1
    );
    segments.push(currentSegment);
  }

  return segments;
};

/**
 * Calculate segment statistics
 * @param {Object[]} segments - Output from segmentByLevel
 * @returns {Object} Summary statistics for each level
 */
export const getSegmentStatistics = (segments) => {
  const stats = { low: [], medium: [], high: [] };

  segments.forEach(seg => {
    if (stats[seg.level]) {
      stats[seg.level].push(seg.duration);
    }
  });

  const calcStats = (durations) => {
    if (durations.length === 0) return { count: 0, totalTime: 0, avgDuration: 0, maxDuration: 0 };
    return {
      count: durations.length,
      totalTime: durations.reduce((a, b) => a + b, 0),
      avgDuration: round(durations.reduce((a, b) => a + b, 0) / durations.length, 1),
      maxDuration: Math.max(...durations),
    };
  };

  return {
    low: calcStats(stats.low),
    medium: calcStats(stats.medium),
    high: calcStats(stats.high),
  };
};

// ============================================================================
// VARIABILITY METRICS
// ============================================================================

/**
 * Calculate time-domain variability metrics (commonly used in HRV, applicable to BCI)
 * @param {number[]} data - Time series data
 * @returns {Object} Variability metrics
 */
export const calculateVariabilityMetrics = (data) => {
  const validData = data.filter(v => v !== null && !isNaN(v));
  if (validData.length < 3) return null;

  const n = validData.length;
  const mean = validData.reduce((a, b) => a + b, 0) / n;

  // Standard Deviation
  const sdnn = Math.sqrt(validData.reduce((sum, v) => sum + Math.pow(v - mean, 2), 0) / (n - 1));

  // RMSSD - Root Mean Square of Successive Differences
  let ssdSum = 0;
  for (let i = 1; i < validData.length; i++) {
    ssdSum += Math.pow(validData[i] - validData[i - 1], 2);
  }
  const rmssd = Math.sqrt(ssdSum / (n - 1));

  // pNN50 equivalent - percentage of successive differences > 5 units
  let nn50Count = 0;
  for (let i = 1; i < validData.length; i++) {
    if (Math.abs(validData[i] - validData[i - 1]) > 5) {
      nn50Count++;
    }
  }
  const pnn50 = (nn50Count / (n - 1)) * 100;

  // Mean Absolute Deviation
  const mad = validData.reduce((sum, v) => sum + Math.abs(v - mean), 0) / n;

  return {
    sdnn: round(sdnn, 2),
    rmssd: round(rmssd, 2),
    pnn50: round(pnn50, 1),
    mad: round(mad, 2),
    cv: round((sdnn / mean) * 100, 1), // Coefficient of variation
    interpretation: {
      stability: rmssd < 10 ? 'very stable' : rmssd < 20 ? 'stable' : rmssd < 30 ? 'variable' : 'highly variable',
      volatility: pnn50 < 20 ? 'low' : pnn50 < 50 ? 'moderate' : 'high',
    },
  };
};
