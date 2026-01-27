import {
  Box,
  Card,
  CardContent,
  Typography,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  Chip,
  Stack,
  LinearProgress,
} from '@mui/material';
import {
  TrendingUp,
  TrendingDown,
  TrendingFlat,
  EmojiEvents,
} from '@mui/icons-material';
import { useSessionStore } from '../../stores/useSessionStore';

// Calculate difference and trend
const getDiff = (a, b) => {
  const diff = a - b;
  return {
    value: Math.abs(diff),
    direction: diff > 0 ? 'up' : diff < 0 ? 'down' : 'same',
    percentage: b !== 0 ? Math.round((diff / b) * 100) : 0,
  };
};

const TrendIndicator = ({ diff, reverseColors = false }) => {
  if (diff.direction === 'same') {
    return <TrendingFlat color="action" />;
  }

  const isPositive = diff.direction === 'up';
  const color = reverseColors
    ? (isPositive ? 'error' : 'success')
    : (isPositive ? 'success' : 'error');

  return isPositive
    ? <TrendingUp color={color} />
    : <TrendingDown color={color} />;
};

const formatDuration = (seconds) => {
  if (seconds < 60) return `${seconds}s`;
  const minutes = Math.floor(seconds / 60);
  const secs = seconds % 60;
  return secs > 0 ? `${minutes}m ${secs}s` : `${minutes}m`;
};

export default function ComparisonMetrics() {
  const { getSelectedSessionsData } = useSessionStore();
  const selectedSessions = getSelectedSessionsData();

  if (selectedSessions.length < 2) {
    return (
      <Card variant="outlined">
        <CardContent>
          <Typography variant="h6" gutterBottom>
            Metrics Comparison
          </Typography>
          <Typography color="text.secondary">
            Select 2 sessions to see detailed metrics comparison.
          </Typography>
        </CardContent>
      </Card>
    );
  }

  const [sessionA, sessionB] = selectedSessions;
  const metricsA = sessionA.metrics;
  const metricsB = sessionB.metrics;

  // Calculate differences
  const diffs = {
    duration: getDiff(metricsA.duration, metricsB.duration),
    avgAttention: getDiff(metricsA.avgAttention, metricsB.avgAttention),
    avgMeditation: getDiff(metricsA.avgMeditation, metricsB.avgMeditation),
    maxAttention: getDiff(metricsA.maxAttention, metricsB.maxAttention),
    maxMeditation: getDiff(metricsA.maxMeditation, metricsB.maxMeditation),
    dataPoints: getDiff(metricsA.dataPoints, metricsB.dataPoints),
  };

  // Determine winner for each metric
  const getWinner = (aVal, bVal, higherIsBetter = true) => {
    if (aVal === bVal) return 'tie';
    if (higherIsBetter) return aVal > bVal ? 'A' : 'B';
    return aVal < bVal ? 'A' : 'B';
  };

  const metrics = [
    {
      label: 'Duration',
      a: formatDuration(metricsA.duration),
      b: formatDuration(metricsB.duration),
      diff: diffs.duration,
      winner: getWinner(metricsA.duration, metricsB.duration),
    },
    {
      label: 'Data Points',
      a: metricsA.dataPoints,
      b: metricsB.dataPoints,
      diff: diffs.dataPoints,
      winner: getWinner(metricsA.dataPoints, metricsB.dataPoints),
    },
    {
      label: 'Avg Attention',
      a: `${metricsA.avgAttention}%`,
      b: `${metricsB.avgAttention}%`,
      diff: diffs.avgAttention,
      winner: getWinner(metricsA.avgAttention, metricsB.avgAttention),
      isKey: true,
    },
    {
      label: 'Max Attention',
      a: `${metricsA.maxAttention}%`,
      b: `${metricsB.maxAttention}%`,
      diff: diffs.maxAttention,
      winner: getWinner(metricsA.maxAttention, metricsB.maxAttention),
    },
    {
      label: 'Avg Meditation',
      a: `${metricsA.avgMeditation}%`,
      b: `${metricsB.avgMeditation}%`,
      diff: diffs.avgMeditation,
      winner: getWinner(metricsA.avgMeditation, metricsB.avgMeditation),
      isKey: true,
    },
    {
      label: 'Max Meditation',
      a: `${metricsA.maxMeditation}%`,
      b: `${metricsB.maxMeditation}%`,
      diff: diffs.maxMeditation,
      winner: getWinner(metricsA.maxMeditation, metricsB.maxMeditation),
    },
  ];

  // Count wins
  const winsA = metrics.filter(m => m.winner === 'A').length;
  const winsB = metrics.filter(m => m.winner === 'B').length;
  const overallWinner = winsA > winsB ? 'A' : winsB > winsA ? 'B' : 'tie';

  return (
    <Card variant="outlined">
      <CardContent>
        <Typography variant="h6" gutterBottom>
          Metrics Comparison
        </Typography>

        {/* Overall Winner Banner */}
        <Box
          sx={{
            p: 2,
            mb: 2,
            borderRadius: 2,
            bgcolor: overallWinner === 'tie' ? 'action.hover' :
              overallWinner === 'A' ? 'primary.dark' : 'secondary.dark',
            color: 'white',
            textAlign: 'center',
          }}
        >
          <Stack direction="row" spacing={1} justifyContent="center" alignItems="center">
            <EmojiEvents />
            <Typography variant="h6">
              {overallWinner === 'tie'
                ? "It's a Tie!"
                : `Session ${overallWinner} Wins!`}
            </Typography>
            <EmojiEvents />
          </Stack>
          <Typography variant="body2" sx={{ opacity: 0.9 }}>
            {overallWinner === 'tie'
              ? 'Both sessions performed equally'
              : `${overallWinner === 'A' ? sessionA.fileName : sessionB.fileName} outperformed in ${Math.max(winsA, winsB)} of ${metrics.length} metrics`}
          </Typography>
        </Box>

        {/* Session Headers */}
        <Box display="flex" gap={2} mb={2}>
          <Box flex={1} p={1.5} borderRadius={1} bgcolor="primary.dark" color="white">
            <Typography variant="subtitle2">Session A</Typography>
            <Typography variant="body2" noWrap>{sessionA.fileName}</Typography>
            <Chip label={`${winsA} wins`} size="small" sx={{ mt: 0.5, bgcolor: 'primary.light' }} />
          </Box>
          <Box flex={1} p={1.5} borderRadius={1} bgcolor="secondary.dark" color="white">
            <Typography variant="subtitle2">Session B</Typography>
            <Typography variant="body2" noWrap>{sessionB.fileName}</Typography>
            <Chip label={`${winsB} wins`} size="small" sx={{ mt: 0.5, bgcolor: 'secondary.light' }} />
          </Box>
        </Box>

        {/* Metrics Table */}
        <TableContainer>
          <Table size="small">
            <TableHead>
              <TableRow>
                <TableCell>Metric</TableCell>
                <TableCell align="center">Session A</TableCell>
                <TableCell align="center">Session B</TableCell>
                <TableCell align="center">Difference</TableCell>
              </TableRow>
            </TableHead>
            <TableBody>
              {metrics.map((metric) => (
                <TableRow
                  key={metric.label}
                  sx={{
                    bgcolor: metric.isKey ? 'action.hover' : 'transparent',
                  }}
                >
                  <TableCell>
                    <Typography
                      variant="body2"
                      fontWeight={metric.isKey ? 'bold' : 'normal'}
                    >
                      {metric.label}
                    </Typography>
                  </TableCell>
                  <TableCell align="center">
                    <Box display="flex" alignItems="center" justifyContent="center" gap={0.5}>
                      {metric.winner === 'A' && <EmojiEvents fontSize="small" color="warning" />}
                      <Typography
                        fontWeight={metric.winner === 'A' ? 'bold' : 'normal'}
                        color={metric.winner === 'A' ? 'primary.main' : 'text.primary'}
                      >
                        {metric.a}
                      </Typography>
                    </Box>
                  </TableCell>
                  <TableCell align="center">
                    <Box display="flex" alignItems="center" justifyContent="center" gap={0.5}>
                      {metric.winner === 'B' && <EmojiEvents fontSize="small" color="warning" />}
                      <Typography
                        fontWeight={metric.winner === 'B' ? 'bold' : 'normal'}
                        color={metric.winner === 'B' ? 'secondary.main' : 'text.primary'}
                      >
                        {metric.b}
                      </Typography>
                    </Box>
                  </TableCell>
                  <TableCell align="center">
                    <Box display="flex" alignItems="center" justifyContent="center" gap={0.5}>
                      <TrendIndicator diff={metric.diff} />
                      <Typography variant="body2">
                        {metric.diff.value > 0 && `${metric.diff.percentage > 0 ? '+' : ''}${metric.diff.percentage}%`}
                      </Typography>
                    </Box>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </TableContainer>

        {/* Visual Comparison Bars */}
        <Box mt={3}>
          <Typography variant="subtitle2" gutterBottom>
            Visual Comparison
          </Typography>

          <Stack spacing={2}>
            {/* Attention Comparison */}
            <Box>
              <Typography variant="caption" color="text.secondary">
                Average Attention
              </Typography>
              <Box display="flex" gap={1} alignItems="center">
                <Box flex={1}>
                  <LinearProgress
                    variant="determinate"
                    value={metricsA.avgAttention}
                    sx={{ height: 12, borderRadius: 6 }}
                    color="primary"
                  />
                </Box>
                <Typography variant="caption" minWidth={40}>
                  {metricsA.avgAttention}%
                </Typography>
              </Box>
              <Box display="flex" gap={1} alignItems="center" mt={0.5}>
                <Box flex={1}>
                  <LinearProgress
                    variant="determinate"
                    value={metricsB.avgAttention}
                    sx={{ height: 12, borderRadius: 6 }}
                    color="secondary"
                  />
                </Box>
                <Typography variant="caption" minWidth={40}>
                  {metricsB.avgAttention}%
                </Typography>
              </Box>
            </Box>

            {/* Meditation Comparison */}
            <Box>
              <Typography variant="caption" color="text.secondary">
                Average Meditation
              </Typography>
              <Box display="flex" gap={1} alignItems="center">
                <Box flex={1}>
                  <LinearProgress
                    variant="determinate"
                    value={metricsA.avgMeditation}
                    sx={{ height: 12, borderRadius: 6 }}
                    color="primary"
                  />
                </Box>
                <Typography variant="caption" minWidth={40}>
                  {metricsA.avgMeditation}%
                </Typography>
              </Box>
              <Box display="flex" gap={1} alignItems="center" mt={0.5}>
                <Box flex={1}>
                  <LinearProgress
                    variant="determinate"
                    value={metricsB.avgMeditation}
                    sx={{ height: 12, borderRadius: 6 }}
                    color="secondary"
                  />
                </Box>
                <Typography variant="caption" minWidth={40}>
                  {metricsB.avgMeditation}%
                </Typography>
              </Box>
            </Box>
          </Stack>
        </Box>
      </CardContent>
    </Card>
  );
}
