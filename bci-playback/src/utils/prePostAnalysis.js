/**
 * Pre-Post Comparison Analysis for BCI Research
 *
 * This module provides statistical methods for comparing measurements
 * before and after interventions, commonly needed in VR/BCI research.
 */

import { round, tDistributionCDF, normalCDF, erf } from './statistics';

// ============================================================================
// EFFECT SIZE CALCULATIONS
// ============================================================================

/**
 * Cohen's d effect size calculation
 *
 * Cohen's d measures the standardized difference between two means.
 * It's essential for understanding the practical significance of findings.
 *
 * Formula: d = (M2 - M1) / SDpooled
 *
 * Interpretation (Cohen, 1988):
 *   |d| < 0.2  = negligible
 *   |d| < 0.5  = small
 *   |d| < 0.8  = medium
 *   |d| >= 0.8 = large
 *
 * @param {number[]} pre - Pre-intervention data
 * @param {number[]} post - Post-intervention data
 * @returns {Object} Effect size analysis with confidence intervals
 */
export const calculateCohensD = (pre, post) => {
  const preCleaned = pre.filter(v => v !== null && !isNaN(v));
  const postCleaned = post.filter(v => v !== null && !isNaN(v));

  const n1 = preCleaned.length;
  const n2 = postCleaned.length;

  if (n1 < 2 || n2 < 2) {
    return { error: 'Insufficient data for effect size calculation' };
  }

  const mean1 = preCleaned.reduce((a, b) => a + b, 0) / n1;
  const mean2 = postCleaned.reduce((a, b) => a + b, 0) / n2;

  const var1 = preCleaned.reduce((sum, v) => sum + Math.pow(v - mean1, 2), 0) / (n1 - 1);
  const var2 = postCleaned.reduce((sum, v) => sum + Math.pow(v - mean2, 2), 0) / (n2 - 1);

  // Pooled standard deviation (for independent samples)
  const sdPooled = Math.sqrt(((n1 - 1) * var1 + (n2 - 1) * var2) / (n1 + n2 - 2));

  if (sdPooled === 0) {
    return { error: 'Zero variance - cannot calculate effect size' };
  }

  const d = (mean2 - mean1) / sdPooled;

  // 95% CI for Cohen's d (using non-central t approximation)
  const se = Math.sqrt((n1 + n2) / (n1 * n2) + (d * d) / (2 * (n1 + n2)));
  const ci95Lower = d - 1.96 * se;
  const ci95Upper = d + 1.96 * se;

  const magnitude = interpretCohensD(d);

  return {
    d: round(d, 3),
    magnitude,
    direction: d > 0 ? 'increase' : d < 0 ? 'decrease' : 'no change',
    ci95: { lower: round(ci95Lower, 3), upper: round(ci95Upper, 3) },
    preMean: round(mean1, 2),
    postMean: round(mean2, 2),
    preSD: round(Math.sqrt(var1), 2),
    postSD: round(Math.sqrt(var2), 2),
    change: round(mean2 - mean1, 2),
    changePercent: mean1 !== 0 ? round(((mean2 - mean1) / Math.abs(mean1)) * 100, 1) : null,
    n: { pre: n1, post: n2 },
  };
};

/**
 * Interpret Cohen's d magnitude
 */
const interpretCohensD = (d) => {
  const absD = Math.abs(d);
  if (absD < 0.2) return { level: 'negligible', color: 'default', description: 'Very small practical effect' };
  if (absD < 0.5) return { level: 'small', color: 'info', description: 'Small practical effect' };
  if (absD < 0.8) return { level: 'medium', color: 'warning', description: 'Moderate practical effect' };
  return { level: 'large', color: 'success', description: 'Large practical effect' };
};

/**
 * Hedges' g - bias-corrected effect size for small samples
 *
 * Hedges' g applies a correction factor to Cohen's d for small sample sizes.
 *
 * @param {number[]} pre - Pre-intervention data
 * @param {number[]} post - Post-intervention data
 * @returns {Object} Hedges' g with correction factor
 */
export const calculateHedgesG = (pre, post) => {
  const cohensResult = calculateCohensD(pre, post);
  if (cohensResult.error) return cohensResult;

  const n1 = pre.filter(v => !isNaN(v)).length;
  const n2 = post.filter(v => !isNaN(v)).length;

  // Correction factor for small samples
  const correctionFactor = 1 - (3 / (4 * (n1 + n2) - 9));
  const g = cohensResult.d * correctionFactor;

  return {
    ...cohensResult,
    g: round(g, 3),
    correctionFactor: round(correctionFactor, 4),
    isCorrected: true,
  };
};

/**
 * Glass's delta - when control group variance is preferred reference
 *
 * Uses only the pre-test (control) standard deviation as denominator.
 * Useful when post-intervention variance may be affected by the treatment.
 *
 * @param {number[]} pre - Pre-intervention data (used as reference SD)
 * @param {number[]} post - Post-intervention data
 * @returns {Object} Glass's delta effect size
 */
export const calculateGlassDelta = (pre, post) => {
  const preCleaned = pre.filter(v => !isNaN(v));
  const postCleaned = post.filter(v => !isNaN(v));

  const n1 = preCleaned.length;
  const n2 = postCleaned.length;

  const mean1 = preCleaned.reduce((a, b) => a + b, 0) / n1;
  const mean2 = postCleaned.reduce((a, b) => a + b, 0) / n2;
  const sd1 = Math.sqrt(preCleaned.reduce((sum, v) => sum + Math.pow(v - mean1, 2), 0) / (n1 - 1));

  if (sd1 === 0) {
    return { error: 'Zero variance in pre-test data' };
  }

  const delta = (mean2 - mean1) / sd1;

  return {
    delta: round(delta, 3),
    magnitude: interpretCohensD(delta), // Same interpretation scale
    preMean: round(mean1, 2),
    postMean: round(mean2, 2),
    referenceSD: round(sd1, 2),
  };
};

// ============================================================================
// HYPOTHESIS TESTING
// ============================================================================

/**
 * Paired t-test for pre-post comparison (same participants)
 *
 * Use when the same participants are measured before and after intervention.
 *
 * Assumptions:
 *   - Paired observations (same subjects)
 *   - Differences are approximately normally distributed
 *
 * @param {number[]} pre - Pre values (must match post length)
 * @param {number[]} post - Post values
 * @returns {Object} Test results with p-value and confidence interval
 */
export const pairedTTest = (pre, post) => {
  if (pre.length !== post.length) {
    return { error: 'Pre and post arrays must have equal length for paired test' };
  }

  // Calculate differences (only for valid pairs)
  const diffs = [];
  for (let i = 0; i < pre.length; i++) {
    if (!isNaN(pre[i]) && !isNaN(post[i])) {
      diffs.push(post[i] - pre[i]);
    }
  }

  const n = diffs.length;
  if (n < 3) {
    return { error: 'Insufficient paired observations (minimum 3 required)' };
  }

  const meanDiff = diffs.reduce((a, b) => a + b, 0) / n;
  const sdDiff = Math.sqrt(diffs.reduce((sum, d) => sum + Math.pow(d - meanDiff, 2), 0) / (n - 1));
  const seDiff = sdDiff / Math.sqrt(n);

  if (seDiff === 0) {
    return { error: 'Zero variance in differences' };
  }

  const tStatistic = meanDiff / seDiff;
  const df = n - 1;
  const pValue = 2 * (1 - tDistributionCDF(Math.abs(tStatistic), df));

  // Critical t value for 95% CI (approximation)
  const tCritical = df > 30 ? 1.96 : getTCriticalValue(df);

  return {
    testType: 'Paired t-test',
    tStatistic: round(tStatistic, 3),
    df,
    pValue: round(pValue, 4),
    significant: pValue < 0.05,
    significanceLevel: pValue < 0.001 ? '***' : pValue < 0.01 ? '**' : pValue < 0.05 ? '*' : 'ns',
    meanDifference: round(meanDiff, 2),
    sdDifference: round(sdDiff, 2),
    seDifference: round(seDiff, 3),
    ci95: {
      lower: round(meanDiff - tCritical * seDiff, 2),
      upper: round(meanDiff + tCritical * seDiff, 2),
    },
    n,
    interpretation: generateTTestInterpretation(pValue, meanDiff, tStatistic),
  };
};

/**
 * Get t-critical value for given degrees of freedom
 */
const getTCriticalValue = (df) => {
  const tTable = {
    1: 12.706, 2: 4.303, 3: 3.182, 4: 2.776, 5: 2.571,
    6: 2.447, 7: 2.365, 8: 2.306, 9: 2.262, 10: 2.228,
    15: 2.131, 20: 2.086, 25: 2.060, 30: 2.042,
  };

  if (tTable[df]) return tTable[df];

  // Linear interpolation
  const keys = Object.keys(tTable).map(Number).sort((a, b) => a - b);
  for (let i = 0; i < keys.length - 1; i++) {
    if (df > keys[i] && df < keys[i + 1]) {
      const ratio = (df - keys[i]) / (keys[i + 1] - keys[i]);
      return tTable[keys[i]] + ratio * (tTable[keys[i + 1]] - tTable[keys[i]]);
    }
  }

  return 1.96;
};

/**
 * Generate interpretation text for t-test results
 */
const generateTTestInterpretation = (pValue, meanDiff, tStatistic) => {
  const direction = meanDiff > 0 ? 'increased' : meanDiff < 0 ? 'decreased' : 'unchanged';
  const magnitude = Math.abs(meanDiff);

  if (pValue < 0.001) {
    return `There was a highly significant ${direction === 'unchanged' ? 'difference' : direction} of ${magnitude.toFixed(1)} units (t=${tStatistic.toFixed(2)}, p<0.001).`;
  } else if (pValue < 0.01) {
    return `There was a significant ${direction === 'unchanged' ? 'difference' : direction} of ${magnitude.toFixed(1)} units (t=${tStatistic.toFixed(2)}, p<0.01).`;
  } else if (pValue < 0.05) {
    return `There was a significant ${direction === 'unchanged' ? 'difference' : direction} of ${magnitude.toFixed(1)} units (t=${tStatistic.toFixed(2)}, p<0.05).`;
  } else {
    return `There was no statistically significant change (${direction} by ${magnitude.toFixed(1)} units, t=${tStatistic.toFixed(2)}, p=${pValue.toFixed(3)}).`;
  }
};

/**
 * Independent samples t-test (different participants)
 *
 * Use when comparing two different groups.
 *
 * @param {number[]} group1 - First group data
 * @param {number[]} group2 - Second group data
 * @param {boolean} equalVariance - Assume equal variances (default: true for Student's t)
 * @returns {Object} Test results
 */
export const independentTTest = (group1, group2, equalVariance = true) => {
  const g1 = group1.filter(v => !isNaN(v));
  const g2 = group2.filter(v => !isNaN(v));

  const n1 = g1.length;
  const n2 = g2.length;

  if (n1 < 2 || n2 < 2) {
    return { error: 'Each group must have at least 2 observations' };
  }

  const mean1 = g1.reduce((a, b) => a + b, 0) / n1;
  const mean2 = g2.reduce((a, b) => a + b, 0) / n2;

  const var1 = g1.reduce((sum, v) => sum + Math.pow(v - mean1, 2), 0) / (n1 - 1);
  const var2 = g2.reduce((sum, v) => sum + Math.pow(v - mean2, 2), 0) / (n2 - 1);

  let tStatistic, df, se;

  if (equalVariance) {
    // Student's t-test (equal variances assumed)
    const pooledVar = ((n1 - 1) * var1 + (n2 - 1) * var2) / (n1 + n2 - 2);
    se = Math.sqrt(pooledVar * (1 / n1 + 1 / n2));
    df = n1 + n2 - 2;
    tStatistic = (mean1 - mean2) / se;
  } else {
    // Welch's t-test (unequal variances)
    se = Math.sqrt(var1 / n1 + var2 / n2);
    // Welch-Satterthwaite degrees of freedom
    const num = Math.pow(var1 / n1 + var2 / n2, 2);
    const denom = Math.pow(var1 / n1, 2) / (n1 - 1) + Math.pow(var2 / n2, 2) / (n2 - 1);
    df = num / denom;
    tStatistic = (mean1 - mean2) / se;
  }

  const pValue = 2 * (1 - tDistributionCDF(Math.abs(tStatistic), df));

  return {
    testType: equalVariance ? "Student's t-test" : "Welch's t-test",
    tStatistic: round(tStatistic, 3),
    df: round(df, 1),
    pValue: round(pValue, 4),
    significant: pValue < 0.05,
    meanDifference: round(mean1 - mean2, 2),
    group1: { mean: round(mean1, 2), sd: round(Math.sqrt(var1), 2), n: n1 },
    group2: { mean: round(mean2, 2), sd: round(Math.sqrt(var2), 2), n: n2 },
  };
};

/**
 * Wilcoxon Signed-Rank Test (non-parametric alternative to paired t-test)
 *
 * Use when the differences are not normally distributed.
 *
 * @param {number[]} pre - Pre values
 * @param {number[]} post - Post values
 * @returns {Object} Test results with z-score approximation for large samples
 */
export const wilcoxonSignedRankTest = (pre, post) => {
  if (pre.length !== post.length) {
    return { error: 'Arrays must have equal length' };
  }

  // Calculate differences and remove zeros
  const diffs = [];
  for (let i = 0; i < pre.length; i++) {
    if (!isNaN(pre[i]) && !isNaN(post[i]) && post[i] !== pre[i]) {
      diffs.push({ diff: post[i] - pre[i], index: i });
    }
  }

  if (diffs.length < 5) {
    return { error: 'Too few non-zero differences for Wilcoxon test (need at least 5)' };
  }

  // Rank absolute differences
  const ranked = diffs
    .map(d => ({ ...d, absDiff: Math.abs(d.diff) }))
    .sort((a, b) => a.absDiff - b.absDiff);

  // Assign ranks (handling ties by averaging)
  let currentRank = 1;
  for (let i = 0; i < ranked.length; i++) {
    let j = i;
    // Find all tied values
    while (j < ranked.length - 1 && ranked[j + 1].absDiff === ranked[j].absDiff) {
      j++;
    }
    // Assign average rank to tied values
    const avgRank = (currentRank + currentRank + (j - i)) / 2;
    for (let k = i; k <= j; k++) {
      ranked[k].rank = avgRank;
    }
    currentRank += (j - i + 1);
    i = j;
  }

  // Sum of positive and negative ranks
  const wPlus = ranked.filter(d => d.diff > 0).reduce((sum, d) => sum + d.rank, 0);
  const wMinus = ranked.filter(d => d.diff < 0).reduce((sum, d) => sum + d.rank, 0);
  const w = Math.min(wPlus, wMinus);

  // Normal approximation for n > 10
  const nRanked = ranked.length;
  const expectedW = nRanked * (nRanked + 1) / 4;

  // Correction for ties
  const tieGroups = {};
  ranked.forEach(d => {
    tieGroups[d.rank] = (tieGroups[d.rank] || 0) + 1;
  });
  const tieCorrection = Object.values(tieGroups)
    .filter(t => t > 1)
    .reduce((sum, t) => sum + (t * t * t - t) / 48, 0);

  const sdW = Math.sqrt((nRanked * (nRanked + 1) * (2 * nRanked + 1) / 24) - tieCorrection);
  const zScore = (w - expectedW) / sdW;
  const pValue = 2 * (1 - normalCDF(Math.abs(zScore)));

  // Effect size r = z / sqrt(n)
  const effectSize = Math.abs(zScore) / Math.sqrt(nRanked);

  return {
    testType: 'Wilcoxon Signed-Rank Test',
    wStatistic: w,
    wPlus,
    wMinus,
    zScore: round(zScore, 3),
    pValue: round(pValue, 4),
    significant: pValue < 0.05,
    significanceLevel: pValue < 0.001 ? '***' : pValue < 0.01 ? '**' : pValue < 0.05 ? '*' : 'ns',
    effectSize: round(effectSize, 3),
    effectInterpretation: effectSize < 0.1 ? 'negligible' : effectSize < 0.3 ? 'small' : effectSize < 0.5 ? 'medium' : 'large',
    n: nRanked,
    zeroDifferences: pre.length - nRanked,
    interpretation: `The Wilcoxon test ${pValue < 0.05 ? 'indicates a significant' : 'does not indicate a significant'} difference between pre and post measurements (W=${w}, z=${zScore.toFixed(2)}, p=${pValue.toFixed(4)}, r=${effectSize.toFixed(2)}).`,
  };
};

/**
 * Mann-Whitney U Test (non-parametric alternative to independent t-test)
 *
 * Use when comparing two independent groups with non-normal distributions.
 *
 * @param {number[]} group1 - First group data
 * @param {number[]} group2 - Second group data
 * @returns {Object} Test results
 */
export const mannWhitneyUTest = (group1, group2) => {
  const g1 = group1.filter(v => !isNaN(v));
  const g2 = group2.filter(v => !isNaN(v));

  const n1 = g1.length;
  const n2 = g2.length;

  if (n1 < 3 || n2 < 3) {
    return { error: 'Each group must have at least 3 observations' };
  }

  // Combine and rank all values
  const combined = [
    ...g1.map(v => ({ value: v, group: 1 })),
    ...g2.map(v => ({ value: v, group: 2 })),
  ].sort((a, b) => a.value - b.value);

  // Assign ranks
  for (let i = 0; i < combined.length; i++) {
    let j = i;
    while (j < combined.length - 1 && combined[j + 1].value === combined[j].value) {
      j++;
    }
    const avgRank = (i + j + 2) / 2; // +1 for 1-based ranks, +1 for both i and j
    for (let k = i; k <= j; k++) {
      combined[k].rank = avgRank;
    }
    i = j;
  }

  // Calculate U statistics
  const r1 = combined.filter(c => c.group === 1).reduce((sum, c) => sum + c.rank, 0);
  const r2 = combined.filter(c => c.group === 2).reduce((sum, c) => sum + c.rank, 0);

  const u1 = n1 * n2 + (n1 * (n1 + 1)) / 2 - r1;
  const u2 = n1 * n2 + (n2 * (n2 + 1)) / 2 - r2;
  const u = Math.min(u1, u2);

  // Normal approximation
  const expectedU = (n1 * n2) / 2;
  const sdU = Math.sqrt((n1 * n2 * (n1 + n2 + 1)) / 12);
  const zScore = (u - expectedU) / sdU;
  const pValue = 2 * (1 - normalCDF(Math.abs(zScore)));

  // Effect size
  const effectSize = Math.abs(zScore) / Math.sqrt(n1 + n2);

  return {
    testType: 'Mann-Whitney U Test',
    uStatistic: u,
    u1,
    u2,
    zScore: round(zScore, 3),
    pValue: round(pValue, 4),
    significant: pValue < 0.05,
    effectSize: round(effectSize, 3),
    group1: { n: n1, meanRank: round(r1 / n1, 2) },
    group2: { n: n2, meanRank: round(r2 / n2, 2) },
  };
};

// ============================================================================
// COMPREHENSIVE PRE-POST ANALYSIS
// ============================================================================

/**
 * Comprehensive pre-post analysis combining all relevant tests
 *
 * @param {number[]} pre - Pre-intervention data
 * @param {number[]} post - Post-intervention data
 * @param {boolean} paired - Whether data is paired (same participants)
 * @returns {Object} Complete analysis with recommendations
 */
export const comprehensivePrePostAnalysis = (pre, post, paired = true) => {
  const result = {
    effectSize: calculateCohensD(pre, post),
    hedgesG: calculateHedgesG(pre, post),
  };

  if (paired) {
    result.parametric = pairedTTest(pre, post);
    result.nonParametric = wilcoxonSignedRankTest(pre, post);
  } else {
    result.parametric = independentTTest(pre, post);
    result.nonParametric = mannWhitneyUTest(pre, post);
  }

  // Recommendation based on normality
  const parametricPValue = result.parametric.pValue;
  const nonParametricPValue = result.nonParametric.pValue;

  // If results agree, recommend based on sample size
  const n = Math.min(
    pre.filter(v => !isNaN(v)).length,
    post.filter(v => !isNaN(v)).length
  );

  result.recommendation = n < 30
    ? {
      test: 'non-parametric',
      reason: 'Sample size is small (n<30), non-parametric tests are more robust',
      pValue: nonParametricPValue,
    }
    : {
      test: 'parametric',
      reason: 'Sample size is adequate for parametric assumptions',
      pValue: parametricPValue,
    };

  // Summary
  result.summary = {
    preMean: result.effectSize.preMean,
    postMean: result.effectSize.postMean,
    change: result.effectSize.change,
    changePercent: result.effectSize.changePercent,
    effectSize: result.effectSize.d,
    effectMagnitude: result.effectSize.magnitude?.level,
    pValue: result.recommendation.pValue,
    significant: result.recommendation.pValue < 0.05,
  };

  return result;
};
