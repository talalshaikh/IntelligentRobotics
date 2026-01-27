import { useEffect } from 'react';
import { Box, Typography, Alert, AlertTitle } from '@mui/material';
import { useBCIStore } from '../stores/useBCIStore';
import { usePlaybackStore } from '../stores/usePlaybackStore';
import EmptyState from '../components/common/EmptyState';
import LoadingSpinner from '../components/common/LoadingSpinner';
import PlaybackControls from '../components/playback/PlaybackControls';
import LiveChart from '../components/playback/LiveChart';
import LiveGauges from '../components/playback/LiveGauges';
import PlayCircleOutlineIcon from '@mui/icons-material/PlayCircleOutline';

export default function Playback() {
  const { data, isLoading } = useBCIStore();
  const { reset, pause } = usePlaybackStore();

  // Reset playback when data changes
  useEffect(() => {
    reset();
  }, [data, reset]);

  // Cleanup on unmount - pause playback
  useEffect(() => {
    return () => {
      pause();
    };
  }, [pause]);

  // Loading state
  if (isLoading) {
    return <LoadingSpinner message="Loading session data..." />;
  }

  // Empty state
  if (data.length === 0) {
    return (
      <Box sx={{ width: '100%', maxWidth: { sm: '100%', md: '1700px' } }}>
        <Typography component="h2" variant="h6" sx={{ mb: 2 }}>
          Playback
        </Typography>
        <EmptyState
          title="No Session to Play"
          message="Upload a BCI recording to watch your brainwave data unfold in real-time."
          icon={PlayCircleOutlineIcon}
        />
      </Box>
    );
  }

  return (
    <Box sx={{ width: '100%', maxWidth: { sm: '100%', md: '1700px' } }}>
      <Typography component="h2" variant="h6" sx={{ mb: 2 }}>
        Session Playback
      </Typography>

      {/* Info Alert */}
      <Alert severity="info" sx={{ mb: 2 }}>
        <AlertTitle>Real-Time Playback Mode</AlertTitle>
        Watch your BCI session unfold point-by-point. Use the controls below to play, pause,
        and seek through your recording. Adjust playback speed from 0.5x to 4x.
      </Alert>

      {/* Playback Controls */}
      <PlaybackControls />

      {/* Live Gauges */}
      <LiveGauges />

      {/* Live Chart */}
      <LiveChart />
    </Box>
  );
}
