/**
 * Comprehensive Statistical Analysis Utilities for BCI Research
 *
 * This module provides rigorous statistical functions following best practices
 * for neuroscience research and VR studies.
 */

/**
 * Round to specified decimal places
 * @param {number} value - Value to round
 * @param {number} decimals - Decimal places
 * @returns {number} Rounded value
 */
export const round = (value, decimals) =>
  Math.round(value * Math.pow(10, decimals)) / Math.pow(10, decimals);

/**
 * Comprehensive descriptive statistics calculator
 * Extends beyond basic mean/SD to include all metrics needed for research reporting.
 *
 * @param {number[]} values - Array of numeric values
 * @returns {Object|null} Statistical summary or null if insufficient data
 */
export const calculateDescriptiveStats = (values) => {
  const validValues = values.filter(v => v !== null && v !== undefined && !isNaN(v));
  if (validValues.length === 0) return null;

  const n = validValues.length;
  const sorted = [...validValues].sort((a, b) => a - b);

  // === Central Tendency ===
  const sum = validValues.reduce((a, b) => a + b, 0);
  const mean = sum / n;

  // Median
  const median = n % 2 === 0
    ? (sorted[n / 2 - 1] + sorted[n / 2]) / 2
    : sorted[Math.floor(n / 2)];

  // Mode (binned for continuous data - 5-unit bins)
  const binSize = 5;
  const bins = {};
  validValues.forEach(v => {
    const bin = Math.floor(v / binSize) * binSize;
    bins[bin] = (bins[bin] || 0) + 1;
  });
  const modeBin = Object.entries(bins).sort((a, b) => b[1] - a[1])[0];
  const mode = Number(modeBin[0]) + binSize / 2;

  // === Dispersion ===
  // Using n-1 (Bessel's correction) for sample variance
  const squaredDiffs = validValues.map(v => Math.pow(v - mean, 2));
  const variance = squaredDiffs.reduce((a, b) => a + b, 0) / (n - 1);
  const stdDev = Math.sqrt(variance);
  const sem = stdDev / Math.sqrt(n); // Standard Error of Mean

  // Range statistics
  const min = sorted[0];
  const max = sorted[n - 1];
  const range = max - min;

  // Quartiles (using linear interpolation method)
  const q1Index = (n - 1) * 0.25;
  const q3Index = (n - 1) * 0.75;
  const q1 = interpolatePercentile(sorted, q1Index);
  const q3 = interpolatePercentile(sorted, q3Index);
  const iqr = q3 - q1;

  // === Shape Statistics ===
  // Skewness (Fisher's adjustment for sample)
  const cubedDiffs = validValues.map(v => Math.pow((v - mean) / stdDev, 3));
  const skewness = (n / ((n - 1) * (n - 2))) * cubedDiffs.reduce((a, b) => a + b, 0);

  // Kurtosis (excess kurtosis, Fisher's definition)
  const fourthDiffs = validValues.map(v => Math.pow((v - mean) / stdDev, 4));
  const kurtosisNumerator = (n * (n + 1) / ((n - 1) * (n - 2) * (n - 3))) *
    fourthDiffs.reduce((a, b) => a + b, 0);
  const kurtosisCorrection = (3 * (n - 1) * (n - 1)) / ((n - 2) * (n - 3));
  const kurtosis = kurtosisNumerator - kurtosisCorrection;

  // Coefficient of Variation (CV) - relative variability
  const cv = mean !== 0 ? (stdDev / Math.abs(mean)) * 100 : 0;

  // === Confidence Intervals ===
  // Using t-critical value approximation (z for large n)
  const tCritical = n > 30 ? 1.96 : getTCritical(n - 1, 0.05);
  const ci95Lower = mean - tCritical * sem;
  const ci95Upper = mean + tCritical * sem;

  // === Normality Assessment ===
  const normalityAssessment = assessNormality(skewness, kurtosis, n);

  return {
    n,
    // Central tendency
    mean: round(mean, 2),
    median: round(median, 2),
    mode: round(mode, 2),
    // Dispersion
    stdDev: round(stdDev, 2),
    variance: round(variance, 2),
    sem: round(sem, 3),
    min: round(min, 2),
    max: round(max, 2),
    range: round(range, 2),
    // Quartiles
    q1: round(q1, 2),
    q3: round(q3, 2),
    iqr: round(iqr, 2),
    // Shape
    skewness: round(skewness, 3),
    kurtosis: round(kurtosis, 3),
    cv: round(cv, 2),
    // Confidence interval
    ci95: { lower: round(ci95Lower, 2), upper: round(ci95Upper, 2) },
    // Normality
    normalityAssessment,
    // Interpretation helpers
    skewnessInterpretation: interpretSkewness(skewness),
    kurtosisInterpretation: interpretKurtosis(kurtosis),
    variabilityLevel: cv < 20 ? 'low' : cv < 40 ? 'moderate' : 'high',
  };
};

/**
 * Interpolate percentile value
 */
const interpolatePercentile = (sorted, index) => {
  const lower = Math.floor(index);
  const upper = Math.ceil(index);
  if (lower === upper) return sorted[lower];
  return sorted[lower] + (index - lower) * (sorted[upper] - sorted[lower]);
};

/**
 * Get t-critical value approximation
 */
const getTCritical = (df, alpha) => {
  // Approximation for common df values
  const tTable = {
    1: 12.706, 2: 4.303, 3: 3.182, 4: 2.776, 5: 2.571,
    6: 2.447, 7: 2.365, 8: 2.306, 9: 2.262, 10: 2.228,
    15: 2.131, 20: 2.086, 25: 2.060, 30: 2.042,
  };

  if (tTable[df]) return tTable[df];

  // Linear interpolation for intermediate values
  const keys = Object.keys(tTable).map(Number).sort((a, b) => a - b);
  for (let i = 0; i < keys.length - 1; i++) {
    if (df > keys[i] && df < keys[i + 1]) {
      const ratio = (df - keys[i]) / (keys[i + 1] - keys[i]);
      return tTable[keys[i]] + ratio * (tTable[keys[i + 1]] - tTable[keys[i]]);
    }
  }

  return 1.96; // Default to z-score for large df
};

/**
 * Assess normality based on skewness and kurtosis
 */
const assessNormality = (skewness, kurtosis, n) => {
  const absSkewness = Math.abs(skewness);
  const absKurtosis = Math.abs(kurtosis);

  // Standard error approximations
  const seSkewness = Math.sqrt(6 / n);
  const seKurtosis = Math.sqrt(24 / n);

  const skewnessZ = absSkewness / seSkewness;
  const kurtosisZ = absKurtosis / seKurtosis;

  // Rough interpretation
  if (skewnessZ < 2 && kurtosisZ < 2) {
    return { assessment: 'approximately normal', useParametric: true };
  } else if (skewnessZ < 3 && kurtosisZ < 3) {
    return { assessment: 'mildly non-normal', useParametric: true };
  } else {
    return { assessment: 'substantially non-normal', useParametric: false };
  }
};

const interpretSkewness = (skewness) => {
  if (skewness < -1) return 'highly left-skewed';
  if (skewness < -0.5) return 'moderately left-skewed';
  if (skewness < 0.5) return 'approximately symmetric';
  if (skewness < 1) return 'moderately right-skewed';
  return 'highly right-skewed';
};

const interpretKurtosis = (kurtosis) => {
  if (kurtosis < -1) return 'very flat (platykurtic)';
  if (kurtosis < 0) return 'slightly flat';
  if (kurtosis < 1) return 'approximately normal';
  if (kurtosis < 2) return 'slightly peaked';
  return 'very peaked (leptokurtic)';
};

/**
 * Error function approximation (Abramowitz and Stegun)
 */
export const erf = (x) => {
  const a1 = 0.254829592;
  const a2 = -0.284496736;
  const a3 = 1.421413741;
  const a4 = -1.453152027;
  const a5 = 1.061405429;
  const p = 0.3275911;

  const sign = x < 0 ? -1 : 1;
  x = Math.abs(x);

  const t = 1.0 / (1.0 + p * x);
  const y = 1.0 - (((((a5 * t + a4) * t) + a3) * t + a2) * t + a1) * t * Math.exp(-x * x);

  return sign * y;
};

/**
 * Standard normal CDF
 */
export const normalCDF = (x) => 0.5 * (1 + erf(x / Math.sqrt(2)));

/**
 * Approximate t-distribution CDF
 */
export const tDistributionCDF = (t, df) => {
  if (df > 30) {
    // Use normal approximation for large df
    return normalCDF(t);
  }

  // Approximation using incomplete beta function
  const x = df / (df + t * t);
  const a = df / 2;
  const b = 0.5;

  // Simplified incomplete beta approximation
  const beta = incompleteBetaApprox(a, b, x);

  return t > 0 ? 1 - 0.5 * beta : 0.5 * beta;
};

/**
 * Incomplete beta function approximation
 */
const incompleteBetaApprox = (a, b, x) => {
  if (x === 0) return 0;
  if (x === 1) return 1;

  // Using continued fraction approximation
  const bt = Math.exp(
    lgamma(a + b) - lgamma(a) - lgamma(b) +
    a * Math.log(x) + b * Math.log(1 - x)
  );

  if (x < (a + 1) / (a + b + 2)) {
    return bt * betaCF(a, b, x) / a;
  } else {
    return 1 - bt * betaCF(b, a, 1 - x) / b;
  }
};

/**
 * Log gamma function (Lanczos approximation)
 */
const lgamma = (x) => {
  const g = 7;
  const c = [
    0.99999999999980993,
    676.5203681218851,
    -1259.1392167224028,
    771.32342877765313,
    -176.61502916214059,
    12.507343278686905,
    -0.13857109526572012,
    9.9843695780195716e-6,
    1.5056327351493116e-7
  ];

  if (x < 0.5) {
    return Math.log(Math.PI / Math.sin(Math.PI * x)) - lgamma(1 - x);
  }

  x -= 1;
  let a = c[0];
  const t = x + g + 0.5;

  for (let i = 1; i < g + 2; i++) {
    a += c[i] / (x + i);
  }

  return 0.5 * Math.log(2 * Math.PI) + (x + 0.5) * Math.log(t) - t + Math.log(a);
};

/**
 * Continued fraction for incomplete beta
 */
const betaCF = (a, b, x) => {
  const maxIterations = 100;
  const epsilon = 3e-7;

  const qab = a + b;
  const qap = a + 1;
  const qam = a - 1;

  let c = 1;
  let d = 1 - qab * x / qap;

  if (Math.abs(d) < 1e-30) d = 1e-30;
  d = 1 / d;
  let h = d;

  for (let m = 1; m <= maxIterations; m++) {
    const m2 = 2 * m;
    let aa = m * (b - m) * x / ((qam + m2) * (a + m2));

    d = 1 + aa * d;
    if (Math.abs(d) < 1e-30) d = 1e-30;
    c = 1 + aa / c;
    if (Math.abs(c) < 1e-30) c = 1e-30;
    d = 1 / d;
    h *= d * c;

    aa = -(a + m) * (qab + m) * x / ((a + m2) * (qap + m2));

    d = 1 + aa * d;
    if (Math.abs(d) < 1e-30) d = 1e-30;
    c = 1 + aa / c;
    if (Math.abs(c) < 1e-30) c = 1e-30;
    d = 1 / d;

    const del = d * c;
    h *= del;

    if (Math.abs(del - 1) < epsilon) break;
  }

  return h;
};

/**
 * Calculate percentiles
 * @param {number[]} values - Array of values
 * @param {number[]} percentiles - Array of percentiles (0-100)
 * @returns {Object} Percentile values
 */
export const calculatePercentiles = (values, percentiles = [5, 10, 25, 50, 75, 90, 95]) => {
  const sorted = [...values].filter(v => !isNaN(v)).sort((a, b) => a - b);
  const n = sorted.length;

  const result = {};
  percentiles.forEach(p => {
    const index = (p / 100) * (n - 1);
    result[`p${p}`] = interpolatePercentile(sorted, index);
  });

  return result;
};

/**
 * Detect outliers using IQR method
 * @param {number[]} values - Array of values
 * @param {number} multiplier - IQR multiplier (1.5 for mild, 3 for extreme)
 * @returns {Object} Outlier analysis
 */
export const detectOutliers = (values, multiplier = 1.5) => {
  const validValues = values.filter(v => !isNaN(v));
  const sorted = [...validValues].sort((a, b) => a - b);
  const n = sorted.length;

  const q1 = interpolatePercentile(sorted, (n - 1) * 0.25);
  const q3 = interpolatePercentile(sorted, (n - 1) * 0.75);
  const iqr = q3 - q1;

  const lowerBound = q1 - multiplier * iqr;
  const upperBound = q3 + multiplier * iqr;

  const outliers = validValues.filter(v => v < lowerBound || v > upperBound);
  const outlierIndices = values.map((v, i) => ({ value: v, index: i }))
    .filter(item => item.value < lowerBound || item.value > upperBound)
    .map(item => item.index);

  return {
    q1: round(q1, 2),
    q3: round(q3, 2),
    iqr: round(iqr, 2),
    lowerBound: round(lowerBound, 2),
    upperBound: round(upperBound, 2),
    outlierCount: outliers.length,
    outlierPercentage: round((outliers.length / validValues.length) * 100, 1),
    outlierIndices,
    outlierValues: outliers,
  };
};
