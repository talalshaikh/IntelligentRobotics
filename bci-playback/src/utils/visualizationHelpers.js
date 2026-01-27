/**
 * Visualization Helpers for BCI Analytics
 *
 * This module provides color schemes, formatting, and configuration
 * utilities for creating consistent, publication-ready visualizations.
 */

// ============================================================================
// STATISTICAL SIGNIFICANCE COLORS
// ============================================================================

/**
 * Color scheme for statistical significance levels
 */
export const SignificanceColors = {
  HIGHLY_SIGNIFICANT: '#1B5E20', // p < 0.001
  SIGNIFICANT: '#4CAF50',        // p < 0.01
  MARGINALLY_SIGNIFICANT: '#8BC34A', // p < 0.05
  MARGINAL: '#FFC107',           // p < 0.1
  NOT_SIGNIFICANT: '#9E9E9E',    // p >= 0.1
};

/**
 * Get color based on p-value
 * @param {number} pValue - Statistical p-value
 * @returns {string} Hex color code
 */
export const getSignificanceColor = (pValue) => {
  if (pValue === null || pValue === undefined) return SignificanceColors.NOT_SIGNIFICANT;
  if (pValue < 0.001) return SignificanceColors.HIGHLY_SIGNIFICANT;
  if (pValue < 0.01) return SignificanceColors.SIGNIFICANT;
  if (pValue < 0.05) return SignificanceColors.MARGINALLY_SIGNIFICANT;
  if (pValue < 0.1) return SignificanceColors.MARGINAL;
  return SignificanceColors.NOT_SIGNIFICANT;
};

/**
 * Get significance label (stars) for p-value
 * @param {number} pValue - Statistical p-value
 * @returns {string} Significance stars or 'ns'
 */
export const getSignificanceLabel = (pValue) => {
  if (pValue === null || pValue === undefined) return '';
  if (pValue < 0.001) return '***';
  if (pValue < 0.01) return '**';
  if (pValue < 0.05) return '*';
  return 'ns';
};

/**
 * Get significance description
 * @param {number} pValue - Statistical p-value
 * @returns {string} Human-readable description
 */
export const getSignificanceDescription = (pValue) => {
  if (pValue === null || pValue === undefined) return 'Unknown';
  if (pValue < 0.001) return 'Highly significant (p < 0.001)';
  if (pValue < 0.01) return 'Very significant (p < 0.01)';
  if (pValue < 0.05) return 'Significant (p < 0.05)';
  if (pValue < 0.1) return 'Marginally significant (p < 0.1)';
  return 'Not significant (p >= 0.1)';
};

// ============================================================================
// EFFECT SIZE COLORS
// ============================================================================

/**
 * Color scheme for Cohen's d effect sizes
 */
export const EffectSizeColors = {
  LARGE: '#1565C0',      // |d| >= 0.8
  MEDIUM: '#42A5F5',     // |d| >= 0.5
  SMALL: '#90CAF9',      // |d| >= 0.2
  NEGLIGIBLE: '#E3F2FD', // |d| < 0.2
};

/**
 * Get color based on Cohen's d effect size
 * @param {number} cohensD - Cohen's d value
 * @returns {string} Hex color code
 */
export const getEffectSizeColor = (cohensD) => {
  const absD = Math.abs(cohensD || 0);
  if (absD >= 0.8) return EffectSizeColors.LARGE;
  if (absD >= 0.5) return EffectSizeColors.MEDIUM;
  if (absD >= 0.2) return EffectSizeColors.SMALL;
  return EffectSizeColors.NEGLIGIBLE;
};

/**
 * Get effect size label
 * @param {number} cohensD - Cohen's d value
 * @returns {Object} Label and description
 */
export const getEffectSizeLabel = (cohensD) => {
  const absD = Math.abs(cohensD || 0);
  if (absD >= 0.8) return { label: 'Large', description: 'Strong practical significance' };
  if (absD >= 0.5) return { label: 'Medium', description: 'Moderate practical significance' };
  if (absD >= 0.2) return { label: 'Small', description: 'Weak practical significance' };
  return { label: 'Negligible', description: 'No practical significance' };
};

// ============================================================================
// CORRELATION COLORS
// ============================================================================

/**
 * Color scheme for correlation coefficients
 */
export const CorrelationColors = {
  STRONG_POSITIVE: '#1B5E20',    // r >= 0.7
  MODERATE_POSITIVE: '#4CAF50',  // r >= 0.4
  WEAK_POSITIVE: '#A5D6A7',      // r >= 0.2
  NEGLIGIBLE_POSITIVE: '#E8F5E9', // r >= 0
  NEGLIGIBLE_NEGATIVE: '#FFEBEE', // r >= -0.2
  WEAK_NEGATIVE: '#EF9A9A',      // r >= -0.4
  MODERATE_NEGATIVE: '#F44336',  // r >= -0.7
  STRONG_NEGATIVE: '#B71C1C',    // r < -0.7
};

/**
 * Get color based on correlation coefficient
 * @param {number} r - Correlation coefficient
 * @returns {string} Hex color code
 */
export const getCorrelationColor = (r) => {
  if (r === null || r === undefined) return '#FFFFFF';
  if (r >= 0.7) return CorrelationColors.STRONG_POSITIVE;
  if (r >= 0.4) return CorrelationColors.MODERATE_POSITIVE;
  if (r >= 0.2) return CorrelationColors.WEAK_POSITIVE;
  if (r >= 0) return CorrelationColors.NEGLIGIBLE_POSITIVE;
  if (r >= -0.2) return CorrelationColors.NEGLIGIBLE_NEGATIVE;
  if (r >= -0.4) return CorrelationColors.WEAK_NEGATIVE;
  if (r >= -0.7) return CorrelationColors.MODERATE_NEGATIVE;
  return CorrelationColors.STRONG_NEGATIVE;
};

/**
 * Get correlation strength label
 * @param {number} r - Correlation coefficient
 * @returns {string} Strength description
 */
export const getCorrelationLabel = (r) => {
  const absR = Math.abs(r || 0);
  const direction = r >= 0 ? 'positive' : 'negative';

  if (absR >= 0.7) return `Strong ${direction}`;
  if (absR >= 0.4) return `Moderate ${direction}`;
  if (absR >= 0.2) return `Weak ${direction}`;
  return 'Negligible';
};

// ============================================================================
// METRIC VALUE COLORS
// ============================================================================

/**
 * Get color for BCI metric value (attention/meditation on 0-100 scale)
 * @param {number} value - Metric value (0-100)
 * @param {string} type - 'attention' or 'meditation'
 * @returns {string} Hex color code
 */
export const getMetricValueColor = (value, type = 'attention') => {
  const colors = type === 'meditation'
    ? {
        veryHigh: '#1565C0',  // >= 80
        high: '#42A5F5',      // >= 60
        medium: '#90CAF9',    // >= 40
        low: '#BBDEFB',       // >= 20
        veryLow: '#E3F2FD',   // < 20
      }
    : {
        veryHigh: '#C62828',  // >= 80
        high: '#EF5350',      // >= 60
        medium: '#EF9A9A',    // >= 40
        low: '#FFCDD2',       // >= 20
        veryLow: '#FFEBEE',   // < 20
      };

  if (value >= 80) return colors.veryHigh;
  if (value >= 60) return colors.high;
  if (value >= 40) return colors.medium;
  if (value >= 20) return colors.low;
  return colors.veryLow;
};

// ============================================================================
// CHART CONFIGURATIONS
// ============================================================================

/**
 * Create confidence interval dataset for Chart.js
 * @param {number[]} meanData - Mean values
 * @param {number[]} lowerCI - Lower CI bounds
 * @param {number[]} upperCI - Upper CI bounds
 * @param {string} color - Base color
 * @param {string} label - Dataset label
 * @returns {Object} Chart.js datasets configuration
 */
export const createCIDatasets = (meanData, lowerCI, upperCI, color, label = 'Mean') => ({
  datasets: [
    {
      label: `${label} (95% CI)`,
      data: upperCI,
      borderColor: 'transparent',
      backgroundColor: `${color}20`, // 20% opacity
      fill: '+1',
      pointRadius: 0,
      tension: 0.4,
    },
    {
      label,
      data: meanData,
      borderColor: color,
      backgroundColor: 'transparent',
      borderWidth: 2,
      pointRadius: 0,
      tension: 0.4,
    },
    {
      label: 'CI Lower',
      data: lowerCI,
      borderColor: 'transparent',
      backgroundColor: 'transparent',
      fill: false,
      pointRadius: 0,
      tension: 0.4,
    },
  ],
});

/**
 * Publication-ready chart options for Chart.js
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
        font: {
          family: 'Arial, sans-serif',
          size: 11,
        },
        usePointStyle: true,
        padding: 15,
      },
    },
    title: {
      display: false, // Usually added separately in papers
      font: {
        family: 'Arial, sans-serif',
        size: 14,
        weight: 'bold',
      },
    },
    tooltip: {
      backgroundColor: 'rgba(0, 0, 0, 0.8)',
      titleFont: { family: 'Arial, sans-serif', size: 12 },
      bodyFont: { family: 'Arial, sans-serif', size: 11 },
      padding: 10,
      cornerRadius: 4,
    },
  },

  scales: {
    x: {
      title: {
        display: true,
        font: {
          family: 'Arial, sans-serif',
          size: 12,
        },
        color: '#333',
      },
      ticks: {
        font: {
          family: 'Arial, sans-serif',
          size: 10,
        },
        color: '#666',
      },
      grid: {
        display: false,
      },
    },
    y: {
      title: {
        display: true,
        font: {
          family: 'Arial, sans-serif',
          size: 12,
        },
        color: '#333',
      },
      ticks: {
        font: {
          family: 'Arial, sans-serif',
          size: 10,
        },
        color: '#666',
      },
      grid: {
        color: 'rgba(0, 0, 0, 0.1)',
        drawBorder: true,
      },
    },
  },
};

/**
 * Get chart options with custom axis labels
 * @param {string} xLabel - X-axis label
 * @param {string} yLabel - Y-axis label
 * @param {Object} overrides - Additional option overrides
 * @returns {Object} Chart.js options
 */
export const getChartOptionsWithLabels = (xLabel, yLabel, overrides = {}) => ({
  ...publicationChartOptions,
  scales: {
    ...publicationChartOptions.scales,
    x: {
      ...publicationChartOptions.scales.x,
      title: {
        ...publicationChartOptions.scales.x.title,
        text: xLabel,
      },
    },
    y: {
      ...publicationChartOptions.scales.y,
      title: {
        ...publicationChartOptions.scales.y.title,
        text: yLabel,
      },
    },
  },
  ...overrides,
});

// ============================================================================
// FORMATTING UTILITIES
// ============================================================================

/**
 * Format p-value for display
 * @param {number} pValue - P-value
 * @param {number} decimals - Decimal places
 * @returns {string} Formatted p-value
 */
export const formatPValue = (pValue, decimals = 4) => {
  if (pValue === null || pValue === undefined) return '-';
  if (pValue < 0.001) return 'p < 0.001';
  return `p = ${pValue.toFixed(decimals)}`;
};

/**
 * Format effect size for display
 * @param {number} d - Cohen's d or similar
 * @param {number} decimals - Decimal places
 * @returns {string} Formatted effect size
 */
export const formatEffectSize = (d, decimals = 2) => {
  if (d === null || d === undefined) return '-';
  return `d = ${d.toFixed(decimals)}`;
};

/**
 * Format correlation for display
 * @param {number} r - Correlation coefficient
 * @param {number} decimals - Decimal places
 * @returns {string} Formatted correlation
 */
export const formatCorrelation = (r, decimals = 3) => {
  if (r === null || r === undefined) return '-';
  return `r = ${r.toFixed(decimals)}`;
};

/**
 * Format confidence interval for display
 * @param {number} lower - Lower bound
 * @param {number} upper - Upper bound
 * @param {number} decimals - Decimal places
 * @returns {string} Formatted CI
 */
export const formatCI = (lower, upper, decimals = 2) => {
  if (lower === null || upper === null) return '-';
  return `[${lower.toFixed(decimals)}, ${upper.toFixed(decimals)}]`;
};

/**
 * Format percentage
 * @param {number} value - Decimal or percentage value
 * @param {number} decimals - Decimal places
 * @param {boolean} isDecimal - Whether input is decimal (0.5) or percentage (50)
 * @returns {string} Formatted percentage
 */
export const formatPercentage = (value, decimals = 1, isDecimal = false) => {
  if (value === null || value === undefined) return '-';
  const pct = isDecimal ? value * 100 : value;
  return `${pct.toFixed(decimals)}%`;
};

/**
 * Format duration from seconds
 * @param {number} seconds - Duration in seconds
 * @returns {string} Formatted duration
 */
export const formatDuration = (seconds) => {
  if (seconds === null || seconds === undefined) return '-';
  if (seconds < 60) return `${Math.round(seconds)}s`;
  const minutes = Math.floor(seconds / 60);
  const secs = Math.round(seconds % 60);
  if (minutes < 60) {
    return secs > 0 ? `${minutes}m ${secs}s` : `${minutes}m`;
  }
  const hours = Math.floor(minutes / 60);
  const mins = minutes % 60;
  return `${hours}h ${mins}m`;
};

// ============================================================================
// CHART TYPE RECOMMENDATIONS
// ============================================================================

/**
 * Get recommended chart type for analysis type
 * @param {string} analysisType - Type of analysis
 * @returns {Object} Chart recommendation
 */
export const getRecommendedChart = (analysisType) => {
  const recommendations = {
    'time-series': {
      primary: 'line',
      secondary: 'area',
      rationale: 'Shows temporal evolution clearly with trends visible',
    },
    'distribution': {
      primary: 'histogram',
      secondary: 'box',
      rationale: 'Reveals data spread, central tendency, and normality',
    },
    'correlation': {
      primary: 'scatter',
      secondary: 'heatmap',
      rationale: 'Shows relationship strength and direction between variables',
    },
    'comparison': {
      primary: 'bar',
      secondary: 'radar',
      rationale: 'Enables direct comparison of discrete categories or sessions',
    },
    'state-analysis': {
      primary: 'timeline',
      secondary: 'pie',
      rationale: 'Shows state sequences over time and proportions',
    },
    'event-related': {
      primary: 'line-with-ci',
      secondary: 'bar',
      rationale: 'Shows response dynamics with uncertainty bands',
    },
    'brainwave-bands': {
      primary: 'stacked-area',
      secondary: 'radar',
      rationale: 'Shows relative power distribution across frequency bands',
    },
    'pre-post': {
      primary: 'paired-bar',
      secondary: 'slope',
      rationale: 'Highlights change direction and magnitude for each participant/session',
    },
  };

  return recommendations[analysisType] || {
    primary: 'bar',
    secondary: 'line',
    rationale: 'General purpose visualization',
  };
};
