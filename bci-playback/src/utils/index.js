/**
 * BCI Analytics Utilities Index
 *
 * Central export point for all analytics utilities.
 * Import from here for cleaner imports in components.
 *
 * @example
 * import { calculateDescriptiveStats, calculateCohensD, pearsonCorrelation } from '../utils';
 */

// Core Statistics
export {
  calculateDescriptiveStats,
  calculatePercentiles,
  detectOutliers,
  round,
  normalCDF,
  tDistributionCDF,
  erf,
} from './statistics';

// Time Series Analysis
export {
  simpleMovingAverage,
  exponentialMovingAverage,
  weightedMovingAverage,
  analyzeTrend,
  polynomialTrend,
  detectChangePoints,
  detectLocalChanges,
  segmentByLevel,
  getSegmentStatistics,
  calculateVariabilityMetrics,
} from './timeSeries';

// Pre-Post Analysis & Effect Sizes
export {
  calculateCohensD,
  calculateHedgesG,
  calculateGlassDelta,
  pairedTTest,
  independentTTest,
  wilcoxonSignedRankTest,
  mannWhitneyUTest,
  comprehensivePrePostAnalysis,
} from './prePostAnalysis';

// Correlation Analysis
export {
  pearsonCorrelation,
  spearmanCorrelation,
  kendallTau,
  correlationMatrix,
  partialCorrelation,
  correlateBCIWithQuestionnaire,
  multiSessionCorrelation,
} from './correlation';

// BCI-Specific Indices
export {
  calculateEngagementIndex,
  calculateCognitiveLoadIndex,
  calculateRelaxationIndex,
  calculateDrowsinessIndex,
  calculateStressIndex,
  calculateFocusQualityIndex,
  calculateAllIndices,
  calculateIndexStatistics,
  normalizeIndex,
  zScoreNormalize,
  interpretIndex,
  IndexInterpretation,
  calculateRelativeBandPower,
  analyzeBandDominance,
} from './bciIndices';

// State Transition Analysis
export {
  CognitiveStates,
  StateColors,
  StateDescriptions,
  classifyCognitiveState,
  classifyStateFromIndices,
  analyzeStateTransitions,
  detectStatePatterns,
  analyzeStateEntryExit,
} from './stateTransitions';

// Event Analysis
export {
  eventRelatedAnalysis,
  autoDetectEvents,
  detectSustainedEvents,
  compareEventResponses,
  bandEventAnalysis,
} from './eventAnalysis';

// Export Utilities
export {
  exportEnhancedDataCSV,
  generateStatisticsTable,
  exportAnalysisReport,
  exportComparisonResults,
  downloadFile,
  downloadCSV,
  downloadJSON,
  exportSession,
  exportChartAsImage,
  getChartDataURL,
} from './exportUtils';

// Visualization Helpers
export {
  SignificanceColors,
  getSignificanceColor,
  getSignificanceLabel,
  getSignificanceDescription,
  EffectSizeColors,
  getEffectSizeColor,
  getEffectSizeLabel,
  CorrelationColors,
  getCorrelationColor,
  getCorrelationLabel,
  getMetricValueColor,
  createCIDatasets,
  publicationChartOptions,
  getChartOptionsWithLabels,
  formatPValue,
  formatEffectSize,
  formatCorrelation,
  formatCI,
  formatPercentage,
  formatDuration,
  getRecommendedChart,
} from './visualizationHelpers';
