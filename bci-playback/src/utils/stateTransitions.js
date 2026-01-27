/**
 * Cognitive State Detection and Transition Analysis
 *
 * This module provides algorithms for classifying cognitive states
 * from BCI data and detecting transitions between states.
 */

import { BCI_COLUMNS } from '../constants/brainwaves';
import { round } from './statistics';

// ============================================================================
// STATE DEFINITIONS
// ============================================================================

/**
 * Cognitive state categories based on attention/meditation combinations
 */
export const CognitiveStates = {
  FLOW: 'flow',           // High attention + moderate meditation (optimal performance)
  FOCUSED: 'focused',     // High attention + low meditation (concentrated effort)
  RELAXED: 'relaxed',     // Low attention + high meditation (calm awareness)
  MEDITATIVE: 'meditative', // Very low attention + very high meditation (deep relaxation)
  DISTRACTED: 'distracted', // Low attention + low meditation (unfocused)
  HYPERFOCUS: 'hyperfocus', // Very high attention (potentially unsustainable)
  ALERT: 'alert',         // Moderate attention + low meditation (ready state)
  DROWSY: 'drowsy',       // Very low attention + moderate meditation (fatigue)
};

/**
 * State colors for visualization
 */
export const StateColors = {
  [CognitiveStates.FLOW]: '#4CAF50',       // Green - optimal
  [CognitiveStates.FOCUSED]: '#2196F3',    // Blue - productive
  [CognitiveStates.RELAXED]: '#9C27B0',    // Purple - calm
  [CognitiveStates.MEDITATIVE]: '#673AB7', // Deep purple - deep relaxation
  [CognitiveStates.DISTRACTED]: '#FF9800', // Orange - warning
  [CognitiveStates.HYPERFOCUS]: '#F44336', // Red - potentially stressful
  [CognitiveStates.ALERT]: '#03A9F4',      // Light blue - ready
  [CognitiveStates.DROWSY]: '#795548',     // Brown - fatigue
};

/**
 * State descriptions for UI display
 */
export const StateDescriptions = {
  [CognitiveStates.FLOW]: 'Optimal state for peak performance and creativity',
  [CognitiveStates.FOCUSED]: 'Concentrated attention, task-oriented',
  [CognitiveStates.RELAXED]: 'Calm and aware, good for learning',
  [CognitiveStates.MEDITATIVE]: 'Deep relaxation, restorative state',
  [CognitiveStates.DISTRACTED]: 'Attention wandering, unfocused',
  [CognitiveStates.HYPERFOCUS]: 'Intense focus, may be unsustainable',
  [CognitiveStates.ALERT]: 'Ready and responsive state',
  [CognitiveStates.DROWSY]: 'Signs of fatigue or sleepiness',
};

// ============================================================================
// STATE CLASSIFICATION
// ============================================================================

/**
 * Classify cognitive state from single data point
 *
 * Uses attention and meditation values to determine current cognitive state.
 * Thresholds are based on typical BCI headset scales (0-100).
 *
 * @param {Object} dataPoint - Single BCI reading with Attention and Meditation
 * @returns {string} Cognitive state classification
 */
export const classifyCognitiveState = (dataPoint) => {
  const attention = dataPoint[BCI_COLUMNS.ATTENTION] || dataPoint.Attention || 0;
  const meditation = dataPoint[BCI_COLUMNS.MEDITATION] || dataPoint.Meditation || 0;

  // Flow state: balanced high attention with moderate relaxation
  // This is the "zone" - optimal for performance
  if (attention >= 60 && attention <= 85 && meditation >= 40 && meditation <= 70) {
    return CognitiveStates.FLOW;
  }

  // Hyperfocus: very high attention (often unsustainable, potentially stressful)
  if (attention >= 85) {
    return CognitiveStates.HYPERFOCUS;
  }

  // Focused: high attention without corresponding meditation
  if (attention >= 60 && meditation < 40) {
    return CognitiveStates.FOCUSED;
  }

  // Meditative: deep relaxation with low active attention
  if (meditation >= 70 && attention < 40) {
    return CognitiveStates.MEDITATIVE;
  }

  // Relaxed: moderate-high meditation with lower attention
  if (meditation >= 50 && attention >= 30 && attention < 60) {
    return CognitiveStates.RELAXED;
  }

  // Alert: moderate attention, ready state
  if (attention >= 40 && attention < 60 && meditation < 50) {
    return CognitiveStates.ALERT;
  }

  // Drowsy: low attention with moderate meditation
  if (attention < 30 && meditation >= 30 && meditation < 70) {
    return CognitiveStates.DROWSY;
  }

  // Distracted: neither focused nor relaxed
  return CognitiveStates.DISTRACTED;
};

/**
 * Alternative state classification using brainwave indices
 *
 * Uses engagement, cognitive load, and relaxation indices for classification.
 * More nuanced but requires brainwave band data.
 *
 * @param {Object} dataPoint - BCI reading with brainwave bands
 * @param {Object} indices - Pre-calculated indices (engagement, cognitiveLoad, relaxation)
 * @returns {string} Cognitive state
 */
export const classifyStateFromIndices = (dataPoint, indices) => {
  const { engagement, cognitiveLoad, relaxation, drowsiness } = indices;

  // High drowsiness overrides other states
  if (drowsiness > 2.5) {
    return CognitiveStates.DROWSY;
  }

  // Flow: high engagement, moderate cognitive load
  if (engagement > 1.2 && cognitiveLoad > 0.8 && cognitiveLoad < 1.5 && relaxation < 1.0) {
    return CognitiveStates.FLOW;
  }

  // Hyperfocus: very high engagement
  if (engagement > 2.0) {
    return CognitiveStates.HYPERFOCUS;
  }

  // Focused: high engagement, lower relaxation
  if (engagement > 1.0 && relaxation < 0.5) {
    return CognitiveStates.FOCUSED;
  }

  // Meditative: very high relaxation
  if (relaxation > 1.5) {
    return CognitiveStates.MEDITATIVE;
  }

  // Relaxed: moderate-high relaxation
  if (relaxation > 0.8) {
    return CognitiveStates.RELAXED;
  }

  // Alert: moderate everything
  if (engagement > 0.5 && engagement < 1.0) {
    return CognitiveStates.ALERT;
  }

  // Default to distracted
  return CognitiveStates.DISTRACTED;
};

// ============================================================================
// TRANSITION ANALYSIS
// ============================================================================

/**
 * Detect state transitions throughout a session
 *
 * @param {Object[]} data - Array of BCI readings
 * @returns {Object} Comprehensive state transition analysis
 */
export const analyzeStateTransitions = (data) => {
  if (!data || data.length < 2) {
    return { error: 'Insufficient data for state analysis' };
  }

  // Classify each time point
  const states = data.map(classifyCognitiveState);

  // Detect transitions
  const transitions = [];
  for (let i = 1; i < states.length; i++) {
    if (states[i] !== states[i - 1]) {
      transitions.push({
        index: i,
        time: data[i].time || i,
        timestamp: data[i][BCI_COLUMNS.TIMESTAMP] || data[i].Timestamp,
        from: states[i - 1],
        to: states[i],
        fromColor: StateColors[states[i - 1]],
        toColor: StateColors[states[i]],
      });
    }
  }

  // Calculate state durations
  const stateDurations = {};
  Object.values(CognitiveStates).forEach(state => {
    stateDurations[state] = 0;
  });

  states.forEach(state => {
    stateDurations[state]++;
  });

  // Calculate state percentages
  const total = data.length;
  const statePercentages = {};
  Object.entries(stateDurations).forEach(([state, duration]) => {
    statePercentages[state] = round((duration / total) * 100, 1);
  });

  // Find dominant state
  const dominantState = Object.entries(stateDurations)
    .sort((a, b) => b[1] - a[1])[0][0];

  // Analyze flow state episodes
  const flowEpisodes = findStateEpisodes(states, data, CognitiveStates.FLOW);

  // Analyze focus episodes
  const focusEpisodes = findStateEpisodes(states, data, CognitiveStates.FOCUSED);

  // Analyze distraction episodes
  const distractionEpisodes = findStateEpisodes(states, data, CognitiveStates.DISTRACTED);

  // Calculate transition matrix
  const transitionMatrix = calculateTransitionMatrix(states);

  // Transitions per minute (assuming ~1 sample/second)
  const durationMinutes = total / 60;
  const transitionsPerMinute = round(transitions.length / durationMinutes, 2);

  // Calculate stability score
  const stabilityScore = calculateStateStability(states, transitions, total);

  return {
    states,
    transitions,
    transitionCount: transitions.length,
    transitionsPerMinute,
    stateDurations,
    statePercentages,
    dominantState,
    dominantStateDescription: StateDescriptions[dominantState],
    flowEpisodes,
    totalFlowTime: flowEpisodes.reduce((sum, ep) => sum + ep.duration, 0),
    longestFlowDuration: flowEpisodes.length > 0 ? Math.max(...flowEpisodes.map(ep => ep.duration)) : 0,
    focusEpisodes,
    distractionEpisodes,
    transitionMatrix,
    stabilityScore,
    totalDataPoints: total,
  };
};

/**
 * Find episodes of a specific state
 */
const findStateEpisodes = (states, data, targetState, minDuration = 5) => {
  const episodes = [];
  let currentEpisode = null;

  states.forEach((state, i) => {
    if (state === targetState && !currentEpisode) {
      // Start new episode
      currentEpisode = {
        startIndex: i,
        startTime: data[i].time || i,
        values: [{ attention: data[i].Attention, meditation: data[i].Meditation }],
      };
    } else if (state === targetState && currentEpisode) {
      // Continue episode
      currentEpisode.values.push({ attention: data[i].Attention, meditation: data[i].Meditation });
    } else if (state !== targetState && currentEpisode) {
      // End episode
      if (currentEpisode.values.length >= minDuration) {
        episodes.push(finalizeEpisode(currentEpisode, data, i - 1));
      }
      currentEpisode = null;
    }
  });

  // Handle episode extending to end
  if (currentEpisode && currentEpisode.values.length >= minDuration) {
    episodes.push(finalizeEpisode(currentEpisode, data, data.length - 1));
  }

  return episodes;
};

/**
 * Finalize episode with summary statistics
 */
const finalizeEpisode = (episode, data, endIndex) => {
  const duration = episode.values.length;
  const avgAttention = round(
    episode.values.reduce((sum, v) => sum + (v.attention || 0), 0) / duration, 1
  );
  const avgMeditation = round(
    episode.values.reduce((sum, v) => sum + (v.meditation || 0), 0) / duration, 1
  );

  return {
    startIndex: episode.startIndex,
    endIndex,
    startTime: episode.startTime,
    endTime: data[endIndex].time || endIndex,
    duration,
    avgAttention,
    avgMeditation,
    peakAttention: Math.max(...episode.values.map(v => v.attention || 0)),
    peakMeditation: Math.max(...episode.values.map(v => v.meditation || 0)),
  };
};

/**
 * Calculate state transition probability matrix
 */
const calculateTransitionMatrix = (states) => {
  const stateList = Object.values(CognitiveStates);
  const matrix = {};
  const counts = {};

  // Initialize
  stateList.forEach(from => {
    matrix[from] = {};
    counts[from] = 0;
    stateList.forEach(to => {
      matrix[from][to] = 0;
    });
  });

  // Count transitions
  for (let i = 0; i < states.length - 1; i++) {
    matrix[states[i]][states[i + 1]]++;
    counts[states[i]]++;
  }

  // Convert to probabilities
  const probabilities = {};
  stateList.forEach(from => {
    probabilities[from] = {};
    stateList.forEach(to => {
      probabilities[from][to] = counts[from] > 0
        ? round(matrix[from][to] / counts[from], 3)
        : 0;
    });
  });

  return {
    counts: matrix,
    probabilities,
    mostLikelyTransitions: findMostLikelyTransitions(probabilities),
  };
};

/**
 * Find most likely state transitions
 */
const findMostLikelyTransitions = (probabilities) => {
  const transitions = [];

  Object.entries(probabilities).forEach(([from, toStates]) => {
    Object.entries(toStates).forEach(([to, prob]) => {
      if (from !== to && prob > 0) {
        transitions.push({ from, to, probability: prob });
      }
    });
  });

  return transitions.sort((a, b) => b.probability - a.probability).slice(0, 10);
};

/**
 * Calculate state stability score (0-100)
 */
const calculateStateStability = (states, transitions, total) => {
  // Fewer transitions = more stable
  const transitionPenalty = Math.min(50, transitions.length * 2);

  // More time in productive states = higher stability
  const productiveStates = [CognitiveStates.FLOW, CognitiveStates.FOCUSED, CognitiveStates.RELAXED];
  const productiveTime = states.filter(s => productiveStates.includes(s)).length;
  const productiveBonus = (productiveTime / total) * 30;

  // Less distraction = higher stability
  const distractedTime = states.filter(s => s === CognitiveStates.DISTRACTED).length;
  const distractionPenalty = (distractedTime / total) * 20;

  const score = Math.max(0, Math.min(100,
    80 - transitionPenalty + productiveBonus - distractionPenalty
  ));

  return {
    score: round(score, 0),
    grade: score >= 80 ? 'Excellent' : score >= 60 ? 'Good' : score >= 40 ? 'Moderate' : 'Needs Improvement',
    components: {
      transitionPenalty: round(transitionPenalty, 1),
      productiveBonus: round(productiveBonus, 1),
      distractionPenalty: round(distractionPenalty, 1),
    },
  };
};

// ============================================================================
// STATE PATTERN ANALYSIS
// ============================================================================

/**
 * Detect recurring state patterns
 *
 * @param {string[]} states - Array of state classifications
 * @param {number} patternLength - Length of patterns to look for
 * @returns {Object[]} Detected patterns with frequency
 */
export const detectStatePatterns = (states, patternLength = 3) => {
  if (states.length < patternLength) {
    return [];
  }

  const patternCounts = {};

  for (let i = 0; i <= states.length - patternLength; i++) {
    const pattern = states.slice(i, i + patternLength).join(' -> ');
    patternCounts[pattern] = (patternCounts[pattern] || 0) + 1;
  }

  return Object.entries(patternCounts)
    .filter(([_, count]) => count >= 2)
    .sort((a, b) => b[1] - a[1])
    .slice(0, 10)
    .map(([pattern, count]) => ({
      pattern,
      count,
      percentage: round((count / (states.length - patternLength + 1)) * 100, 1),
    }));
};

/**
 * Analyze state entry/exit patterns
 *
 * @param {Object} transitionAnalysis - Output from analyzeStateTransitions
 * @param {string} targetState - State to analyze
 * @returns {Object} Entry and exit pattern analysis
 */
export const analyzeStateEntryExit = (transitionAnalysis, targetState) => {
  const { transitions } = transitionAnalysis;

  const entries = transitions.filter(t => t.to === targetState);
  const exits = transitions.filter(t => t.from === targetState);

  // Count entry sources
  const entrySources = {};
  entries.forEach(t => {
    entrySources[t.from] = (entrySources[t.from] || 0) + 1;
  });

  // Count exit destinations
  const exitDestinations = {};
  exits.forEach(t => {
    exitDestinations[t.to] = (exitDestinations[t.to] || 0) + 1;
  });

  return {
    targetState,
    totalEntries: entries.length,
    totalExits: exits.length,
    entrySources: Object.entries(entrySources)
      .sort((a, b) => b[1] - a[1])
      .map(([state, count]) => ({ state, count, percentage: round((count / entries.length) * 100, 1) })),
    exitDestinations: Object.entries(exitDestinations)
      .sort((a, b) => b[1] - a[1])
      .map(([state, count]) => ({ state, count, percentage: round((count / exits.length) * 100, 1) })),
    mostCommonEntry: Object.entries(entrySources).sort((a, b) => b[1] - a[1])[0]?.[0],
    mostCommonExit: Object.entries(exitDestinations).sort((a, b) => b[1] - a[1])[0]?.[0],
  };
};
