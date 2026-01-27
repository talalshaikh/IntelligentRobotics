/**
 * Export Utilities for BCI Research Data
 *
 * This module provides functions for exporting analysis results
 * in formats suitable for research papers and further analysis.
 */

import { round } from './statistics';
import { calculateDescriptiveStats } from './statistics';
import { calculateAllIndices, calculateIndexStatistics } from './bciIndices';
import { analyzeStateTransitions } from './stateTransitions';
import { analyzeTrend } from './timeSeries';
import { BCI_COLUMNS } from '../constants/brainwaves';

// ============================================================================
// CSV EXPORT
// ============================================================================

/**
 * Export raw data with computed metrics as CSV
 *
 * @param {Object[]} data - BCI session data
 * @param {string} sessionName - Name for the export
 * @returns {string} CSV string
 */
export const exportEnhancedDataCSV = (data, sessionName = 'session') => {
  if (!data || data.length === 0) {
    return '';
  }

  const indices = calculateAllIndices(data);

  const enhanced = data.map((point, idx) => ({
    // Index
    sample_index: idx,

    // Time
    timestamp: point[BCI_COLUMNS.TIMESTAMP] || point.Timestamp || '',
    time_formatted: point.time || '',

    // Core metrics
    attention: point[BCI_COLUMNS.ATTENTION] || point.Attention || '',
    meditation: point[BCI_COLUMNS.MEDITATION] || point.Meditation || '',
    signal_quality: point[BCI_COLUMNS.SIGNAL] || point.Signal || '',

    // Brainwave bands
    delta: point[BCI_COLUMNS.DELTA] || point.Delta || '',
    theta: point[BCI_COLUMNS.THETA] || point.Theta || '',
    low_alpha: point[BCI_COLUMNS.LOW_ALPHA] || point['Low Alpha'] || '',
    high_alpha: point[BCI_COLUMNS.HIGH_ALPHA] || point['High Alpha'] || '',
    low_beta: point[BCI_COLUMNS.LOW_BETA] || point['Low Beta'] || '',
    high_beta: point[BCI_COLUMNS.HIGH_BETA] || point['High Beta'] || '',
    low_gamma: point[BCI_COLUMNS.LOW_GAMMA] || point['Low Gamma'] || '',
    mid_gamma: point[BCI_COLUMNS.MIDDLE_GAMMA] || point['Middle Gamma'] || '',

    // Computed indices
    engagement_index: indices ? round(indices.engagement[idx], 4) : '',
    cognitive_load_index: indices ? round(indices.cognitiveLoad[idx], 4) : '',
    relaxation_index: indices ? round(indices.relaxation[idx], 4) : '',
    drowsiness_index: indices ? round(indices.drowsiness[idx], 4) : '',
    focus_quality: indices ? round(indices.focusQuality[idx], 2) : '',
  }));

  const headers = Object.keys(enhanced[0]);
  const csvRows = [
    headers.join(','),
    ...enhanced.map(row =>
      headers.map(h => {
        const val = row[h];
        // Escape strings containing commas
        if (typeof val === 'string' && val.includes(',')) {
          return `"${val}"`;
        }
        return val;
      }).join(',')
    )
  ];

  return csvRows.join('\n');
};

/**
 * Generate APA-style statistics table
 *
 * @param {Object[]} sessions - Array of session data objects
 * @param {string[]} metrics - Metrics to include
 * @returns {Object} Table data, CSV, and APA-formatted text
 */
export const generateStatisticsTable = (sessions, metrics = ['Attention', 'Meditation']) => {
  const tableData = sessions.map((session, idx) => {
    const row = {
      session: session.fileName || `Session ${idx + 1}`,
      n: session.data ? session.data.length : 0,
    };

    metrics.forEach(metric => {
      const values = session.data
        ? session.data.map(d => d[metric]).filter(v => !isNaN(v) && v !== null)
        : [];

      if (values.length > 0) {
        const stats = calculateDescriptiveStats(values);
        if (stats) {
          row[`${metric}_mean`] = stats.mean;
          row[`${metric}_sd`] = stats.stdDev;
          row[`${metric}_median`] = stats.median;
          row[`${metric}_iqr`] = stats.iqr;
          row[`${metric}_min`] = stats.min;
          row[`${metric}_max`] = stats.max;
          row[`${metric}_ci_lower`] = stats.ci95.lower;
          row[`${metric}_ci_upper`] = stats.ci95.upper;
        }
      }
    });

    return row;
  });

  // Generate CSV
  const headers = Object.keys(tableData[0] || {});
  const csvRows = [
    headers.join(','),
    ...tableData.map(row => headers.map(h => row[h] ?? '').join(','))
  ];

  // Generate APA format
  const apaFormat = formatAPATable(tableData, metrics);

  return {
    data: tableData,
    csv: csvRows.join('\n'),
    apaFormat,
    headers,
  };
};

/**
 * Format statistics as APA-style table
 */
const formatAPATable = (data, metrics) => {
  let table = 'Table 1\n';
  table += 'Descriptive Statistics for BCI Metrics\n\n';

  // Header row
  table += 'Session\tn\t';
  metrics.forEach(m => {
    table += `${m} M (SD)\t${m} Mdn [IQR]\t${m} 95% CI\t`;
  });
  table += '\n';
  table += '-'.repeat(80) + '\n';

  // Data rows
  data.forEach(row => {
    table += `${row.session}\t${row.n}\t`;
    metrics.forEach(m => {
      const mean = row[`${m}_mean`] ?? '-';
      const sd = row[`${m}_sd`] ?? '-';
      const median = row[`${m}_median`] ?? '-';
      const iqr = row[`${m}_iqr`] ?? '-';
      const ciLower = row[`${m}_ci_lower`] ?? '-';
      const ciUpper = row[`${m}_ci_upper`] ?? '-';

      table += `${mean} (${sd})\t${median} [${iqr}]\t[${ciLower}, ${ciUpper}]\t`;
    });
    table += '\n';
  });

  table += '-'.repeat(80) + '\n';
  table += 'Note. M = mean; SD = standard deviation; Mdn = median; IQR = interquartile range; CI = confidence interval.\n';

  return table;
};

// ============================================================================
// JSON EXPORT
// ============================================================================

/**
 * Export comprehensive analysis report as JSON
 *
 * @param {Object} session - Session object with data
 * @returns {Object} Structured analysis report
 */
export const exportAnalysisReport = (session) => {
  if (!session || !session.data || session.data.length === 0) {
    return { error: 'No session data provided' };
  }

  const data = session.data;

  // Calculate all analyses
  const attentionStats = calculateDescriptiveStats(data.map(d => d.Attention || d[BCI_COLUMNS.ATTENTION]));
  const meditationStats = calculateDescriptiveStats(data.map(d => d.Meditation || d[BCI_COLUMNS.MEDITATION]));

  const indices = calculateIndexStatistics(data);
  const stateAnalysis = analyzeStateTransitions(data);

  const attentionTrend = analyzeTrend(data.map(d => d.Attention || d[BCI_COLUMNS.ATTENTION]));
  const meditationTrend = analyzeTrend(data.map(d => d.Meditation || d[BCI_COLUMNS.MEDITATION]));

  // Calculate duration
  const timestamps = data.map(d => d[BCI_COLUMNS.TIMESTAMP] || d.Timestamp).filter(t => t);
  const durationSeconds = timestamps.length > 1
    ? Math.round((timestamps[timestamps.length - 1] - timestamps[0]) / 1000)
    : data.length;

  return {
    metadata: {
      fileName: session.fileName || 'Unknown',
      exportDate: new Date().toISOString(),
      exportVersion: '1.0.0',
      dataPoints: data.length,
      durationSeconds,
      durationFormatted: formatDuration(durationSeconds),
    },

    descriptiveStatistics: {
      attention: attentionStats,
      meditation: meditationStats,
    },

    cognitiveIndices: indices,

    trendAnalysis: {
      attention: {
        direction: attentionTrend.direction,
        strength: attentionTrend.trendStrength,
        significantTrend: attentionTrend.significantTrend,
        changePerMinute: attentionTrend.changePerMinute,
        rSquared: attentionTrend.rSquared,
      },
      meditation: {
        direction: meditationTrend.direction,
        strength: meditationTrend.trendStrength,
        significantTrend: meditationTrend.significantTrend,
        changePerMinute: meditationTrend.changePerMinute,
        rSquared: meditationTrend.rSquared,
      },
    },

    stateAnalysis: stateAnalysis.error ? null : {
      dominantState: stateAnalysis.dominantState,
      statePercentages: stateAnalysis.statePercentages,
      transitionCount: stateAnalysis.transitionCount,
      transitionsPerMinute: stateAnalysis.transitionsPerMinute,
      totalFlowTime: stateAnalysis.totalFlowTime,
      longestFlowDuration: stateAnalysis.longestFlowDuration,
      stabilityScore: stateAnalysis.stabilityScore,
    },

    sessionMetrics: session.metrics || null,
  };
};

/**
 * Format duration as human-readable string
 */
const formatDuration = (seconds) => {
  if (seconds < 60) return `${seconds}s`;
  const minutes = Math.floor(seconds / 60);
  const secs = seconds % 60;
  if (minutes < 60) {
    return secs > 0 ? `${minutes}m ${secs}s` : `${minutes}m`;
  }
  const hours = Math.floor(minutes / 60);
  const mins = minutes % 60;
  return `${hours}h ${mins}m`;
};

// ============================================================================
// COMPARISON EXPORT
// ============================================================================

/**
 * Export session comparison results
 *
 * @param {Object} session1 - First session
 * @param {Object} session2 - Second session
 * @returns {Object} Comparison data for export
 */
export const exportComparisonResults = (session1, session2) => {
  const report1 = exportAnalysisReport(session1);
  const report2 = exportAnalysisReport(session2);

  // Calculate differences
  const differences = {};

  if (report1.descriptiveStatistics && report2.descriptiveStatistics) {
    ['attention', 'meditation'].forEach(metric => {
      const stats1 = report1.descriptiveStatistics[metric];
      const stats2 = report2.descriptiveStatistics[metric];

      if (stats1 && stats2) {
        differences[metric] = {
          meanDifference: round(stats2.mean - stats1.mean, 2),
          percentChange: stats1.mean !== 0
            ? round(((stats2.mean - stats1.mean) / stats1.mean) * 100, 1)
            : null,
          session1Mean: stats1.mean,
          session2Mean: stats2.mean,
          session1SD: stats1.stdDev,
          session2SD: stats2.stdDev,
        };
      }
    });
  }

  return {
    exportDate: new Date().toISOString(),
    session1: {
      fileName: session1.fileName,
      summary: report1.metadata,
      statistics: report1.descriptiveStatistics,
    },
    session2: {
      fileName: session2.fileName,
      summary: report2.metadata,
      statistics: report2.descriptiveStatistics,
    },
    differences,
    comparison: {
      betterSession: determineBetterSession(report1, report2),
      improvements: identifyImprovements(report1, report2),
    },
  };
};

/**
 * Determine which session performed better overall
 */
const determineBetterSession = (report1, report2) => {
  let score1 = 0;
  let score2 = 0;

  if (report1.descriptiveStatistics?.attention && report2.descriptiveStatistics?.attention) {
    if (report1.descriptiveStatistics.attention.mean > report2.descriptiveStatistics.attention.mean) {
      score1++;
    } else if (report2.descriptiveStatistics.attention.mean > report1.descriptiveStatistics.attention.mean) {
      score2++;
    }
  }

  if (report1.descriptiveStatistics?.meditation && report2.descriptiveStatistics?.meditation) {
    if (report1.descriptiveStatistics.meditation.mean > report2.descriptiveStatistics.meditation.mean) {
      score1++;
    } else if (report2.descriptiveStatistics.meditation.mean > report1.descriptiveStatistics.meditation.mean) {
      score2++;
    }
  }

  if (score1 > score2) return { winner: 'session1', score: `${score1}-${score2}` };
  if (score2 > score1) return { winner: 'session2', score: `${score2}-${score1}` };
  return { winner: 'tie', score: `${score1}-${score2}` };
};

/**
 * Identify areas of improvement between sessions
 */
const identifyImprovements = (report1, report2) => {
  const improvements = [];

  if (report1.descriptiveStatistics && report2.descriptiveStatistics) {
    const att1 = report1.descriptiveStatistics.attention?.mean || 0;
    const att2 = report2.descriptiveStatistics.attention?.mean || 0;
    const med1 = report1.descriptiveStatistics.meditation?.mean || 0;
    const med2 = report2.descriptiveStatistics.meditation?.mean || 0;

    if (att2 > att1) {
      improvements.push({
        metric: 'Attention',
        improvement: round(att2 - att1, 1),
        percentImprovement: att1 !== 0 ? round(((att2 - att1) / att1) * 100, 1) : null,
      });
    }

    if (med2 > med1) {
      improvements.push({
        metric: 'Meditation',
        improvement: round(med2 - med1, 1),
        percentImprovement: med1 !== 0 ? round(((med2 - med1) / med1) * 100, 1) : null,
      });
    }
  }

  return improvements;
};

// ============================================================================
// FILE DOWNLOAD UTILITIES
// ============================================================================

/**
 * Trigger download of data as file
 *
 * @param {string} content - File content
 * @param {string} filename - Download filename
 * @param {string} mimeType - MIME type
 */
export const downloadFile = (content, filename, mimeType = 'text/csv') => {
  const blob = new Blob([content], { type: mimeType });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  URL.revokeObjectURL(url);
};

/**
 * Download CSV file
 */
export const downloadCSV = (data, filename) => {
  const csv = typeof data === 'string' ? data : exportEnhancedDataCSV(data);
  downloadFile(csv, filename.endsWith('.csv') ? filename : `${filename}.csv`, 'text/csv');
};

/**
 * Download JSON file
 */
export const downloadJSON = (data, filename) => {
  const json = typeof data === 'string' ? data : JSON.stringify(data, null, 2);
  downloadFile(json, filename.endsWith('.json') ? filename : `${filename}.json`, 'application/json');
};

/**
 * Export all session data and analysis
 *
 * @param {Object} session - Session object
 * @param {string} format - 'csv', 'json', or 'both'
 */
export const exportSession = (session, format = 'both') => {
  const baseName = session.fileName?.replace(/\.[^/.]+$/, '') || 'bci_session';
  const timestamp = new Date().toISOString().slice(0, 10);

  if (format === 'csv' || format === 'both') {
    const csv = exportEnhancedDataCSV(session.data, baseName);
    downloadCSV(csv, `${baseName}_data_${timestamp}.csv`);
  }

  if (format === 'json' || format === 'both') {
    const report = exportAnalysisReport(session);
    downloadJSON(report, `${baseName}_analysis_${timestamp}.json`);
  }
};

// ============================================================================
// CHART EXPORT (for use with Chart.js refs)
// ============================================================================

/**
 * Export Chart.js chart as image
 *
 * @param {Object} chartRef - React ref to Chart component
 * @param {string} filename - Output filename (without extension)
 * @param {string} format - 'png' or 'jpeg'
 */
export const exportChartAsImage = (chartRef, filename, format = 'png') => {
  if (!chartRef?.current?.canvas) {
    console.error('Chart reference not found');
    return;
  }

  const canvas = chartRef.current.canvas;
  const link = document.createElement('a');
  link.download = `${filename}.${format}`;
  link.href = canvas.toDataURL(`image/${format}`, 1.0);
  link.click();
};

/**
 * Get chart as base64 data URL
 *
 * @param {Object} chartRef - React ref to Chart component
 * @param {string} format - 'png' or 'jpeg'
 * @returns {string|null} Base64 data URL or null
 */
export const getChartDataURL = (chartRef, format = 'png') => {
  if (!chartRef?.current?.canvas) {
    return null;
  }
  return chartRef.current.canvas.toDataURL(`image/${format}`, 1.0);
};
