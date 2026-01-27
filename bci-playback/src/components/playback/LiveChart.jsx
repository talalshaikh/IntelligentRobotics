import { useMemo } from 'react';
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
  Filler,
} from 'chart.js';
import { Box, Card, CardContent, Typography } from '@mui/material';
import { usePlaybackStore } from '../../stores/usePlaybackStore';
import { useBCIStore } from '../../stores/useBCIStore';
import { BCI_COLUMNS, METRIC_COLORS } from '../../constants/brainwaves';

ChartJS.register(
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  Title,
  Tooltip,
  Legend,
  Filler
);

export default function LiveChart() {
  const { data } = useBCIStore();
  const { currentIndex } = usePlaybackStore();

  // Get data up to current playback position
  const visibleData = useMemo(() => {
    return data.slice(0, currentIndex + 1);
  }, [data, currentIndex]);

  // Chart configuration
  const chartData = useMemo(() => ({
    labels: visibleData.map((item) => item.time),
    datasets: [
      {
        label: 'Attention',
        data: visibleData.map((item) => item[BCI_COLUMNS.ATTENTION]),
        borderColor: METRIC_COLORS[BCI_COLUMNS.ATTENTION],
        backgroundColor: `${METRIC_COLORS[BCI_COLUMNS.ATTENTION]}33`,
        borderWidth: 2,
        tension: 0.4,
        pointRadius: 0,
        pointHoverRadius: 6,
        fill: true,
      },
      {
        label: 'Meditation',
        data: visibleData.map((item) => item[BCI_COLUMNS.MEDITATION]),
        borderColor: METRIC_COLORS[BCI_COLUMNS.MEDITATION],
        backgroundColor: `${METRIC_COLORS[BCI_COLUMNS.MEDITATION]}33`,
        borderWidth: 2,
        tension: 0.4,
        pointRadius: 0,
        pointHoverRadius: 6,
        fill: true,
      },
    ],
  }), [visibleData]);

  const chartOptions = useMemo(() => ({
    responsive: true,
    maintainAspectRatio: false,
    animation: {
      duration: 0, // Disable animation for smooth real-time updates
    },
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
      },
    },
    scales: {
      x: {
        display: true,
        title: {
          display: true,
          text: 'Time',
        },
        grid: {
          display: false,
        },
        ticks: {
          maxTicksLimit: 10,
        },
      },
      y: {
        display: true,
        title: {
          display: true,
          text: 'Level (%)',
        },
        min: 0,
        max: 100,
        grid: {
          color: 'rgba(128, 128, 128, 0.2)',
        },
      },
    },
  }), []);

  if (data.length === 0) return null;

  return (
    <Card variant="outlined" sx={{ mb: 2 }}>
      <CardContent>
        <Typography variant="subtitle2" gutterBottom>
          Live Attention & Meditation
        </Typography>
        <Box height={300}>
          <Line data={chartData} options={chartOptions} />
        </Box>
      </CardContent>
    </Card>
  );
}
