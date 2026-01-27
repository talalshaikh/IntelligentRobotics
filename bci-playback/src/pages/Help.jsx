import {
  Box,
  Typography,
  Accordion,
  AccordionSummary,
  AccordionDetails,
  Paper,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  Chip,
  Stack,
  Divider,
  List,
  ListItem,
  ListItemIcon,
  ListItemText,
} from '@mui/material';
import {
  ExpandMore,
  CloudUpload,
  Psychology,
  Speed,
  Keyboard,
  Compare,
  Analytics,
  CheckCircle,
  Info,
  Warning,
} from '@mui/icons-material';

const brainwaveData = [
  {
    name: 'Delta',
    range: '0.5-4 Hz',
    state: 'Deep Sleep',
    description: 'Associated with deep, dreamless sleep and unconscious processes. High levels during waking may indicate drowsiness.',
    color: '#7B68EE',
  },
  {
    name: 'Theta',
    range: '4-8 Hz',
    state: 'Relaxation / Light Sleep',
    description: 'Present during deep relaxation, meditation, light sleep, and creative states. Often linked to memory consolidation.',
    color: '#4169E1',
  },
  {
    name: 'Alpha',
    range: '8-13 Hz',
    state: 'Calm Focus',
    description: 'Dominant when relaxed but alert, eyes closed. Bridge between conscious and subconscious mind. Indicates calm, focused state.',
    color: '#32CD32',
  },
  {
    name: 'Beta',
    range: '13-30 Hz',
    state: 'Active Thinking',
    description: 'Associated with active concentration, problem-solving, and alertness. High levels may indicate stress or anxiety.',
    color: '#FFD700',
  },
  {
    name: 'Gamma',
    range: '30-100 Hz',
    state: 'Peak Performance',
    description: 'Linked to higher cognitive functions, perception, and consciousness. Present during moments of insight and peak concentration.',
    color: '#FF6347',
  },
];

const keyboardShortcuts = [
  { key: 'Space', action: 'Play / Pause playback' },
  { key: '←', action: 'Skip backward 10 data points' },
  { key: '→', action: 'Skip forward 10 data points' },
  { key: '1', action: 'Set playback speed to 0.5x' },
  { key: '2', action: 'Set playback speed to 1x (normal)' },
  { key: '3', action: 'Set playback speed to 2x' },
  { key: '4', action: 'Set playback speed to 4x' },
];

const csvColumns = [
  { name: 'Timestamp', required: true, description: 'Unix timestamp in milliseconds' },
  { name: 'Signal', required: false, description: 'Signal quality (0 = good, 200 = no contact)' },
  { name: 'Attention', required: true, description: 'Focus level (0-100)' },
  { name: 'Meditation', required: true, description: 'Relaxation level (0-100)' },
  { name: 'Delta', required: false, description: 'Delta wave power' },
  { name: 'Theta', required: false, description: 'Theta wave power' },
  { name: 'Low Alpha', required: false, description: 'Low alpha wave power' },
  { name: 'High Alpha', required: false, description: 'High alpha wave power' },
  { name: 'Low Beta', required: false, description: 'Low beta wave power' },
  { name: 'High Beta', required: false, description: 'High beta wave power' },
  { name: 'Low Gamma', required: false, description: 'Low gamma wave power' },
  { name: 'High Gamma', required: false, description: 'High gamma wave power' },
];

export default function Help() {
  return (
    <Box sx={{ width: '100%', maxWidth: { sm: '100%', md: '900px' } }}>
      <Typography component="h2" variant="h6" sx={{ mb: 2 }}>
        Help & Documentation
      </Typography>

      {/* Getting Started */}
      <Accordion defaultExpanded>
        <AccordionSummary expandIcon={<ExpandMore />}>
          <Stack direction="row" spacing={1} alignItems="center">
            <CloudUpload color="primary" />
            <Typography variant="subtitle1" fontWeight="medium">Getting Started</Typography>
          </Stack>
        </AccordionSummary>
        <AccordionDetails>
          <Typography paragraph>
            BCI Playback helps you visualize and analyze brain-computer interface recordings from EEG devices like NeuroSky MindWave.
          </Typography>

          <Typography variant="subtitle2" gutterBottom fontWeight="medium">
            How to Upload Data:
          </Typography>
          <List dense>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText primary="Click 'Upload CSV' in the sidebar" />
            </ListItem>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText primary="Select your BCI recording file (.csv)" />
            </ListItem>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText primary="Files with or without headers are supported" />
            </ListItem>
          </List>

          <Box sx={{ mt: 2, p: 2, bgcolor: 'action.hover', borderRadius: 1 }}>
            <Stack direction="row" spacing={1} alignItems="flex-start">
              <Info color="info" fontSize="small" />
              <Typography variant="body2">
                Sessions are automatically saved when you upload files. You can compare up to 10 saved sessions in the Compare page.
              </Typography>
            </Stack>
          </Box>
        </AccordionDetails>
      </Accordion>

      {/* Understanding BCI Metrics */}
      <Accordion>
        <AccordionSummary expandIcon={<ExpandMore />}>
          <Stack direction="row" spacing={1} alignItems="center">
            <Psychology color="primary" />
            <Typography variant="subtitle1" fontWeight="medium">Understanding BCI Metrics</Typography>
          </Stack>
        </AccordionSummary>
        <AccordionDetails>
          <Typography variant="subtitle2" gutterBottom fontWeight="medium">
            Attention (0-100)
          </Typography>
          <Typography paragraph>
            Measures your focus and concentration level. Higher values indicate stronger focus on a specific task or thought.
            Scores above 60 typically indicate good concentration, while scores above 80 represent intense focus.
          </Typography>

          <Typography variant="subtitle2" gutterBottom fontWeight="medium">
            Meditation (0-100)
          </Typography>
          <Typography paragraph>
            Measures mental calmness and relaxation. Higher values indicate a more relaxed, peaceful mental state.
            Scores above 60 suggest good relaxation, while scores above 80 indicate deep meditative states.
          </Typography>

          <Typography variant="subtitle2" gutterBottom fontWeight="medium">
            Signal Quality
          </Typography>
          <Typography paragraph>
            Indicates electrode contact quality. A value of 0 means optimal contact, while 200 indicates no contact.
            For accurate readings, ensure the sensor is properly positioned on the forehead.
          </Typography>

          <Box sx={{ mt: 2, p: 2, bgcolor: 'warning.main', borderRadius: 1, color: 'warning.contrastText' }}>
            <Stack direction="row" spacing={1} alignItems="flex-start">
              <Warning fontSize="small" />
              <Typography variant="body2">
                Poor signal quality (high values) will result in unreliable Attention and Meditation readings.
                Ensure good electrode contact before recording.
              </Typography>
            </Stack>
          </Box>
        </AccordionDetails>
      </Accordion>

      {/* Brainwave Bands */}
      <Accordion>
        <AccordionSummary expandIcon={<ExpandMore />}>
          <Stack direction="row" spacing={1} alignItems="center">
            <Speed color="primary" />
            <Typography variant="subtitle1" fontWeight="medium">Brainwave Bands Explained</Typography>
          </Stack>
        </AccordionSummary>
        <AccordionDetails>
          <Typography paragraph>
            Your brain produces electrical patterns at different frequencies, each associated with different mental states:
          </Typography>

          <TableContainer component={Paper} variant="outlined">
            <Table size="small">
              <TableHead>
                <TableRow>
                  <TableCell>Band</TableCell>
                  <TableCell>Frequency</TableCell>
                  <TableCell>Mental State</TableCell>
                  <TableCell>Description</TableCell>
                </TableRow>
              </TableHead>
              <TableBody>
                {brainwaveData.map((wave) => (
                  <TableRow key={wave.name}>
                    <TableCell>
                      <Chip
                        label={wave.name}
                        size="small"
                        sx={{ bgcolor: wave.color, color: 'white', fontWeight: 'medium' }}
                      />
                    </TableCell>
                    <TableCell>{wave.range}</TableCell>
                    <TableCell>{wave.state}</TableCell>
                    <TableCell>
                      <Typography variant="body2">{wave.description}</Typography>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </TableContainer>
        </AccordionDetails>
      </Accordion>

      {/* Keyboard Shortcuts */}
      <Accordion>
        <AccordionSummary expandIcon={<ExpandMore />}>
          <Stack direction="row" spacing={1} alignItems="center">
            <Keyboard color="primary" />
            <Typography variant="subtitle1" fontWeight="medium">Keyboard Shortcuts</Typography>
          </Stack>
        </AccordionSummary>
        <AccordionDetails>
          <Typography paragraph>
            Use these keyboard shortcuts on the Playback page for quick control:
          </Typography>

          <TableContainer component={Paper} variant="outlined">
            <Table size="small">
              <TableHead>
                <TableRow>
                  <TableCell>Key</TableCell>
                  <TableCell>Action</TableCell>
                </TableRow>
              </TableHead>
              <TableBody>
                {keyboardShortcuts.map((shortcut) => (
                  <TableRow key={shortcut.key}>
                    <TableCell>
                      <Chip
                        label={shortcut.key}
                        size="small"
                        variant="outlined"
                        sx={{ fontFamily: 'monospace', fontWeight: 'bold' }}
                      />
                    </TableCell>
                    <TableCell>{shortcut.action}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </TableContainer>
        </AccordionDetails>
      </Accordion>

      {/* App Pages */}
      <Accordion>
        <AccordionSummary expandIcon={<ExpandMore />}>
          <Stack direction="row" spacing={1} alignItems="center">
            <Analytics color="primary" />
            <Typography variant="subtitle1" fontWeight="medium">App Pages</Typography>
          </Stack>
        </AccordionSummary>
        <AccordionDetails>
          <Typography variant="subtitle2" gutterBottom fontWeight="medium">
            Overview
          </Typography>
          <Typography paragraph>
            Dashboard showing session statistics, data table, and quick metrics at a glance.
          </Typography>

          <Divider sx={{ my: 2 }} />

          <Typography variant="subtitle2" gutterBottom fontWeight="medium">
            Playback
          </Typography>
          <Typography paragraph>
            Replay your BCI session in real-time with animated charts and gauges.
            Control playback speed from 0.5x to 4x, and use the seek bar to jump to any point in the recording.
          </Typography>

          <Divider sx={{ my: 2 }} />

          <Typography variant="subtitle2" gutterBottom fontWeight="medium">
            Analytics
          </Typography>
          <Typography paragraph>
            Deep analysis of your session including statistical summaries, focus zone detection,
            session quality scoring, and detailed brainwave breakdowns.
          </Typography>

          <Divider sx={{ my: 2 }} />

          <Typography variant="subtitle2" gutterBottom fontWeight="medium">
            Compare
          </Typography>
          <Typography paragraph>
            Compare any two saved sessions side-by-side. See overlay charts and metrics comparison
            to track your progress over time. Sessions are automatically saved when uploaded (max 10).
          </Typography>
        </AccordionDetails>
      </Accordion>

      {/* Session Comparison */}
      <Accordion>
        <AccordionSummary expandIcon={<ExpandMore />}>
          <Stack direction="row" spacing={1} alignItems="center">
            <Compare color="primary" />
            <Typography variant="subtitle1" fontWeight="medium">Session Comparison</Typography>
          </Stack>
        </AccordionSummary>
        <AccordionDetails>
          <Typography paragraph>
            The Compare feature helps you track progress across multiple BCI sessions:
          </Typography>

          <List dense>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText
                primary="Automatic Session Saving"
                secondary="Each uploaded file is saved automatically (up to 10 sessions, 1000 data points each)"
              />
            </ListItem>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText
                primary="Side-by-Side Metrics"
                secondary="Compare average Attention, Meditation, stability, and focus zone time"
              />
            </ListItem>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText
                primary="Overlay Charts"
                secondary="Visualize two sessions on the same chart (normalized for different lengths)"
              />
            </ListItem>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText
                primary="Winner Determination"
                secondary="See which session performed better in each metric"
              />
            </ListItem>
          </List>
        </AccordionDetails>
      </Accordion>

      {/* CSV Format */}
      <Accordion>
        <AccordionSummary expandIcon={<ExpandMore />}>
          <Stack direction="row" spacing={1} alignItems="center">
            <CloudUpload color="primary" />
            <Typography variant="subtitle1" fontWeight="medium">CSV File Format</Typography>
          </Stack>
        </AccordionSummary>
        <AccordionDetails>
          <Typography paragraph>
            The app accepts CSV files with or without headers. If no headers are present,
            columns are mapped to the standard BCI format automatically.
          </Typography>

          <TableContainer component={Paper} variant="outlined">
            <Table size="small">
              <TableHead>
                <TableRow>
                  <TableCell>Column</TableCell>
                  <TableCell>Required</TableCell>
                  <TableCell>Description</TableCell>
                </TableRow>
              </TableHead>
              <TableBody>
                {csvColumns.map((col) => (
                  <TableRow key={col.name}>
                    <TableCell>
                      <Typography variant="body2" fontFamily="monospace">{col.name}</Typography>
                    </TableCell>
                    <TableCell>
                      <Chip
                        label={col.required ? 'Required' : 'Optional'}
                        size="small"
                        color={col.required ? 'primary' : 'default'}
                        variant={col.required ? 'filled' : 'outlined'}
                      />
                    </TableCell>
                    <TableCell>{col.description}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </TableContainer>

          <Box sx={{ mt: 2, p: 2, bgcolor: 'action.hover', borderRadius: 1 }}>
            <Typography variant="subtitle2" gutterBottom>Example CSV (with headers):</Typography>
            <Typography variant="body2" fontFamily="monospace" sx={{ whiteSpace: 'pre-wrap' }}>
              Timestamp,Signal,Attention,Meditation,Delta,Theta,...{'\n'}
              1730205489152,0,23,66,330784,123344,...
            </Typography>
          </Box>

          <Box sx={{ mt: 2, p: 2, bgcolor: 'action.hover', borderRadius: 1 }}>
            <Typography variant="subtitle2" gutterBottom>Example CSV (without headers):</Typography>
            <Typography variant="body2" fontFamily="monospace" sx={{ whiteSpace: 'pre-wrap' }}>
              1730205489152,0,23,66,330784,123344,...{'\n'}
              1730205490051,0,47,51,36791,21528,...
            </Typography>
          </Box>
        </AccordionDetails>
      </Accordion>

      {/* Tips */}
      <Accordion>
        <AccordionSummary expandIcon={<ExpandMore />}>
          <Stack direction="row" spacing={1} alignItems="center">
            <Info color="primary" />
            <Typography variant="subtitle1" fontWeight="medium">Tips for Better Recordings</Typography>
          </Stack>
        </AccordionSummary>
        <AccordionDetails>
          <List dense>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText
                primary="Ensure Good Contact"
                secondary="Clean your forehead and the electrode. Adjust headset until signal quality shows 0."
              />
            </ListItem>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText
                primary="Minimize Movement"
                secondary="Muscle movements create artifacts. Stay still during recording for cleaner data."
              />
            </ListItem>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText
                primary="Reduce Electrical Interference"
                secondary="Move away from electronics, fluorescent lights, and power cables."
              />
            </ListItem>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText
                primary="Relax Your Face"
                secondary="Eye blinks and jaw clenching affect readings. Keep facial muscles relaxed."
              />
            </ListItem>
            <ListItem>
              <ListItemIcon><CheckCircle color="success" fontSize="small" /></ListItemIcon>
              <ListItemText
                primary="Consistent Environment"
                secondary="For accurate comparisons, record in similar conditions each time."
              />
            </ListItem>
          </List>
        </AccordionDetails>
      </Accordion>
    </Box>
  );
}
