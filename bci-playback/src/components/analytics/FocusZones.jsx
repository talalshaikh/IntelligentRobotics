import { useMemo } from 'react';
import { Card, CardContent, Typography, Box, Chip, Stack, LinearProgress, Tooltip } from '@mui/material';
import Grid from '@mui/material/Grid2';
import {
  LocalFireDepartment,
  Timer,
  EmojiEvents,
  TrendingUp,
} from '@mui/icons-material';
import { useBCIStore } from '../../stores/useBCIStore';
import { BCI_COLUMNS } from '../../constants/brainwaves';

// Focus zone thresholds
const FOCUS_THRESHOLD = 60;       // Minimum attention for "focus"
const HIGH_FOCUS_THRESHOLD = 75;  // High focus threshold
const MIN_ZONE_DURATION = 5;      // Minimum seconds for a valid focus zone

const detectFocusZones = (data) => {
  if (!data || data.length === 0) return [];

  const zones = [];
  let currentZone = null;

  data.forEach((point, index) => {
    const attention = point[BCI_COLUMNS.ATTENTION];
    const isInFocus = attention >= FOCUS_THRESHOLD;
    const isHighFocus = attention >= HIGH_FOCUS_THRESHOLD;

    if (isInFocus && !currentZone) {
      // Start new zone
      currentZone = {
        startIndex: index,
        startTime: point.time,
        values: [attention],
        isHighFocus: isHighFocus,
      };
    } else if (isInFocus && currentZone) {
      // Continue zone
      currentZone.values.push(attention);
      if (isHighFocus) currentZone.isHighFocus = true;
    } else if (!isInFocus && currentZone) {
      // End zone
      if (currentZone.values.length >= MIN_ZONE_DURATION) {
        zones.push({
          ...currentZone,
          endIndex: index - 1,
          endTime: data[index - 1].time,
          duration: currentZone.values.length,
          avgAttention: Math.round(
            currentZone.values.reduce((a, b) => a + b, 0) / currentZone.values.length
          ),
          peakAttention: Math.max(...currentZone.values),
        });
      }
      currentZone = null;
    }
  });

  // Handle zone that extends to end of data
  if (currentZone && currentZone.values.length >= MIN_ZONE_DURATION) {
    zones.push({
      ...currentZone,
      endIndex: data.length - 1,
      endTime: data[data.length - 1].time,
      duration: currentZone.values.length,
      avgAttention: Math.round(
        currentZone.values.reduce((a, b) => a + b, 0) / currentZone.values.length
      ),
      peakAttention: Math.max(...currentZone.values),
    });
  }

  return zones;
};

const formatDuration = (seconds) => {
  if (seconds < 60) return `${seconds}s`;
  const minutes = Math.floor(seconds / 60);
  const secs = seconds % 60;
  return secs > 0 ? `${minutes}m ${secs}s` : `${minutes}m`;
};

export default function FocusZones() {
  const { data } = useBCIStore();

  const analysis = useMemo(() => {
    if (!data || data.length === 0) return null;

    const zones = detectFocusZones(data);
    const totalDuration = data.length;
    const focusTime = zones.reduce((sum, z) => sum + z.duration, 0);
    const focusRatio = totalDuration > 0 ? (focusTime / totalDuration) * 100 : 0;
    const longestStreak = zones.length > 0 ? Math.max(...zones.map(z => z.duration)) : 0;
    const avgZoneLength = zones.length > 0
      ? Math.round(zones.reduce((sum, z) => sum + z.duration, 0) / zones.length)
      : 0;

    // Time to first focus zone
    const firstZoneStart = zones.length > 0 ? zones[0].startIndex : null;

    // High focus zones
    const highFocusZones = zones.filter(z => z.isHighFocus);

    return {
      zones,
      totalDuration,
      focusTime,
      focusRatio: Math.round(focusRatio),
      longestStreak,
      avgZoneLength,
      firstZoneStart,
      highFocusCount: highFocusZones.length,
      zoneCount: zones.length,
    };
  }, [data]);

  if (!analysis || analysis.zoneCount === 0) {
    return (
      <Card variant="outlined" sx={{ mb: 3 }}>
        <CardContent>
          <Typography variant="h6" gutterBottom>
            Focus Zone Analysis
          </Typography>
          <Typography color="text.secondary">
            No sustained focus zones detected (requires attention ≥{FOCUS_THRESHOLD} for ≥{MIN_ZONE_DURATION}s).
            Keep practicing to improve focus duration!
          </Typography>
        </CardContent>
      </Card>
    );
  }

  return (
    <Card variant="outlined" sx={{ mb: 3 }}>
      <CardContent>
        <Typography variant="h6" gutterBottom>
          Focus Zone Analysis
        </Typography>

        <Grid container spacing={2} mb={2}>
          {/* Focus Ratio */}
          <Grid size={{ xs: 6, sm: 3 }}>
            <Tooltip title="Percentage of session spent in focused state">
              <Box textAlign="center">
                <LocalFireDepartment color="error" sx={{ fontSize: 32 }} />
                <Typography variant="h5">{analysis.focusRatio}%</Typography>
                <Typography variant="caption" color="text.secondary">
                  Focus Ratio
                </Typography>
              </Box>
            </Tooltip>
          </Grid>

          {/* Zone Count */}
          <Grid size={{ xs: 6, sm: 3 }}>
            <Tooltip title="Number of distinct focus episodes">
              <Box textAlign="center">
                <TrendingUp color="success" sx={{ fontSize: 32 }} />
                <Typography variant="h5">{analysis.zoneCount}</Typography>
                <Typography variant="caption" color="text.secondary">
                  Focus Zones
                </Typography>
              </Box>
            </Tooltip>
          </Grid>

          {/* Longest Streak */}
          <Grid size={{ xs: 6, sm: 3 }}>
            <Tooltip title="Longest continuous focus period">
              <Box textAlign="center">
                <EmojiEvents color="warning" sx={{ fontSize: 32 }} />
                <Typography variant="h5">{formatDuration(analysis.longestStreak)}</Typography>
                <Typography variant="caption" color="text.secondary">
                  Best Streak
                </Typography>
              </Box>
            </Tooltip>
          </Grid>

          {/* Total Focus Time */}
          <Grid size={{ xs: 6, sm: 3 }}>
            <Tooltip title="Total time spent in focus zones">
              <Box textAlign="center">
                <Timer color="info" sx={{ fontSize: 32 }} />
                <Typography variant="h5">{formatDuration(analysis.focusTime)}</Typography>
                <Typography variant="caption" color="text.secondary">
                  Total Focus
                </Typography>
              </Box>
            </Tooltip>
          </Grid>
        </Grid>

        {/* Focus Progress Bar */}
        <Box mb={2}>
          <Box display="flex" justifyContent="space-between" mb={0.5}>
            <Typography variant="body2">Session Focus Coverage</Typography>
            <Typography variant="body2">{analysis.focusRatio}%</Typography>
          </Box>
          <LinearProgress
            variant="determinate"
            value={analysis.focusRatio}
            sx={{ height: 10, borderRadius: 5 }}
            color={analysis.focusRatio >= 50 ? 'success' : analysis.focusRatio >= 25 ? 'warning' : 'error'}
          />
        </Box>

        {/* Zone Details */}
        <Typography variant="subtitle2" gutterBottom>
          Focus Episodes ({analysis.zoneCount})
        </Typography>
        <Stack direction="row" spacing={1} flexWrap="wrap" useFlexGap>
          {analysis.zones.slice(0, 8).map((zone, index) => (
            <Tooltip
              key={index}
              title={`${zone.startTime} - ${zone.endTime} | Avg: ${zone.avgAttention}% | Peak: ${zone.peakAttention}%`}
            >
              <Chip
                label={`${formatDuration(zone.duration)} @ ${zone.avgAttention}%`}
                size="small"
                color={zone.isHighFocus ? 'success' : 'default'}
                variant={zone.isHighFocus ? 'filled' : 'outlined'}
                icon={zone.isHighFocus ? <LocalFireDepartment /> : undefined}
              />
            </Tooltip>
          ))}
          {analysis.zones.length > 8 && (
            <Chip label={`+${analysis.zones.length - 8} more`} size="small" variant="outlined" />
          )}
        </Stack>

        {/* Insights */}
        <Box mt={2} p={1.5} bgcolor="action.hover" borderRadius={1}>
          <Typography variant="body2" color="text.secondary">
            {analysis.focusRatio >= 50
              ? '🎯 Excellent focus! You maintained concentration for most of the session.'
              : analysis.focusRatio >= 25
                ? '👍 Good focus periods detected. Try to extend your focus streaks.'
                : '💡 Focus zones were brief. Practice with shorter sessions and gradually increase duration.'}
            {analysis.highFocusCount > 0 && (
              <> You achieved <strong>{analysis.highFocusCount} high-focus zone{analysis.highFocusCount > 1 ? 's' : ''}</strong> (≥{HIGH_FOCUS_THRESHOLD}%)!</>
            )}
          </Typography>
        </Box>
      </CardContent>
    </Card>
  );
}
