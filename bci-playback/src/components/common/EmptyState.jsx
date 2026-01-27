import { Box, Typography, Card, CardContent } from '@mui/material';
import PsychologyIcon from '@mui/icons-material/Psychology';

export default function EmptyState({
  title = 'No data available',
  message = 'Upload a CSV file to begin analyzing your brainwave data.',
  icon: Icon = PsychologyIcon,
  showUploadHint = true,
}) {
  return (
    <Card variant="outlined" sx={{ minHeight: 400 }}>
      <CardContent>
        <Box
          display="flex"
          flexDirection="column"
          alignItems="center"
          justifyContent="center"
          minHeight={350}
          gap={2}
          textAlign="center"
          p={3}
        >
          <Icon sx={{ fontSize: 80, color: 'primary.main', opacity: 0.7 }} />

          <Typography variant="h5" color="text.primary">
            {title}
          </Typography>

          <Typography variant="body1" color="text.secondary" maxWidth={400}>
            {message}
          </Typography>

          {showUploadHint && (
            <Box mt={2}>
              <Typography variant="caption" color="text.secondary" display="block" mb={1}>
                Supported format: CSV with columns
              </Typography>
              <Typography variant="caption" color="text.secondary" component="code"
                sx={{
                  bgcolor: 'action.hover',
                  px: 1,
                  py: 0.5,
                  borderRadius: 1,
                  fontSize: '0.7rem'
                }}
              >
                Timestamp, Attention, Meditation, Delta, Theta, Alpha, Beta, Gamma
              </Typography>
            </Box>
          )}
        </Box>
      </CardContent>
    </Card>
  );
}
