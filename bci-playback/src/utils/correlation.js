/**
 * Correlation Analysis Utilities for BCI Research
 *
 * This module provides methods for analyzing relationships between
 * BCI metrics and questionnaire responses.
 */

import { round, tDistributionCDF } from './statistics';

// ============================================================================
// CORRELATION COEFFICIENTS
// ============================================================================

/**
 * Pearson correlation coefficient (parametric)
 *
 * Measures the linear relationship between two continuous variables.
 *
 * Interpretation (rule of thumb):
 *   |r| < 0.3  = weak
 *   |r| < 0.7  = moderate
 *   |r| >= 0.7 = strong
 *
 * @param {number[]} x - First variable array
 * @param {number[]} y - Second variable array
 * @returns {Object} Correlation analysis including significance testing
 */
export const pearsonCorrelation = (x, y) => {
  // Align arrays and filter invalid values
  const minLength = Math.min(x.length, y.length);
  const pairs = [];

  for (let i = 0; i < minLength; i++) {
    if (!isNaN(x[i]) && !isNaN(y[i]) && x[i] !== null && y[i] !== null) {
      pairs.push({ x: x[i], y: y[i] });
    }
  }

  const n = pairs.length;
  if (n < 3) {
    return { error: 'Insufficient valid pairs for correlation (minimum 3 required)' };
  }

  // Calculate means
  const xMean = pairs.reduce((sum, p) => sum + p.x, 0) / n;
  const yMean = pairs.reduce((sum, p) => sum + p.y, 0) / n;

  // Calculate correlation
  let numerator = 0;
  let denomX = 0;
  let denomY = 0;

  pairs.forEach(p => {
    const xDiff = p.x - xMean;
    const yDiff = p.y - yMean;
    numerator += xDiff * yDiff;
    denomX += xDiff * xDiff;
    denomY += yDiff * yDiff;
  });

  if (denomX === 0 || denomY === 0) {
    return { error: 'Zero variance in one or both variables' };
  }

  const r = numerator / Math.sqrt(denomX * denomY);

  // Statistical significance testing
  const t = r * Math.sqrt((n - 2) / (1 - r * r));
  const df = n - 2;
  const pValue = 2 * (1 - tDistributionCDF(Math.abs(t), df));

  // Confidence interval for r using Fisher's z transformation
  const fisherZ = 0.5 * Math.log((1 + r) / (1 - r));
  const seZ = 1 / Math.sqrt(n - 3);
  const zLower = fisherZ - 1.96 * seZ;
  const zUpper = fisherZ + 1.96 * seZ;
  const rLower = (Math.exp(2 * zLower) - 1) / (Math.exp(2 * zLower) + 1);
  const rUpper = (Math.exp(2 * zUpper) - 1) / (Math.exp(2 * zUpper) + 1);

  // Effect size interpretation
  const absR = Math.abs(r);
  const strength = absR < 0.1 ? 'negligible' :
    absR < 0.3 ? 'weak' :
    absR < 0.5 ? 'moderate' :
    absR < 0.7 ? 'strong' : 'very strong';

  return {
    type: 'Pearson',
    r: round(r, 3),
    rSquared: round(r * r, 3),
    tStatistic: round(t, 3),
    df,
    pValue: round(pValue, 4),
    significant: pValue < 0.05,
    significanceLevel: pValue < 0.001 ? '***' : pValue < 0.01 ? '**' : pValue < 0.05 ? '*' : 'ns',
    ci95: { lower: round(rLower, 3), upper: round(rUpper, 3) },
    strength,
    direction: r > 0 ? 'positive' : r < 0 ? 'negative' : 'none',
    n,
    varianceExplained: `${round(r * r * 100, 1)}%`,
    interpretation: generateCorrelationInterpretation(r, pValue, strength),
  };
};

/**
 * Generate interpretation text for correlation
 */
const generateCorrelationInterpretation = (r, pValue, strength) => {
  const direction = r > 0 ? 'positive' : 'negative';
  const significant = pValue < 0.05;
  const rValue = Math.abs(r).toFixed(2);

  if (!significant) {
    return `There is no statistically significant correlation between the variables (r=${r.toFixed(2)}, p=${pValue.toFixed(3)}).`;
  }

  return `There is a ${significant ? 'significant' : 'non-significant'} ${strength} ${direction} correlation (r=${r.toFixed(2)}, p${pValue < 0.001 ? '<0.001' : '=' + pValue.toFixed(3)}), explaining ${(r * r * 100).toFixed(1)}% of the variance.`;
};

/**
 * Spearman rank correlation (non-parametric)
 *
 * Measures monotonic relationship, robust to outliers.
 * Use when data is ordinal or doesn't meet normality assumptions.
 *
 * @param {number[]} x - First variable array
 * @param {number[]} y - Second variable array
 * @returns {Object} Spearman correlation results
 */
export const spearmanCorrelation = (x, y) => {
  const minLength = Math.min(x.length, y.length);
  const pairs = [];

  for (let i = 0; i < minLength; i++) {
    if (!isNaN(x[i]) && !isNaN(y[i]) && x[i] !== null && y[i] !== null) {
      pairs.push({ x: x[i], y: y[i], index: i });
    }
  }

  const n = pairs.length;
  if (n < 3) {
    return { error: 'Insufficient valid pairs for correlation' };
  }

  // Convert to ranks
  const rankArray = (values) => {
    const sorted = values.map((v, i) => ({ v, i })).sort((a, b) => a.v - b.v);
    const ranks = new Array(values.length);

    // Handle ties by averaging ranks
    for (let i = 0; i < sorted.length; i++) {
      let j = i;
      while (j < sorted.length - 1 && sorted[j + 1].v === sorted[j].v) {
        j++;
      }
      const avgRank = (i + j) / 2 + 1; // Average rank (1-based)
      for (let k = i; k <= j; k++) {
        ranks[sorted[k].i] = avgRank;
      }
      i = j;
    }
    return ranks;
  };

  const xRanks = rankArray(pairs.map(p => p.x));
  const yRanks = rankArray(pairs.map(p => p.y));

  // Calculate Pearson correlation on ranks
  const result = pearsonCorrelation(xRanks, yRanks);

  if (result.error) return result;

  return {
    ...result,
    type: 'Spearman',
    rho: result.r, // Spearman's rho
    note: 'Non-parametric rank-based correlation, robust to outliers and ordinal data',
  };
};

/**
 * Kendall's Tau correlation (non-parametric)
 *
 * More robust than Spearman for small samples or many ties.
 *
 * @param {number[]} x - First variable array
 * @param {number[]} y - Second variable array
 * @returns {Object} Kendall's Tau results
 */
export const kendallTau = (x, y) => {
  const minLength = Math.min(x.length, y.length);
  const pairs = [];

  for (let i = 0; i < minLength; i++) {
    if (!isNaN(x[i]) && !isNaN(y[i]) && x[i] !== null && y[i] !== null) {
      pairs.push({ x: x[i], y: y[i] });
    }
  }

  const n = pairs.length;
  if (n < 3) {
    return { error: 'Insufficient valid pairs for correlation' };
  }

  // Count concordant and discordant pairs
  let concordant = 0;
  let discordant = 0;
  let tiesX = 0;
  let tiesY = 0;

  for (let i = 0; i < n - 1; i++) {
    for (let j = i + 1; j < n; j++) {
      const xDiff = pairs[j].x - pairs[i].x;
      const yDiff = pairs[j].y - pairs[i].y;
      const product = xDiff * yDiff;

      if (product > 0) {
        concordant++;
      } else if (product < 0) {
        discordant++;
      } else if (xDiff === 0 && yDiff !== 0) {
        tiesX++;
      } else if (xDiff !== 0 && yDiff === 0) {
        tiesY++;
      }
      // Both ties don't count
    }
  }

  const nPairs = (n * (n - 1)) / 2;
  const tau = (concordant - discordant) / nPairs;

  // Tau-b (corrected for ties)
  const tauB = (concordant - discordant) /
    Math.sqrt((nPairs - tiesX) * (nPairs - tiesY));

  // Significance testing (normal approximation for n > 10)
  const variance = (2 * (2 * n + 5)) / (9 * n * (n - 1));
  const z = tau / Math.sqrt(variance);
  const pValue = 2 * (1 - normalCDF(Math.abs(z)));

  return {
    type: "Kendall's Tau",
    tau: round(tau, 3),
    tauB: round(tauB, 3),
    concordant,
    discordant,
    tiesX,
    tiesY,
    zScore: round(z, 3),
    pValue: round(pValue, 4),
    significant: pValue < 0.05,
    n,
    note: 'Best for small samples or data with many ties',
  };
};

// Helper: Normal CDF
const normalCDF = (x) => {
  const a1 = 0.254829592, a2 = -0.284496736, a3 = 1.421413741;
  const a4 = -1.453152027, a5 = 1.061405429, p = 0.3275911;
  const sign = x < 0 ? -1 : 1;
  x = Math.abs(x);
  const t = 1.0 / (1.0 + p * x);
  const y = 1.0 - (((((a5 * t + a4) * t) + a3) * t + a2) * t + a1) * t * Math.exp(-x * x);
  return 0.5 * (1 + sign * y);
};

// ============================================================================
// CORRELATION MATRIX
// ============================================================================

/**
 * Generate correlation matrix for multiple variables
 *
 * @param {Object[]} data - Array of data objects
 * @param {string[]} columns - Column names to include in matrix
 * @param {string} method - 'pearson', 'spearman', or 'kendall'
 * @returns {Object} Correlation matrix with p-values
 */
export const correlationMatrix = (data, columns, method = 'pearson') => {
  const correlationFn = method === 'spearman' ? spearmanCorrelation :
    method === 'kendall' ? kendallTau : pearsonCorrelation;

  const matrix = {};
  const pValues = {};
  const significant = {};

  columns.forEach(col1 => {
    matrix[col1] = {};
    pValues[col1] = {};
    significant[col1] = {};

    columns.forEach(col2 => {
      if (col1 === col2) {
        matrix[col1][col2] = 1;
        pValues[col1][col2] = 0;
        significant[col1][col2] = true;
      } else if (matrix[col2] && matrix[col2][col1] !== undefined) {
        // Use already calculated value (matrix is symmetric)
        matrix[col1][col2] = matrix[col2][col1];
        pValues[col1][col2] = pValues[col2][col1];
        significant[col1][col2] = significant[col2][col1];
      } else {
        const xValues = data.map(d => d[col1]);
        const yValues = data.map(d => d[col2]);
        const result = correlationFn(xValues, yValues);

        if (result.error) {
          matrix[col1][col2] = null;
          pValues[col1][col2] = null;
          significant[col1][col2] = false;
        } else {
          const r = result.r || result.rho || result.tau;
          matrix[col1][col2] = r;
          pValues[col1][col2] = result.pValue;
          significant[col1][col2] = result.significant;
        }
      }
    });
  });

  // Find strongest correlations
  const strongCorrelations = [];
  columns.forEach((col1, i) => {
    columns.forEach((col2, j) => {
      if (i < j && matrix[col1][col2] !== null) {
        strongCorrelations.push({
          var1: col1,
          var2: col2,
          r: matrix[col1][col2],
          pValue: pValues[col1][col2],
          significant: significant[col1][col2],
        });
      }
    });
  });

  strongCorrelations.sort((a, b) => Math.abs(b.r) - Math.abs(a.r));

  return {
    matrix,
    pValues,
    significant,
    method,
    columns,
    strongestCorrelations: strongCorrelations.slice(0, 10),
    significantCount: strongCorrelations.filter(c => c.significant).length,
    totalPairs: strongCorrelations.length,
  };
};

/**
 * Partial correlation - control for third variable
 *
 * Measures relationship between X and Y while controlling for Z.
 *
 * @param {number[]} x - First variable
 * @param {number[]} y - Second variable
 * @param {number[]} z - Control variable
 * @returns {Object} Partial correlation results
 */
export const partialCorrelation = (x, y, z) => {
  const rXY = pearsonCorrelation(x, y);
  const rXZ = pearsonCorrelation(x, z);
  const rYZ = pearsonCorrelation(y, z);

  if (rXY.error || rXZ.error || rYZ.error) {
    return { error: 'Could not calculate required correlations' };
  }

  // Partial correlation formula
  const numerator = rXY.r - (rXZ.r * rYZ.r);
  const denominator = Math.sqrt((1 - rXZ.r * rXZ.r) * (1 - rYZ.r * rYZ.r));

  if (denominator === 0) {
    return { error: 'Cannot compute partial correlation (denominator is zero)' };
  }

  const rPartial = numerator / denominator;

  // Significance testing
  const n = Math.min(x.filter(v => !isNaN(v)).length, y.filter(v => !isNaN(v)).length, z.filter(v => !isNaN(v)).length);
  const df = n - 3;
  const t = rPartial * Math.sqrt(df / (1 - rPartial * rPartial));
  const pValue = 2 * (1 - tDistributionCDF(Math.abs(t), df));

  return {
    type: 'Partial Correlation',
    rPartial: round(rPartial, 3),
    originalR: rXY.r,
    controlVariable: 'z',
    changeInR: round(rPartial - rXY.r, 3),
    tStatistic: round(t, 3),
    df,
    pValue: round(pValue, 4),
    significant: pValue < 0.05,
    interpretation: Math.abs(rPartial - rXY.r) < 0.1
      ? 'The control variable has minimal effect on the relationship'
      : Math.abs(rPartial) < Math.abs(rXY.r) * 0.5
        ? 'The control variable substantially mediates/confounds the relationship'
        : 'The control variable partially explains the relationship',
  };
};

// ============================================================================
// CORRELATION WITH QUESTIONNAIRE DATA
// ============================================================================

/**
 * Correlate BCI metrics with questionnaire responses
 *
 * @param {Object[]} bciData - BCI session data
 * @param {Object} questionnaireData - Questionnaire responses { q1: 5, q2: 3, ... }
 * @param {string[]} bciMetrics - BCI metrics to correlate ['attention', 'meditation', ...]
 * @returns {Object} Correlation results between each BCI metric and each questionnaire item
 */
export const correlateBCIWithQuestionnaire = (bciData, questionnaireData, bciMetrics) => {
  if (!bciData || bciData.length === 0 || !questionnaireData) {
    return { error: 'Missing data for correlation analysis' };
  }

  const results = {};

  // For each questionnaire item, correlate with BCI metric summary statistics
  Object.entries(questionnaireData).forEach(([question, response]) => {
    results[question] = {};

    bciMetrics.forEach(metric => {
      const values = bciData.map(d => d[metric]).filter(v => !isNaN(v));
      if (values.length === 0) return;

      // Use mean BCI value for correlation with questionnaire response
      const mean = values.reduce((a, b) => a + b, 0) / values.length;

      // For a proper correlation, we'd need multiple participants
      // Here we store the relationship for aggregation across sessions
      results[question][metric] = {
        bciMean: round(mean, 2),
        questionnaireResponse: response,
      };
    });
  });

  return {
    results,
    note: 'For proper correlation analysis, aggregate data across multiple participants/sessions',
  };
};

/**
 * Multi-session correlation analysis
 *
 * Correlates BCI summary metrics with questionnaire responses across sessions.
 *
 * @param {Object[]} sessions - Array of { bciSummary: { attention: mean, ... }, questionnaire: { q1: val, ... } }
 * @param {string} bciMetric - BCI metric to analyze
 * @param {string} questionnaireItem - Questionnaire item to correlate with
 * @returns {Object} Correlation analysis
 */
export const multiSessionCorrelation = (sessions, bciMetric, questionnaireItem) => {
  const bciValues = [];
  const questionnaireValues = [];

  sessions.forEach(session => {
    if (session.bciSummary && session.bciSummary[bciMetric] !== undefined &&
        session.questionnaire && session.questionnaire[questionnaireItem] !== undefined) {
      bciValues.push(session.bciSummary[bciMetric]);
      questionnaireValues.push(session.questionnaire[questionnaireItem]);
    }
  });

  if (bciValues.length < 3) {
    return { error: 'Insufficient sessions for correlation (minimum 3 required)' };
  }

  return {
    pearson: pearsonCorrelation(bciValues, questionnaireValues),
    spearman: spearmanCorrelation(bciValues, questionnaireValues),
    n: bciValues.length,
    recommendation: bciValues.length < 20 ? 'spearman' : 'pearson',
  };
};
