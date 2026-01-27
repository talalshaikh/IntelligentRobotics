import { Card, CardContent, Typography, Box, Chip, LinearProgress, Tooltip } from '@mui/material';
import Grid from '@mui/material/Grid2';
import {
  TrendingUp,
  TrendingDown,
  TrendingFlat,
  Psychology,
  SelfImprovement,
  Speed,
} from '@mui/icons-material';
import { useBCIStore } from '../../stores/useBCIStore';
import { BCI_COLUMNS } from '../../constants/brainwaves';

// Calculate statistical metrics for an array of numbers
const calculateStats = (values) => {
  if (!values || values.length === 0) return null;

  const validValues = values.filter(v => v !== null && v !== undefined && !isNaN(v));
  if (validValues.length === 0) return null;

  const n = validValues.length;
  const sum = validValues.reduce((a, b) => a + b, 0);
  const mean = sum / n;

  const sortedValues = [...validValues].sort((a, b) => a - b);
  const median = n % 2 === 0
    ? (sortedValues[n / 2 - 1] + sortedValues[n / 2]) / 2
    : sortedValues[Math.floor(n / 2)];

  const squaredDiffs = validValues.map(v => Math.pow(v - mean, 2));
  const variance = squaredDiffs.reduce((a, b) => a + b, 0) / n;
  const stdDev = Math.sqrt(variance);

  const min = Math.min(...validValues);
  const max = Math.max(...validValues);

  // Calculate trend (simple linear regression slope)
  const xMean = (n - 1) / 2;
  let numerator = 0;
  let denominator = 0;
  validValues.forEach((y, x) => {
    numerator += (x - xMean) * (y - mean);
    denominator += Math.pow(x - xMean, 2);
  });
  const slope = denominator !== 0 ? numerator / denominator : 0;

  // Coefficient of variation (stability measure)
  const cv = mean !== 0 ? (stdDev / mean) * 100 : 0;

  return {
    mean: Math.round(mean * 10) / 10,
    median: Math.round(median * 10) / 10,
    stdDev: Math.round(stdDev * 10) / 10,
    min: Math.round(min),
    max: Math.round(max),
    range: Math.round(max - min),
    cv: Math.round(cv * 10) / 10,
    trend: slope > 0.1 ? 'up' : slope < -0.1 ? 'down' : 'stable',
    trendValue: Math.round(slope * 100) / 100,
  };
};

// Calculate session quality score (0-100)
const calculateQualityScore = (data) => {
  if (!data || data.length === 0) return 0;

  const attentionValues = data.map(d => d[BCI_COLUMNS.ATTENTION]).filter(v => v != null);
  const meditationValues = data.map(d => d[BCI_COLUMNS.MEDITATION]).filter(v => v != null);
  const signalValues = data.map(d => d[BCI_COLUMNS.SIGNAL]).filter(v => v != null);

  const avgAttention = attentionValues.reduce((a, b) => a + b, 0) / attentionValues.length || 0;
  const avgMeditation = meditationValues.reduce((a, b) => a + b, 0) / meditationValues.length || 0;

  // Signal quality (0 is good, higher is bad)
  const goodSignalRatio = signalValues.filter(s => s === 0).length / signalValues.length;

  // Stability (inverse of coefficient of variation)
  const attentionStats = calculateStats(attentionValues);
  const stabilityScore = attentionStats ? Math.max(0, 100 - attentionStats.cv) : 50;

  // Duration score (more data = better, cap at 100 for 5+ minutes)
  const durationMinutes = data.length / 60;
  const durationScore = Math.min(100, durationMinutes * 20);

  // Weighted composite score
  const score =
    avgAttention * 0.30 +
    avgMeditation * 0.20 +
    goodSignalRatio * 100 * 0.20 +
    stabilityScore * 0.15 +
    durationScore * 0.15;

  return Math.round(Math.min(100, Math.max(0, score)));
};

const getQualityGrade = (score) => {
  if (score >= 90) return { grade: 'A', color: 'success', label: 'Excellent' };
  if (score >= 75) return { grade: 'B', color: 'success', label: 'Good' };
  if (score >= 60) return { grade: 'C', color: 'warning', label: 'Moderate' };
  if (score >= 40) return { grade: 'D', color: 'warning', label: 'Fair' };
  return { grade: 'F', color: 'error', label: 'Poor' };
};

const TrendIcon = ({ trend }) => {
  if (trend === 'up') return <TrendingUp color="success" fontSize="small" />;
  if (trend === 'down') return <TrendingDown color="error" fontSize="small" />;
  return <TrendingFlat color="action" fontSize="small" />;
};

const MetricCard = ({ title, icon, stats, unit = '', maxValue = 100 }) => {
  if (!stats) return null;

  return (
    <Card variant="outlined" sx={{ height: '100%' }}>
      <CardContent>
        <Box display="flex" alignItems="center" gap={1} mb={1}>
          {icon}
          <Typography variant="subtitle2">{title}</Typography>
          <Box flexGrow={1} />
          <TrendIcon trend={stats.trend} />
        </Box>

        <Typography variant="h4" component="div" gutterBottom>
          {stats.mean}{unit}
        </Typography>

        <LinearProgress
          variant="determinate"
          value={Math.min(100, (stats.mean / maxValue) * 100)}
          sx={{ mb: 1, height: 6, borderRadius: 3 }}
        />

        <Grid container spacing={1}>
          <Grid size={4}>
            <Tooltip title="Minimum value recorded">
              <Typography variant="caption" color="text.secondary" display="block">
                Min: {stats.min}{unit}
              </Typography>
            </Tooltip>
          </Grid>
          <Grid size={4}>
            <Tooltip title="Middle value (median)">
              <Typography variant="caption" color="text.secondary" display="block">
                Med: {stats.median}{unit}
              </Typography>
            </Tooltip>
          </Grid>
          <Grid size={4}>
            <Tooltip title="Maximum value recorded">
              <Typography variant="caption" color="text.secondary" display="block">
                Max: {stats.max}{unit}
              </Typography>
            </Tooltip>
          </Grid>
        </Grid>

        <Box mt={1} display="flex" gap={0.5} flexWrap="wrap">
          <Tooltip title="Standard deviation - measure of variability">
            <Chip label={`σ ${stats.stdDev}`} size="small" variant="outlined" />
          </Tooltip>
          <Tooltip title="Coefficient of variation - stability indicator (lower is more stable)">
            <Chip
              label={`CV ${stats.cv}%`}
              size="small"
              variant="outlined"
              color={stats.cv < 20 ? 'success' : stats.cv < 40 ? 'warning' : 'error'}
            />
          </Tooltip>
        </Box>
      </CardContent>
    </Card>
  );
};

export default function StatisticalSummary() {
  const { data } = useBCIStore();

  if (!data || data.length === 0) return null;

  const attentionStats = calculateStats(data.map(d => d[BCI_COLUMNS.ATTENTION]));
  const meditationStats = calculateStats(data.map(d => d[BCI_COLUMNS.MEDITATION]));

  const qualityScore = calculateQualityScore(data);
  const quality = getQualityGrade(qualityScore);

  return (
    <Box mb={3}>
      <Typography variant="h6" gutterBottom>
        Session Statistics
      </Typography>

      <Grid container spacing={2}>
        {/* Quality Score Card */}
        <Grid size={{ xs: 12, sm: 6, md: 4 }}>
          <Card variant="outlined" sx={{ height: '100%' }}>
            <CardContent>
              <Box display="flex" alignItems="center" gap={1} mb={1}>
                <Speed color="primary" />
                <Typography variant="subtitle2">Session Quality</Typography>
              </Box>

              <Box display="flex" alignItems="baseline" gap={1}>
                <Typography variant="h3" component="div">
                  {qualityScore}
                </Typography>
                <Typography variant="h6" color="text.secondary">
                  /100
                </Typography>
              </Box>

              <LinearProgress
                variant="determinate"
                value={qualityScore}
                color={quality.color}
                sx={{ my: 1, height: 8, borderRadius: 4 }}
              />

              <Chip
                label={`Grade ${quality.grade} - ${quality.label}`}
                color={quality.color}
                size="small"
              />

              <Typography variant="caption" color="text.secondary" display="block" mt={1}>
                Based on attention, meditation, signal quality, stability, and duration
              </Typography>
            </CardContent>
          </Card>
        </Grid>

        {/* Attention Stats */}
        <Grid size={{ xs: 12, sm: 6, md: 4 }}>
          <MetricCard
            title="Attention"
            icon={<Psychology color="error" />}
            stats={attentionStats}
            unit="%"
            maxValue={100}
          />
        </Grid>

        {/* Meditation Stats */}
        <Grid size={{ xs: 12, sm: 6, md: 4 }}>
          <MetricCard
            title="Meditation"
            icon={<SelfImprovement color="info" />}
            stats={meditationStats}
            unit="%"
            maxValue={100}
          />
        </Grid>
      </Grid>
    </Box>
  );
}
