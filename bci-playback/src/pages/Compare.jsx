import { Box, Typography, Stack, Alert, AlertTitle } from '@mui/material';
import Grid from '@mui/material/Grid2';
import SessionSelector from '../components/compare/SessionSelector';
import ComparisonChart from '../components/compare/ComparisonChart';
import ComparisonMetrics from '../components/compare/ComparisonMetrics';
import { useSessionStore } from '../stores/useSessionStore';
import CompareArrowsIcon from '@mui/icons-material/CompareArrows';

export default function Compare() {
  const { sessions, selectedSessions } = useSessionStore();

  return (
    <Box sx={{ width: '100%', maxWidth: { sm: '100%', md: '1700px' } }}>
      <Typography component="h2" variant="h6" sx={{ mb: 2 }}>
        Session Comparison
      </Typography>

      {/* Info Alert */}
      <Alert severity="info" sx={{ mb: 2 }} icon={<CompareArrowsIcon />}>
        <AlertTitle>Compare Your BCI Sessions</AlertTitle>
        Sessions are automatically saved when you upload CSV files. Select any 2 sessions
        to compare their metrics side by side and track your progress over time.
      </Alert>

      <Stack spacing={3}>
        {/* Session Selector */}
        <SessionSelector />

        {/* Show comparison only when 2 sessions selected */}
        {selectedSessions.length === 2 && (
          <Grid container spacing={2}>
            {/* Comparison Chart */}
            <Grid size={{ xs: 12, lg: 7 }}>
              <ComparisonChart />
            </Grid>

            {/* Metrics Comparison */}
            <Grid size={{ xs: 12, lg: 5 }}>
              <ComparisonMetrics />
            </Grid>
          </Grid>
        )}

        {/* Help text when no sessions */}
        {sessions.length === 0 && (
          <Alert severity="warning">
            <AlertTitle>No Sessions Available</AlertTitle>
            Upload BCI recordings using the sidebar to start saving sessions. Each upload
            will be automatically saved for future comparison.
          </Alert>
        )}

        {/* Help text when sessions exist but none selected */}
        {sessions.length > 0 && selectedSessions.length < 2 && (
          <Alert severity="info">
            Select {2 - selectedSessions.length} more session{selectedSessions.length === 0 ? 's' : ''} from
            the list above to begin comparison.
          </Alert>
        )}
      </Stack>
    </Box>
  );
}
