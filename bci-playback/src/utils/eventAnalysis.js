/**
 * Event-Related Analysis for BCI Research
 *
 * This module provides tools for analyzing BCI responses around
 * marked events, similar to Event-Related Potential (ERP) analysis.
 */

import { round } from './statistics';
import { BCI_COLUMNS } from '../constants/brainwaves';

// ============================================================================
// EVENT-RELATED ANALYSIS
// ============================================================================

/**
 * Event-Related Analysis (ERA) for BCI metrics
 *
 * Analyzes what happens to a BCI metric around marked events,
 * following principles similar to ERP analysis in neuroscience.
 *
 * @param {Object[]} data - Full BCI data array
 * @param {number[]} eventIndices - Indices where events occurred
 * @param {Object} options - Analysis options
 * @param {number} options.windowBefore - Samples before event (baseline)
 * @param {number} options.windowAfter - Samples after event
 * @param {string} options.metric - Which metric to analyze (default: 'Attention')
 * @returns {Object} Event-related analysis results
 */
export const eventRelatedAnalysis = (data, eventIndices, options = {}) => {
  const {
    windowBefore = 10,
    windowAfter = 30,
    metric = 'Attention',
  } = options;

  if (!data || data.length === 0) {
    return { error: 'No data provided' };
  }

  if (!eventIndices || eventIndices.length === 0) {
    return { error: 'No event indices provided' };
  }

  // Extract valid epochs
  const epochs = [];
  const validEventIndices = [];

  eventIndices.forEach(eventIndex => {
    if (eventIndex >= windowBefore && eventIndex + windowAfter < data.length) {
      const epoch = [];
      for (let i = -windowBefore; i <= windowAfter; i++) {
        const value = data[eventIndex + i][metric] || data[eventIndex + i][BCI_COLUMNS.ATTENTION];
        epoch.push(value);
      }
      // Only include epoch if all values are valid
      if (epoch.every(v => v !== null && !isNaN(v))) {
        epochs.push(epoch);
        validEventIndices.push(eventIndex);
      }
    }
  });

  if (epochs.length === 0) {
    return { error: 'No valid epochs found. Events may be too close to data boundaries.' };
  }

  const epochLength = windowBefore + windowAfter + 1;

  // Calculate grand average across all epochs
  const grandAverage = [];
  const standardErrors = [];
  const standardDeviations = [];

  for (let t = 0; t < epochLength; t++) {
    const values = epochs.map(ep => ep[t]);
    const mean = values.reduce((a, b) => a + b, 0) / values.length;
    const variance = values.reduce((sum, v) => sum + Math.pow(v - mean, 2), 0) / values.length;
    const sd = Math.sqrt(variance);
    const se = sd / Math.sqrt(values.length);

    grandAverage.push(mean);
    standardDeviations.push(sd);
    standardErrors.push(se);
  }

  // Baseline analysis (pre-event period)
  const baseline = grandAverage.slice(0, windowBefore);
  const baselineMean = baseline.reduce((a, b) => a + b, 0) / baseline.length;
  const baselineSD = Math.sqrt(
    baseline.reduce((sum, v) => sum + Math.pow(v - baselineMean, 2), 0) / baseline.length
  );

  // Post-event analysis
  const postEvent = grandAverage.slice(windowBefore + 1);
  const postEventMean = postEvent.reduce((a, b) => a + b, 0) / postEvent.length;
  const postEventSD = Math.sqrt(
    postEvent.reduce((sum, v) => sum + Math.pow(v - postEventMean, 2), 0) / postEvent.length
  );

  // Peak detection
  const peakValue = Math.max(...postEvent);
  const peakLatency = postEvent.indexOf(peakValue); // Samples after event
  const troughValue = Math.min(...postEvent);
  const troughLatency = postEvent.indexOf(troughValue);

  // Z-scored response (relative to baseline)
  const zScored = grandAverage.map(v =>
    baselineSD > 0 ? (v - baselineMean) / baselineSD : 0
  );

  // Statistical test: was there a significant change?
  const pooledSE = Math.sqrt(
    (baselineSD ** 2 / baseline.length) + (postEventSD ** 2 / postEvent.length)
  );
  const tStatistic = pooledSE > 0 ? (postEventMean - baselineMean) / pooledSE : 0;

  // Effect size (Cohen's d)
  const pooledSD = Math.sqrt((baselineSD ** 2 + postEventSD ** 2) / 2);
  const cohensD = pooledSD > 0 ? (postEventMean - baselineMean) / pooledSD : 0;

  // Time points (relative to event at 0)
  const timePoints = Array.from({ length: epochLength }, (_, i) => i - windowBefore);

  // 95% Confidence Intervals
  const ci95Upper = grandAverage.map((v, i) => v + 1.96 * standardErrors[i]);
  const ci95Lower = grandAverage.map((v, i) => v - 1.96 * standardErrors[i]);

  // Calculate response onset (first time Z > 2 after event)
  let responseOnset = null;
  for (let i = windowBefore + 1; i < zScored.length; i++) {
    if (Math.abs(zScored[i]) > 2) {
      responseOnset = i - windowBefore;
      break;
    }
  }

  return {
    metric,
    epochCount: epochs.length,
    validEventIndices,
    windowBefore,
    windowAfter,

    // Time series data
    timePoints,
    grandAverage: grandAverage.map(v => round(v, 2)),
    standardErrors: standardErrors.map(v => round(v, 3)),
    standardDeviations: standardDeviations.map(v => round(v, 2)),
    zScored: zScored.map(v => round(v, 3)),
    ci95Upper: ci95Upper.map(v => round(v, 2)),
    ci95Lower: ci95Lower.map(v => round(v, 2)),

    // Baseline summary
    baseline: {
      mean: round(baselineMean, 2),
      sd: round(baselineSD, 2),
      duration: windowBefore,
    },

    // Post-event summary
    postEvent: {
      mean: round(postEventMean, 2),
      sd: round(postEventSD, 2),
      peak: round(peakValue, 2),
      peakLatency, // samples after event
      trough: round(troughValue, 2),
      troughLatency,
      duration: windowAfter,
    },

    // Response characteristics
    response: {
      change: round(postEventMean - baselineMean, 2),
      changePercent: baselineMean !== 0 ? round(((postEventMean - baselineMean) / baselineMean) * 100, 1) : null,
      direction: postEventMean > baselineMean ? 'increase' : postEventMean < baselineMean ? 'decrease' : 'none',
      onset: responseOnset,
    },

    // Statistical results
    statistics: {
      tStatistic: round(tStatistic, 3),
      significant: Math.abs(tStatistic) > 2.0, // Approximate for large samples
      cohensD: round(cohensD, 3),
      effectMagnitude: Math.abs(cohensD) >= 0.8 ? 'large' :
                       Math.abs(cohensD) >= 0.5 ? 'medium' :
                       Math.abs(cohensD) >= 0.2 ? 'small' : 'negligible',
    },

    // For visualization
    plotData: {
      x: timePoints,
      y: grandAverage,
      yUpper: ci95Upper,
      yLower: ci95Lower,
      eventLine: 0, // x position of event marker
    },

    interpretation: generateERAInterpretation(
      postEventMean - baselineMean,
      Math.abs(tStatistic) > 2.0,
      cohensD,
      peakLatency,
      metric
    ),
  };
};

/**
 * Generate interpretation text for ERA results
 */
const generateERAInterpretation = (change, significant, cohensD, peakLatency, metric) => {
  const direction = change > 0 ? 'increased' : 'decreased';
  const magnitude = Math.abs(cohensD) >= 0.8 ? 'substantially' :
                    Math.abs(cohensD) >= 0.5 ? 'moderately' :
                    Math.abs(cohensD) >= 0.2 ? 'slightly' : 'minimally';

  if (!significant) {
    return `${metric} did not show a statistically significant response to the events. ` +
           `The observed change of ${Math.abs(change).toFixed(1)} units was within normal variation.`;
  }

  return `${metric} ${magnitude} ${direction} following events (change: ${change.toFixed(1)} units, d=${cohensD.toFixed(2)}). ` +
         `The peak response occurred at ${peakLatency} samples after event onset.`;
};

// ============================================================================
// AUTOMATIC EVENT DETECTION
// ============================================================================

/**
 * Automatically detect events based on metric changes
 *
 * Identifies moments where a BCI metric shows unusual activity
 * that could represent significant cognitive events.
 *
 * @param {Object[]} data - BCI data array
 * @param {Object} options - Detection options
 * @param {string} options.metric - Metric to analyze
 * @param {number} options.threshold - Z-score threshold for detection
 * @param {number} options.minInterval - Minimum samples between events
 * @returns {Object[]} Detected events with metadata
 */
export const autoDetectEvents = (data, options = {}) => {
  const {
    metric = 'Attention',
    threshold = 2,
    minInterval = 10,
  } = options;

  if (!data || data.length < 30) {
    return { error: 'Insufficient data for event detection (minimum 30 samples)' };
  }

  // Extract metric values
  const values = data.map(d => d[metric] || d[BCI_COLUMNS.ATTENTION]);
  const validValues = values.filter(v => v !== null && !isNaN(v));

  // Calculate statistics
  const mean = validValues.reduce((a, b) => a + b, 0) / validValues.length;
  const sd = Math.sqrt(validValues.reduce((sum, v) => sum + Math.pow(v - mean, 2), 0) / validValues.length);

  if (sd === 0) {
    return { events: [], message: 'No variance in data - cannot detect events' };
  }

  // Detect events
  const events = [];
  let lastEventIndex = -minInterval;
  let inEvent = false;

  values.forEach((v, i) => {
    if (v === null || isNaN(v)) return;

    const zScore = (v - mean) / sd;

    // Event detection with minimum interval enforcement
    if (Math.abs(zScore) > threshold && !inEvent && (i - lastEventIndex) >= minInterval) {
      events.push({
        index: i,
        time: data[i].time || i,
        timestamp: data[i][BCI_COLUMNS.TIMESTAMP] || data[i].Timestamp,
        value: round(v, 1),
        zScore: round(zScore, 2),
        type: zScore > 0 ? 'spike' : 'dip',
        magnitude: zScore > threshold * 1.5 ? 'strong' : 'moderate',
        context: {
          before5: i >= 5 ? round(values.slice(i - 5, i).reduce((a, b) => a + b, 0) / 5, 1) : null,
          after5: i < values.length - 5 ? round(values.slice(i + 1, i + 6).reduce((a, b) => a + b, 0) / 5, 1) : null,
        },
      });
      inEvent = true;
      lastEventIndex = i;
    } else if (Math.abs(zScore) < threshold / 2) {
      inEvent = false; // Reset to allow new event detection
    }
  });

  // Categorize events
  const spikes = events.filter(e => e.type === 'spike');
  const dips = events.filter(e => e.type === 'dip');

  return {
    events,
    summary: {
      totalEvents: events.length,
      spikes: spikes.length,
      dips: dips.length,
      strongEvents: events.filter(e => e.magnitude === 'strong').length,
      eventsPerMinute: round((events.length / data.length) * 60, 2),
    },
    thresholdUsed: threshold,
    metric,
    referenceStats: { mean: round(mean, 2), sd: round(sd, 2) },
  };
};

/**
 * Detect sustained state events
 *
 * Finds periods where a metric stays above/below a threshold
 * for a minimum duration.
 *
 * @param {Object[]} data - BCI data
 * @param {Object} options - Detection options
 * @returns {Object[]} Detected sustained events
 */
export const detectSustainedEvents = (data, options = {}) => {
  const {
    metric = 'Attention',
    highThreshold = 70,
    lowThreshold = 30,
    minDuration = 10, // Minimum samples for sustained event
  } = options;

  const events = [];
  let currentEvent = null;

  data.forEach((point, i) => {
    const value = point[metric] || point[BCI_COLUMNS.ATTENTION];
    if (value === null || isNaN(value)) return;

    const isHigh = value >= highThreshold;
    const isLow = value <= lowThreshold;
    const isNormal = !isHigh && !isLow;

    if ((isHigh || isLow) && !currentEvent) {
      // Start new event
      currentEvent = {
        type: isHigh ? 'high' : 'low',
        startIndex: i,
        startTime: point.time || i,
        values: [value],
      };
    } else if (currentEvent && ((currentEvent.type === 'high' && isHigh) || (currentEvent.type === 'low' && isLow))) {
      // Continue event
      currentEvent.values.push(value);
    } else if (currentEvent && (isNormal || (currentEvent.type === 'high' && isLow) || (currentEvent.type === 'low' && isHigh))) {
      // End event
      if (currentEvent.values.length >= minDuration) {
        events.push(finalizeEvent(currentEvent, data, i - 1));
      }
      // Check if new event starts
      if (isHigh || isLow) {
        currentEvent = {
          type: isHigh ? 'high' : 'low',
          startIndex: i,
          startTime: point.time || i,
          values: [value],
        };
      } else {
        currentEvent = null;
      }
    }
  });

  // Handle event at end of data
  if (currentEvent && currentEvent.values.length >= minDuration) {
    events.push(finalizeEvent(currentEvent, data, data.length - 1));
  }

  return {
    events,
    summary: {
      totalEvents: events.length,
      highEvents: events.filter(e => e.type === 'high').length,
      lowEvents: events.filter(e => e.type === 'low').length,
      totalHighDuration: events.filter(e => e.type === 'high').reduce((sum, e) => sum + e.duration, 0),
      totalLowDuration: events.filter(e => e.type === 'low').reduce((sum, e) => sum + e.duration, 0),
      longestHigh: Math.max(0, ...events.filter(e => e.type === 'high').map(e => e.duration)),
      longestLow: Math.max(0, ...events.filter(e => e.type === 'low').map(e => e.duration)),
    },
    thresholds: { high: highThreshold, low: lowThreshold },
    minDuration,
  };
};

/**
 * Finalize sustained event with statistics
 */
const finalizeEvent = (event, data, endIndex) => {
  const duration = event.values.length;
  const avgValue = event.values.reduce((a, b) => a + b, 0) / duration;
  const peakValue = event.type === 'high'
    ? Math.max(...event.values)
    : Math.min(...event.values);

  return {
    type: event.type,
    startIndex: event.startIndex,
    endIndex,
    startTime: event.startTime,
    endTime: data[endIndex].time || endIndex,
    duration,
    avgValue: round(avgValue, 1),
    peakValue: round(peakValue, 1),
    label: event.type === 'high' ? 'Sustained High' : 'Sustained Low',
  };
};

// ============================================================================
// EVENT COMPARISON ANALYSIS
// ============================================================================

/**
 * Compare event-related responses across different event types
 *
 * @param {Object[]} data - Full BCI data
 * @param {Object} eventGroups - { 'eventTypeA': [indices], 'eventTypeB': [indices] }
 * @param {Object} options - Analysis options
 * @returns {Object} Comparison of responses across event types
 */
export const compareEventResponses = (data, eventGroups, options = {}) => {
  const results = {};

  Object.entries(eventGroups).forEach(([eventType, indices]) => {
    results[eventType] = eventRelatedAnalysis(data, indices, options);
  });

  // Calculate comparison statistics
  const eventTypes = Object.keys(results);
  const comparisons = [];

  for (let i = 0; i < eventTypes.length; i++) {
    for (let j = i + 1; j < eventTypes.length; j++) {
      const typeA = eventTypes[i];
      const typeB = eventTypes[j];
      const resA = results[typeA];
      const resB = results[typeB];

      if (resA.error || resB.error) continue;

      const changeDiff = resA.response.change - resB.response.change;

      comparisons.push({
        comparison: `${typeA} vs ${typeB}`,
        differenceInChange: round(changeDiff, 2),
        typeAChange: resA.response.change,
        typeBChange: resB.response.change,
        typeAPeak: resA.postEvent.peak,
        typeBPeak: resB.postEvent.peak,
        peakLatencyDiff: resA.postEvent.peakLatency - resB.postEvent.peakLatency,
      });
    }
  }

  return {
    byEventType: results,
    comparisons,
    summary: {
      eventTypesAnalyzed: eventTypes.length,
      strongestResponse: eventTypes.reduce((best, type) => {
        if (results[type].error) return best;
        const change = Math.abs(results[type].response?.change || 0);
        return change > Math.abs(results[best]?.response?.change || 0) ? type : best;
      }, eventTypes[0]),
    },
  };
};

/**
 * Time-frequency event analysis
 *
 * Analyzes how different brainwave bands respond to events.
 *
 * @param {Object[]} data - BCI data with brainwave bands
 * @param {number[]} eventIndices - Event indices
 * @param {Object} options - Analysis options
 * @returns {Object} Band-wise event-related analysis
 */
export const bandEventAnalysis = (data, eventIndices, options = {}) => {
  const bands = [
    { name: 'Delta', column: BCI_COLUMNS.DELTA },
    { name: 'Theta', column: BCI_COLUMNS.THETA },
    { name: 'Low Alpha', column: BCI_COLUMNS.LOW_ALPHA },
    { name: 'High Alpha', column: BCI_COLUMNS.HIGH_ALPHA },
    { name: 'Low Beta', column: BCI_COLUMNS.LOW_BETA },
    { name: 'High Beta', column: BCI_COLUMNS.HIGH_BETA },
    { name: 'Low Gamma', column: BCI_COLUMNS.LOW_GAMMA },
    { name: 'Mid Gamma', column: BCI_COLUMNS.MIDDLE_GAMMA },
  ];

  const results = {};

  bands.forEach(band => {
    results[band.name] = eventRelatedAnalysis(data, eventIndices, {
      ...options,
      metric: band.column,
    });
  });

  // Find which band shows strongest response
  const bandResponses = Object.entries(results)
    .filter(([_, r]) => !r.error)
    .map(([name, r]) => ({
      band: name,
      change: r.response.change,
      absChange: Math.abs(r.response.change),
      significant: r.statistics.significant,
      effectSize: r.statistics.cohensD,
    }))
    .sort((a, b) => b.absChange - a.absChange);

  return {
    byBand: results,
    ranking: bandResponses,
    strongestResponse: bandResponses[0]?.band || null,
    significantBands: bandResponses.filter(b => b.significant).map(b => b.band),
  };
};
