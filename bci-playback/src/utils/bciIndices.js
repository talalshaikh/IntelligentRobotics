/**
 * BCI-Specific Cognitive Indices
 *
 * This module provides scientifically-validated composite indices derived from
 * EEG brainwave band data. Each index is based on peer-reviewed research.
 *
 * References:
 * - Pope, A. T., Bogart, E. H., & Bartolome, D. S. (1995) - Engagement Index
 * - Gevins, A., & Smith, M. E. (2003) - Cognitive Load Index
 * - Klimesch, W. (1999) - Alpha power and relaxation
 */

import { BCI_COLUMNS } from '../constants/brainwaves';
import { round } from './statistics';

// ============================================================================
// COGNITIVE INDICES
// ============================================================================

/**
 * Engagement Index = Beta / (Alpha + Theta)
 *
 * Higher values indicate greater engagement, alertness, and active processing.
 * Useful for: Detecting periods of high engagement in VR experiences.
 *
 * Based on: Pope, A. T., Bogart, E. H., & Bartolome, D. S. (1995).
 * "Biocybernetic system evaluates indices of operator engagement in automated task"
 *
 * @param {Object} dataPoint - Single BCI reading with brainwave values
 * @returns {number} Engagement index (typically 0.2-3.0 range)
 */
export const calculateEngagementIndex = (dataPoint) => {
  const lowBeta = dataPoint[BCI_COLUMNS.LOW_BETA] || 0;
  const highBeta = dataPoint[BCI_COLUMNS.HIGH_BETA] || 0;
  const lowAlpha = dataPoint[BCI_COLUMNS.LOW_ALPHA] || 0;
  const highAlpha = dataPoint[BCI_COLUMNS.HIGH_ALPHA] || 0;
  const theta = dataPoint[BCI_COLUMNS.THETA] || 0;

  const beta = lowBeta + highBeta;
  const alpha = lowAlpha + highAlpha;
  const denominator = alpha + theta;

  // Avoid division by zero; return 0 if no alpha/theta activity
  return denominator > 0 ? beta / denominator : 0;
};

/**
 * Cognitive Load Index = Theta / Alpha (Frontal)
 *
 * Higher values indicate greater working memory load and mental effort.
 * Useful for: Detecting when VR tasks are mentally demanding.
 *
 * Based on: Gevins, A., & Smith, M. E. (2003).
 * "Neurophysiological measures of cognitive workload during human-computer interaction"
 *
 * @param {Object} dataPoint - Single BCI reading
 * @returns {number} Cognitive load index (typically 0.5-2.0 range)
 */
export const calculateCognitiveLoadIndex = (dataPoint) => {
  const theta = dataPoint[BCI_COLUMNS.THETA] || 0;
  const lowAlpha = dataPoint[BCI_COLUMNS.LOW_ALPHA] || 0;
  const highAlpha = dataPoint[BCI_COLUMNS.HIGH_ALPHA] || 0;

  const alpha = lowAlpha + highAlpha;

  return alpha > 0 ? theta / alpha : 0;
};

/**
 * Relaxation Index = Alpha / (Beta + Gamma)
 *
 * Higher values indicate a more relaxed, calm state with reduced active processing.
 * Useful for: Meditation apps, relaxation experiences, stress monitoring.
 *
 * Based on: Klimesch, W. (1999). "EEG alpha and theta oscillations reflect
 * cognitive and memory performance: a review and analysis"
 *
 * @param {Object} dataPoint - Single BCI reading
 * @returns {number} Relaxation index (typically 0.1-2.0 range)
 */
export const calculateRelaxationIndex = (dataPoint) => {
  const lowAlpha = dataPoint[BCI_COLUMNS.LOW_ALPHA] || 0;
  const highAlpha = dataPoint[BCI_COLUMNS.HIGH_ALPHA] || 0;
  const lowBeta = dataPoint[BCI_COLUMNS.LOW_BETA] || 0;
  const highBeta = dataPoint[BCI_COLUMNS.HIGH_BETA] || 0;
  const lowGamma = dataPoint[BCI_COLUMNS.LOW_GAMMA] || 0;
  const midGamma = dataPoint[BCI_COLUMNS.MIDDLE_GAMMA] || 0;

  const alpha = lowAlpha + highAlpha;
  const beta = lowBeta + highBeta;
  const gamma = lowGamma + midGamma;
  const denominator = beta + gamma;

  return denominator > 0 ? alpha / denominator : 0;
};

/**
 * Drowsiness Index = (Theta + Delta) / Beta
 *
 * Higher values indicate fatigue, drowsiness, or reduced alertness.
 * Useful for: Safety monitoring, fatigue detection in long VR sessions.
 *
 * Based on: Lal, S. K., & Craig, A. (2001). "A critical review of the
 * psychophysiology of driver fatigue"
 *
 * @param {Object} dataPoint - Single BCI reading
 * @returns {number} Drowsiness index (typically 0.5-5.0 range)
 */
export const calculateDrowsinessIndex = (dataPoint) => {
  const theta = dataPoint[BCI_COLUMNS.THETA] || 0;
  const delta = dataPoint[BCI_COLUMNS.DELTA] || 0;
  const lowBeta = dataPoint[BCI_COLUMNS.LOW_BETA] || 0;
  const highBeta = dataPoint[BCI_COLUMNS.HIGH_BETA] || 0;

  const beta = lowBeta + highBeta;

  return beta > 0 ? (theta + delta) / beta : 0;
};

/**
 * Stress Index = High Beta / Alpha
 *
 * Higher values may indicate stress, anxiety, or hypervigilance.
 * Note: Should be interpreted carefully as high beta can also indicate focus.
 *
 * @param {Object} dataPoint - Single BCI reading
 * @returns {number} Stress index (typically 0.1-3.0 range)
 */
export const calculateStressIndex = (dataPoint) => {
  const highBeta = dataPoint[BCI_COLUMNS.HIGH_BETA] || 0;
  const lowAlpha = dataPoint[BCI_COLUMNS.LOW_ALPHA] || 0;
  const highAlpha = dataPoint[BCI_COLUMNS.HIGH_ALPHA] || 0;

  const alpha = lowAlpha + highAlpha;

  return alpha > 0 ? highBeta / alpha : 0;
};

/**
 * Focus/Attention Quality Index
 *
 * Combines attention score with brainwave ratios for a more robust focus metric.
 * Higher values indicate sustained, quality focus.
 *
 * @param {Object} dataPoint - Single BCI reading
 * @returns {number} Focus quality (0-100 scale)
 */
export const calculateFocusQualityIndex = (dataPoint) => {
  const attention = dataPoint[BCI_COLUMNS.ATTENTION] || 0;
  const engagement = calculateEngagementIndex(dataPoint);
  const drowsiness = calculateDrowsinessIndex(dataPoint);

  // Normalize engagement (typical range 0.2-3.0) to 0-100
  const normalizedEngagement = Math.min(100, engagement * 33);

  // Drowsiness penalty (high drowsiness = lower quality focus)
  const drowsinessPenalty = Math.min(30, drowsiness * 10);

  // Combine attention (60%), engagement (30%), with drowsiness penalty (10%)
  const focusQuality = attention * 0.6 + normalizedEngagement * 0.3 - drowsinessPenalty;

  return Math.max(0, Math.min(100, focusQuality));
};

// ============================================================================
// BATCH PROCESSING
// ============================================================================

/**
 * Calculate all cognitive indices for an entire session
 * @param {Object[]} data - Array of BCI readings
 * @returns {Object} All indices as time series
 */
export const calculateAllIndices = (data) => {
  if (!data || data.length === 0) {
    return null;
  }

  return {
    engagement: data.map(calculateEngagementIndex),
    cognitiveLoad: data.map(calculateCognitiveLoadIndex),
    relaxation: data.map(calculateRelaxationIndex),
    drowsiness: data.map(calculateDrowsinessIndex),
    stress: data.map(calculateStressIndex),
    focusQuality: data.map(calculateFocusQualityIndex),
    timestamps: data.map(d => d.time || d[BCI_COLUMNS.TIMESTAMP]),
  };
};

/**
 * Calculate index statistics for a session
 * @param {Object[]} data - Array of BCI readings
 * @returns {Object} Statistics for each index
 */
export const calculateIndexStatistics = (data) => {
  const indices = calculateAllIndices(data);
  if (!indices) return null;

  const calcStats = (values) => {
    const valid = values.filter(v => !isNaN(v) && isFinite(v));
    if (valid.length === 0) return null;

    const mean = valid.reduce((a, b) => a + b, 0) / valid.length;
    const variance = valid.reduce((sum, v) => sum + Math.pow(v - mean, 2), 0) / valid.length;
    const stdDev = Math.sqrt(variance);

    return {
      mean: round(mean, 3),
      stdDev: round(stdDev, 3),
      min: round(Math.min(...valid), 3),
      max: round(Math.max(...valid), 3),
      range: round(Math.max(...valid) - Math.min(...valid), 3),
    };
  };

  return {
    engagement: calcStats(indices.engagement),
    cognitiveLoad: calcStats(indices.cognitiveLoad),
    relaxation: calcStats(indices.relaxation),
    drowsiness: calcStats(indices.drowsiness),
    stress: calcStats(indices.stress),
    focusQuality: calcStats(indices.focusQuality),
  };
};

// ============================================================================
// NORMALIZATION UTILITIES
// ============================================================================

/**
 * Normalize index values to 0-100 scale using min-max normalization
 * @param {number[]} values - Raw index values
 * @param {number} [minExpected] - Expected minimum (optional)
 * @param {number} [maxExpected] - Expected maximum (optional)
 * @returns {number[]} Normalized values (0-100)
 */
export const normalizeIndex = (values, minExpected = null, maxExpected = null) => {
  const valid = values.filter(v => !isNaN(v) && isFinite(v));
  if (valid.length === 0) return values.map(() => 50);

  const min = minExpected !== null ? minExpected : Math.min(...valid);
  const max = maxExpected !== null ? maxExpected : Math.max(...valid);
  const range = max - min;

  if (range === 0) return values.map(() => 50);

  return values.map(v => {
    if (isNaN(v) || !isFinite(v)) return 50;
    return Math.max(0, Math.min(100, ((v - min) / range) * 100));
  });
};

/**
 * Z-score normalization for comparing across sessions
 * @param {number[]} values - Raw values
 * @returns {Object} Z-scored values and reference stats
 */
export const zScoreNormalize = (values) => {
  const valid = values.filter(v => !isNaN(v) && isFinite(v));
  if (valid.length === 0) return { zScores: values.map(() => 0), mean: 0, stdDev: 1 };

  const mean = valid.reduce((a, b) => a + b, 0) / valid.length;
  const variance = valid.reduce((sum, v) => sum + Math.pow(v - mean, 2), 0) / valid.length;
  const stdDev = Math.sqrt(variance) || 1;

  return {
    zScores: values.map(v => isNaN(v) || !isFinite(v) ? 0 : (v - mean) / stdDev),
    mean: round(mean, 3),
    stdDev: round(stdDev, 3),
  };
};

// ============================================================================
// INDEX INTERPRETATION
// ============================================================================

/**
 * Interpretation guidelines for cognitive indices
 */
export const IndexInterpretation = {
  engagement: {
    low: { threshold: 0.5, label: 'Low Engagement', description: 'Passive or distracted state' },
    moderate: { threshold: 1.0, label: 'Moderate Engagement', description: 'Normal active state' },
    high: { threshold: 1.5, label: 'High Engagement', description: 'Actively processing/alert' },
  },
  cognitiveLoad: {
    low: { threshold: 0.7, label: 'Low Load', description: 'Task is easy or automated' },
    moderate: { threshold: 1.2, label: 'Moderate Load', description: 'Optimal challenge level' },
    high: { threshold: 1.8, label: 'High Load', description: 'Task may be overwhelming' },
  },
  relaxation: {
    low: { threshold: 0.3, label: 'Alert/Active', description: 'Active mental processing' },
    moderate: { threshold: 0.7, label: 'Calm', description: 'Relaxed but aware' },
    high: { threshold: 1.2, label: 'Very Relaxed', description: 'Deep relaxation state' },
  },
  drowsiness: {
    low: { threshold: 1.0, label: 'Alert', description: 'Good alertness level' },
    moderate: { threshold: 2.0, label: 'Mildly Fatigued', description: 'Some fatigue detected' },
    high: { threshold: 3.0, label: 'Drowsy', description: 'Consider taking a break' },
  },
};

/**
 * Get interpretation for an index value
 * @param {string} indexName - Name of the index
 * @param {number} value - Index value
 * @returns {Object} Interpretation with label and description
 */
export const interpretIndex = (indexName, value) => {
  const guidelines = IndexInterpretation[indexName];
  if (!guidelines) return { label: 'Unknown', description: 'No interpretation available' };

  if (value < guidelines.low.threshold) {
    return guidelines.low;
  } else if (value < guidelines.moderate.threshold) {
    return guidelines.moderate;
  } else {
    return guidelines.high;
  }
};

// ============================================================================
// BAND POWER ANALYSIS
// ============================================================================

/**
 * Calculate relative band power (percentage of total power)
 * @param {Object} dataPoint - Single BCI reading
 * @returns {Object} Relative power for each band
 */
export const calculateRelativeBandPower = (dataPoint) => {
  const bands = {
    delta: dataPoint[BCI_COLUMNS.DELTA] || 0,
    theta: dataPoint[BCI_COLUMNS.THETA] || 0,
    lowAlpha: dataPoint[BCI_COLUMNS.LOW_ALPHA] || 0,
    highAlpha: dataPoint[BCI_COLUMNS.HIGH_ALPHA] || 0,
    lowBeta: dataPoint[BCI_COLUMNS.LOW_BETA] || 0,
    highBeta: dataPoint[BCI_COLUMNS.HIGH_BETA] || 0,
    lowGamma: dataPoint[BCI_COLUMNS.LOW_GAMMA] || 0,
    midGamma: dataPoint[BCI_COLUMNS.MIDDLE_GAMMA] || 0,
  };

  const totalPower = Object.values(bands).reduce((a, b) => a + b, 0);

  if (totalPower === 0) return null;

  const relative = {};
  Object.entries(bands).forEach(([band, power]) => {
    relative[band] = round((power / totalPower) * 100, 2);
  });

  // Combined bands
  relative.alpha = relative.lowAlpha + relative.highAlpha;
  relative.beta = relative.lowBeta + relative.highBeta;
  relative.gamma = relative.lowGamma + relative.midGamma;

  return relative;
};

/**
 * Calculate band power dominance
 * @param {Object[]} data - Array of BCI readings
 * @returns {Object} Band dominance analysis
 */
export const analyzeBandDominance = (data) => {
  const bandTotals = {
    delta: 0, theta: 0, alpha: 0, beta: 0, gamma: 0
  };

  data.forEach(point => {
    bandTotals.delta += point[BCI_COLUMNS.DELTA] || 0;
    bandTotals.theta += point[BCI_COLUMNS.THETA] || 0;
    bandTotals.alpha += (point[BCI_COLUMNS.LOW_ALPHA] || 0) + (point[BCI_COLUMNS.HIGH_ALPHA] || 0);
    bandTotals.beta += (point[BCI_COLUMNS.LOW_BETA] || 0) + (point[BCI_COLUMNS.HIGH_BETA] || 0);
    bandTotals.gamma += (point[BCI_COLUMNS.LOW_GAMMA] || 0) + (point[BCI_COLUMNS.MIDDLE_GAMMA] || 0);
  });

  const total = Object.values(bandTotals).reduce((a, b) => a + b, 0);

  const percentages = {};
  Object.entries(bandTotals).forEach(([band, power]) => {
    percentages[band] = round((power / total) * 100, 1);
  });

  const dominantBand = Object.entries(percentages).sort((a, b) => b[1] - a[1])[0];

  return {
    percentages,
    dominantBand: dominantBand[0],
    dominantPercentage: dominantBand[1],
  };
};
