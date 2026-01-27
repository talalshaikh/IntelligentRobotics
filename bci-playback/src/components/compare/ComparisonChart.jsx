import { useMemo, useState } from 'react';
import { Line } from 'react-chartjs-2';
import {
  Chart as ChartJS,
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  Title,
  Tooltip,
  Legend,
} from 'chart.js';
import {
  Box,
  Card,
  CardContent,
  Typography,
  ToggleButton,
  ToggleButtonGroup,
  Stack,
} from '@mui/material';
import { useSessionStore } from '../../stores/useSessionStore';
import { BCI_COLUMNS } from '../../constants/brainwaves';

ChartJS.register(
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  Title,
  Tooltip,
  Legend
);

// Colors for Session A and Session B
const SESSION_COLORS = {
  A: {
    attention: '#E74C3C',
    meditation: '#3498DB',
    attentionBg: 'rgba(231, 76, 60, 0.2)',
    meditationBg: 'rgba(52, 152, 219, 0.2)',
  },
  B: {
    attention: '#9B59B6',
    meditation: '#1ABC9C',
    attentionBg: 'rgba(155, 89, 182, 0.2)',
    meditationBg: 'rgba(26, 188, 156, 0.2)',
  },
};

export default function ComparisonChart() {
  const { getSelectedSessionsData } = useSessionStore();
  const [metric, setMetric] = useState('attention');
  const [viewMode, setViewMode] = useState('overlay'); // 'overlay' or 'sideBySide'

  const selectedSessions = getSelectedSessionsData();

  // Normalize data to same length for overlay comparison
  const chartData = useMemo(() => {
    if (selectedSessions.length < 2) return null;

    const [sessionA, sessionB] = selectedSessions;
    const maxLength = Math.max(sessionA.data.length, sessionB.data.length);

    // Create normalized time labels (as percentages or indices)
    const labels = Array.from({ length: maxLength }, (_, i) => {
      const percentComplete = Math.round((i / (maxLength - 1)) * 100);
      return `${percentComplete}%`;
    });

    // Helper to get metric values
    const getMetricData = (session, metricKey) => {
      const columnName = metricKey === 'attention' ? BCI_COLUMNS.ATTENTION : BCI_COLUMNS.MEDITATION;
      return session.data.map(d => d[columnName]);
    };

    // Normalize data to same length by interpolation
    const normalizeData = (data, targetLength) => {
      if (data.length === targetLength) return data;
      const result = [];
      for (let i = 0; i < targetLength; i++) {
        const sourceIndex = (i / (targetLength - 1)) * (data.length - 1);
        const lowerIndex = Math.floor(sourceIndex);
        const upperIndex = Math.ceil(sourceIndex);
        const fraction = sourceIndex - lowerIndex;

        if (lowerIndex === upperIndex || upperIndex >= data.length) {
          result.push(data[lowerIndex]);
        } else {
          // Linear interpolation
          result.push(
            data[lowerIndex] * (1 - fraction) + data[upperIndex] * fraction
          );
        }
      }
      return result;
    };

    const sessionAData = normalizeData(getMetricData(sessionA, metric), maxLength);
    const sessionBData = normalizeData(getMetricData(sessionB, metric), maxLength);

    return {
      labels,
      datasets: [
        {
          label: `Session A: ${sessionA.fileName}`,
          data: sessionAData,
          borderColor: metric === 'attention' ? SESSION_COLORS.A.attention : SESSION_COLORS.A.meditation,
          backgroundColor: metric === 'attention' ? SESSION_COLORS.A.attentionBg : SESSION_COLORS.A.meditationBg,
          borderWidth: 2,
          tension: 0.4,
          pointRadius: 0,
          fill: false,
        },
        {
          label: `Session B: ${sessionB.fileName}`,
          data: sessionBData,
          borderColor: metric === 'attention' ? SESSION_COLORS.B.attention : SESSION_COLORS.B.meditation,
          backgroundColor: metric === 'attention' ? SESSION_COLORS.B.attentionBg : SESSION_COLORS.B.meditationBg,
          borderWidth: 2,
          tension: 0.4,
          pointRadius: 0,
          borderDash: [5, 5], // Dashed line for Session B
          fill: false,
        },
      ],
    };
  }, [selectedSessions, metric]);

  const chartOptions = useMemo(() => ({
    responsive: true,
    maintainAspectRatio: false,
    interaction: {
      mode: 'index',
      intersect: false,
    },
    plugins: {
      legend: {
        display: true,
        position: 'top',
      },
      tooltip: {
        enabled: true,
        backgroundColor: 'rgba(0, 0, 0, 0.8)',
        padding: 12,
        cornerRadius: 8,
        callbacks: {
          label: (context) => {
            return `${context.dataset.label}: ${Math.round(context.parsed.y)}%`;
          },
        },
      },
    },
    scales: {
      x: {
        display: true,
        title: {
          display: true,
          text: 'Session Progress',
        },
        grid: {
          display: false,
        },
        ticks: {
          maxTicksLimit: 11,
        },
      },
      y: {
        display: true,
        title: {
          display: true,
          text: metric === 'attention' ? 'Attention (%)' : 'Meditation (%)',
        },
        min: 0,
        max: 100,
        grid: {
          color: 'rgba(128, 128, 128, 0.2)',
        },
      },
    },
  }), [metric]);

  if (selectedSessions.length < 2) {
    return (
      <Card variant="outlined">
        <CardContent>
          <Typography variant="h6" gutterBottom>
            Comparison Chart
          </Typography>
          <Typography color="text.secondary">
            Select 2 sessions from the list above to compare them.
          </Typography>
        </CardContent>
      </Card>
    );
  }

  return (
    <Card variant="outlined">
      <CardContent>
        <Box display="flex" justifyContent="space-between" alignItems="center" mb={2} flexWrap="wrap" gap={1}>
          <Typography variant="h6">
            Comparison Chart
          </Typography>

          <Stack direction="row" spacing={2}>
            <ToggleButtonGroup
              value={metric}
              exclusive
              onChange={(_, value) => value && setMetric(value)}
              size="small"
            >
              <ToggleButton value="attention">
                Attention
              </ToggleButton>
              <ToggleButton value="meditation">
                Meditation
              </ToggleButton>
            </ToggleButtonGroup>
          </Stack>
        </Box>

        <Box height={350}>
          {chartData && <Line data={chartData} options={chartOptions} />}
        </Box>

        <Typography variant="caption" color="text.secondary" display="block" mt={1}>
          * Data is normalized to session progress (0-100%) for fair comparison of different length sessions.
          Session B shown with dashed line.
        </Typography>
      </CardContent>
    </Card>
  );
}
