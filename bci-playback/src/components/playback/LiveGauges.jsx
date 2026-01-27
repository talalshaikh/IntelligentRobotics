import { useMemo } from 'react';
import { Box, Card, CardContent, Typography, CircularProgress, Stack } from '@mui/material';
import Grid from '@mui/material/Grid2';
import { Psychology, SelfImprovement, Sensors } from '@mui/icons-material';
import { usePlaybackStore } from '../../stores/usePlaybackStore';
import { useBCIStore } from '../../stores/useBCIStore';
import { BCI_COLUMNS } from '../../constants/brainwaves';

// Circular gauge component
function CircularGauge({ value, maxValue = 100, label, color, icon: Icon, size = 120 }) {
  const normalizedValue = Math.min(100, Math.max(0, (value / maxValue) * 100));

  return (
    <Box
      display="flex"
      flexDirection="column"
      alignItems="center"
      sx={{ position: 'relative' }}
    >
      {/* Background circle */}
      <Box sx={{ position: 'relative', display: 'inline-flex' }}>
        <CircularProgress
          variant="determinate"
          value={100}
          size={size}
          thickness={4}
          sx={{ color: 'action.hover' }}
        />
        <CircularProgress
          variant="determinate"
          value={normalizedValue}
          size={size}
          thickness={4}
          sx={{
            color: color,
            position: 'absolute',
            left: 0,
            transition: 'none', // Disable transition for real-time updates
          }}
        />
        <Box
          sx={{
            top: 0,
            left: 0,
            bottom: 0,
            right: 0,
            position: 'absolute',
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <Icon sx={{ color: color, fontSize: 24, mb: 0.5 }} />
          <Typography
            variant="h4"
            component="div"
            fontWeight="bold"
            sx={{ color: color }}
          >
            {value ?? '--'}
          </Typography>
        </Box>
      </Box>
      <Typography variant="body2" color="text.secondary" mt={1}>
        {label}
      </Typography>
    </Box>
  );
}

// Brain state indicator
function BrainStateIndicator({ attention, meditation }) {
  const state = useMemo(() => {
    if (attention === null || meditation === null) {
      return { label: 'No Data', color: 'grey.500', emoji: '⏸️' };
    }
    if (attention >= 75 && meditation < 50) {
      return { label: 'Deep Focus', color: 'error.main', emoji: '🎯' };
    }
    if (attention >= 60 && meditation >= 60) {
      return { label: 'Flow State', color: 'success.main', emoji: '🌊' };
    }
    if (meditation >= 75 && attention < 50) {
      return { label: 'Meditation', color: 'info.main', emoji: '🧘' };
    }
    if (attention < 40 && meditation < 40) {
      return { label: 'Drowsy', color: 'warning.main', emoji: '😴' };
    }
    if (attention >= 50) {
      return { label: 'Focused', color: 'primary.main', emoji: '💭' };
    }
    return { label: 'Relaxed', color: 'secondary.main', emoji: '😌' };
  }, [attention, meditation]);

  return (
    <Card
      variant="outlined"
      sx={{
        bgcolor: 'background.default',
        textAlign: 'center',
        p: 2,
      }}
    >
      <Typography variant="h2" component="div" sx={{ mb: 1 }}>
        {state.emoji}
      </Typography>
      <Typography
        variant="h6"
        sx={{ color: state.color, fontWeight: 'bold' }}
      >
        {state.label}
      </Typography>
      <Typography variant="caption" color="text.secondary">
        Current Brain State
      </Typography>
    </Card>
  );
}

export default function LiveGauges() {
  const { data } = useBCIStore();
  const { currentIndex } = usePlaybackStore();

  const currentPoint = data[currentIndex];
  const attention = currentPoint?.[BCI_COLUMNS.ATTENTION] ?? null;
  const meditation = currentPoint?.[BCI_COLUMNS.MEDITATION] ?? null;
  const signal = currentPoint?.[BCI_COLUMNS.SIGNAL] ?? null;

  if (data.length === 0) return null;

  return (
    <Card variant="outlined" sx={{ mb: 2 }}>
      <CardContent>
        <Typography variant="subtitle2" gutterBottom>
          Real-Time Metrics
        </Typography>

        <Grid container spacing={3} alignItems="center" justifyContent="center">
          {/* Attention Gauge */}
          <Grid size={{ xs: 6, sm: 4, md: 3 }}>
            <CircularGauge
              value={attention}
              label="Attention"
              color="#E74C3C"
              icon={Psychology}
            />
          </Grid>

          {/* Brain State */}
          <Grid size={{ xs: 12, sm: 4, md: 3 }} order={{ xs: 3, sm: 2 }}>
            <BrainStateIndicator attention={attention} meditation={meditation} />
          </Grid>

          {/* Meditation Gauge */}
          <Grid size={{ xs: 6, sm: 4, md: 3 }} order={{ xs: 2, sm: 3 }}>
            <CircularGauge
              value={meditation}
              label="Meditation"
              color="#3498DB"
              icon={SelfImprovement}
            />
          </Grid>

          {/* Signal Quality */}
          <Grid size={{ xs: 12, md: 3 }} order={{ xs: 4 }}>
            <Box textAlign="center">
              <Stack direction="row" spacing={1} justifyContent="center" alignItems="center">
                <Sensors
                  sx={{
                    color: signal === 0 ? 'success.main' : 'error.main',
                    fontSize: 32,
                  }}
                />
                <Box>
                  <Typography
                    variant="h6"
                    sx={{
                      color: signal === 0 ? 'success.main' : 'error.main',
                    }}
                  >
                    {signal === 0 ? 'Good' : 'Poor'}
                  </Typography>
                  <Typography variant="caption" color="text.secondary">
                    Signal Quality
                  </Typography>
                </Box>
              </Stack>
            </Box>
          </Grid>
        </Grid>
      </CardContent>
    </Card>
  );
}
