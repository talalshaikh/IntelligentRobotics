import {
  Box,
  Card,
  CardContent,
  Typography,
  List,
  ListItem,
  ListItemButton,
  ListItemText,
  ListItemIcon,
  Checkbox,
  IconButton,
  Chip,
  Stack,
  Button,
  Tooltip,
  Alert,
} from '@mui/material';
import {
  Delete as DeleteIcon,
  CheckCircle,
  RadioButtonUnchecked,
  DeleteSweep,
} from '@mui/icons-material';
import { useSessionStore } from '../../stores/useSessionStore';

const formatDate = (isoString) => {
  const date = new Date(isoString);
  return date.toLocaleDateString() + ' ' + date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
};

const formatDuration = (seconds) => {
  if (seconds < 60) return `${seconds}s`;
  const minutes = Math.floor(seconds / 60);
  const secs = seconds % 60;
  return secs > 0 ? `${minutes}m ${secs}s` : `${minutes}m`;
};

export default function SessionSelector() {
  const {
    sessions,
    selectedSessions,
    selectSession,
    removeSession,
    clearAllSessions,
    clearSelection,
  } = useSessionStore();

  if (sessions.length === 0) {
    return (
      <Card variant="outlined">
        <CardContent>
          <Typography variant="h6" gutterBottom>
            Saved Sessions
          </Typography>
          <Alert severity="info">
            No sessions saved yet. Upload CSV files from the sidebar to save sessions for comparison.
            Sessions are automatically saved when you upload data.
          </Alert>
        </CardContent>
      </Card>
    );
  }

  return (
    <Card variant="outlined">
      <CardContent>
        <Box display="flex" justifyContent="space-between" alignItems="center" mb={2}>
          <Typography variant="h6">
            Saved Sessions ({sessions.length})
          </Typography>
          <Stack direction="row" spacing={1}>
            {selectedSessions.length > 0 && (
              <Button
                size="small"
                variant="outlined"
                onClick={clearSelection}
              >
                Clear Selection
              </Button>
            )}
            <Tooltip title="Delete all sessions">
              <IconButton
                size="small"
                color="error"
                onClick={() => {
                  if (window.confirm('Delete all saved sessions?')) {
                    clearAllSessions();
                  }
                }}
              >
                <DeleteSweep />
              </IconButton>
            </Tooltip>
          </Stack>
        </Box>

        <Alert severity="info" sx={{ mb: 2 }}>
          Select 2 sessions to compare. Click a session to select/deselect it.
        </Alert>

        <List dense>
          {sessions.map((session, index) => {
            const isSelected = selectedSessions.includes(session.id);
            const selectionIndex = selectedSessions.indexOf(session.id);

            return (
              <ListItem
                key={session.id}
                disablePadding
                secondaryAction={
                  <IconButton
                    edge="end"
                    size="small"
                    onClick={(e) => {
                      e.stopPropagation();
                      if (window.confirm(`Delete "${session.fileName}"?`)) {
                        removeSession(session.id);
                      }
                    }}
                  >
                    <DeleteIcon fontSize="small" />
                  </IconButton>
                }
                sx={{
                  mb: 1,
                  bgcolor: isSelected ? 'action.selected' : 'transparent',
                  borderRadius: 1,
                  border: isSelected ? 2 : 1,
                  borderColor: isSelected
                    ? selectionIndex === 0 ? 'primary.main' : 'secondary.main'
                    : 'divider',
                }}
              >
                <ListItemButton onClick={() => selectSession(session.id)}>
                  <ListItemIcon>
                    {isSelected ? (
                      <CheckCircle
                        color={selectionIndex === 0 ? 'primary' : 'secondary'}
                      />
                    ) : (
                      <RadioButtonUnchecked />
                    )}
                  </ListItemIcon>
                  <ListItemText
                    primary={
                      <Box display="flex" alignItems="center" gap={1}>
                        <Typography variant="body2" fontWeight="medium">
                          {session.fileName}
                        </Typography>
                        {isSelected && (
                          <Chip
                            label={selectionIndex === 0 ? 'Session A' : 'Session B'}
                            size="small"
                            color={selectionIndex === 0 ? 'primary' : 'secondary'}
                          />
                        )}
                      </Box>
                    }
                    secondary={
                      <Stack direction="row" spacing={1} mt={0.5} flexWrap="wrap" useFlexGap>
                        <Chip
                          label={formatDate(session.createdAt)}
                          size="small"
                          variant="outlined"
                        />
                        <Chip
                          label={formatDuration(session.metrics.duration)}
                          size="small"
                          variant="outlined"
                        />
                        <Chip
                          label={`Att: ${session.metrics.avgAttention}%`}
                          size="small"
                          sx={{ bgcolor: 'error.dark', color: 'white' }}
                        />
                        <Chip
                          label={`Med: ${session.metrics.avgMeditation}%`}
                          size="small"
                          sx={{ bgcolor: 'info.dark', color: 'white' }}
                        />
                      </Stack>
                    }
                  />
                </ListItemButton>
              </ListItem>
            );
          })}
        </List>
      </CardContent>
    </Card>
  );
}
