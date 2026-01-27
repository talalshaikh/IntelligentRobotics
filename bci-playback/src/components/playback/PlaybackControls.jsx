import { useEffect, useCallback } from 'react';
import {
  Box,
  IconButton,
  Slider,
  Typography,
  Stack,
  ToggleButton,
  ToggleButtonGroup,
  Paper,
  Tooltip,
  Chip,
} from '@mui/material';
import {
  PlayArrow,
  Pause,
  SkipPrevious,
  SkipNext,
  Replay,
  Speed,
} from '@mui/icons-material';
import { usePlaybackStore } from '../../stores/usePlaybackStore';
import { useBCIStore } from '../../stores/useBCIStore';

const SPEED_OPTIONS = [0.5, 1, 2, 4];

export default function PlaybackControls() {
  const { data } = useBCIStore();
  const {
    isPlaying,
    currentIndex,
    playbackSpeed,
    play,
    pause,
    toggle,
    seekTo,
    reset,
    setPlaybackSpeed,
    incrementIndex,
    setIntervalId,
    intervalId,
  } = usePlaybackStore();

  const maxIndex = data.length;
  const currentDataPoint = data[currentIndex];
  const progress = maxIndex > 0 ? (currentIndex / (maxIndex - 1)) * 100 : 0;

  // Playback interval effect
  useEffect(() => {
    if (isPlaying && maxIndex > 0) {
      const delay = 1000 / playbackSpeed;
      const id = setInterval(() => {
        incrementIndex(maxIndex);
      }, delay);
      setIntervalId(id);

      return () => {
        clearInterval(id);
        setIntervalId(null);
      };
    }
  }, [isPlaying, playbackSpeed, maxIndex, incrementIndex, setIntervalId]);

  // Keyboard shortcuts
  useEffect(() => {
    const handleKeyDown = (e) => {
      if (e.target.tagName === 'INPUT') return;

      switch (e.code) {
        case 'Space':
          e.preventDefault();
          toggle();
          break;
        case 'ArrowLeft':
          e.preventDefault();
          seekTo(Math.max(0, currentIndex - 1));
          break;
        case 'ArrowRight':
          e.preventDefault();
          seekTo(Math.min(maxIndex - 1, currentIndex + 1));
          break;
        case 'Home':
          e.preventDefault();
          reset();
          break;
        case 'End':
          e.preventDefault();
          pause();
          seekTo(maxIndex - 1);
          break;
      }
    };

    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [toggle, seekTo, reset, pause, currentIndex, maxIndex]);

  // Cleanup on unmount
  useEffect(() => {
    return () => {
      if (intervalId) {
        clearInterval(intervalId);
      }
    };
  }, [intervalId]);

  const handleSliderChange = (_, value) => {
    seekTo(value);
  };

  const handleSpeedChange = (_, newSpeed) => {
    if (newSpeed !== null) {
      setPlaybackSpeed(newSpeed);
    }
  };

  const skipBackward = () => {
    seekTo(Math.max(0, currentIndex - 10));
  };

  const skipForward = () => {
    seekTo(Math.min(maxIndex - 1, currentIndex + 10));
  };

  if (maxIndex === 0) return null;

  return (
    <Paper
      elevation={2}
      sx={{
        p: 2,
        mb: 2,
        borderRadius: 2,
        bgcolor: 'background.paper',
      }}
    >
      {/* Current Values Display */}
      <Box display="flex" justifyContent="center" gap={2} mb={2} flexWrap="wrap">
        <Chip
          label={`Time: ${currentDataPoint?.time || '--:--:--'}`}
          color="primary"
          variant="outlined"
        />
        <Chip
          label={`Attention: ${currentDataPoint?.Attention ?? '--'}%`}
          sx={{ bgcolor: 'error.dark', color: 'white' }}
        />
        <Chip
          label={`Meditation: ${currentDataPoint?.Meditation ?? '--'}%`}
          sx={{ bgcolor: 'info.dark', color: 'white' }}
        />
        <Chip
          label={`Frame: ${currentIndex + 1} / ${maxIndex}`}
          variant="outlined"
        />
      </Box>

      {/* Progress Slider */}
      <Box px={1} mb={1}>
        <Slider
          value={currentIndex}
          min={0}
          max={maxIndex - 1}
          onChange={handleSliderChange}
          aria-label="Playback position"
          sx={{
            '& .MuiSlider-thumb': {
              width: 16,
              height: 16,
            },
          }}
        />
      </Box>

      {/* Time indicators */}
      <Box display="flex" justifyContent="space-between" px={1} mb={2}>
        <Typography variant="caption" color="text.secondary">
          {data[0]?.time || '00:00:00'}
        </Typography>
        <Typography variant="caption" color="text.secondary">
          {Math.round(progress)}% complete
        </Typography>
        <Typography variant="caption" color="text.secondary">
          {data[maxIndex - 1]?.time || '00:00:00'}
        </Typography>
      </Box>

      {/* Controls Row */}
      <Stack
        direction="row"
        spacing={1}
        alignItems="center"
        justifyContent="center"
        flexWrap="wrap"
        useFlexGap
      >
        {/* Reset Button */}
        <Tooltip title="Reset (Home)">
          <IconButton onClick={reset} size="small">
            <Replay />
          </IconButton>
        </Tooltip>

        {/* Skip Backward */}
        <Tooltip title="Skip -10 frames">
          <IconButton onClick={skipBackward} size="small">
            <SkipPrevious />
          </IconButton>
        </Tooltip>

        {/* Play/Pause Button */}
        <Tooltip title={isPlaying ? 'Pause (Space)' : 'Play (Space)'}>
          <IconButton
            onClick={toggle}
            size="large"
            sx={{
              bgcolor: 'primary.main',
              color: 'white',
              '&:hover': { bgcolor: 'primary.dark' },
              mx: 1,
            }}
          >
            {isPlaying ? <Pause fontSize="large" /> : <PlayArrow fontSize="large" />}
          </IconButton>
        </Tooltip>

        {/* Skip Forward */}
        <Tooltip title="Skip +10 frames">
          <IconButton onClick={skipForward} size="small">
            <SkipNext />
          </IconButton>
        </Tooltip>

        {/* Speed Control */}
        <Box display="flex" alignItems="center" gap={1} ml={2}>
          <Speed fontSize="small" color="action" />
          <ToggleButtonGroup
            value={playbackSpeed}
            exclusive
            onChange={handleSpeedChange}
            size="small"
            aria-label="Playback speed"
          >
            {SPEED_OPTIONS.map((speed) => (
              <ToggleButton
                key={speed}
                value={speed}
                sx={{ px: 1.5, py: 0.5, fontSize: '0.75rem' }}
              >
                {speed}x
              </ToggleButton>
            ))}
          </ToggleButtonGroup>
        </Box>
      </Stack>

      {/* Keyboard shortcuts hint */}
      <Typography
        variant="caption"
        color="text.secondary"
        display="block"
        textAlign="center"
        mt={1}
      >
        Keyboard: Space (play/pause) | Arrow keys (seek) | Home/End (start/end)
      </Typography>
    </Paper>
  );
}
