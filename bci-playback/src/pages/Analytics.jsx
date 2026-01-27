import { Line } from "react-chartjs-2";
import Grid from '@mui/material/Grid2';
import {
    Chart as ChartJS,
    CategoryScale,
    LinearScale,
    PointElement,
    LineElement,
    Title,
    Tooltip,
    Legend,
} from "chart.js";
import { Box, Card, CardContent, Stack, Typography } from "@mui/material";
import { useBCIStore } from "../stores/useBCIStore";
import EmptyState from "../components/common/EmptyState";
import LoadingSpinner from "../components/common/LoadingSpinner";
import StatisticalSummary from "../components/analytics/StatisticalSummary";
import FocusZones from "../components/analytics/FocusZones";
import { BCI_COLUMNS, BRAINWAVE_COLORS, METRIC_COLORS, createDatasetConfig } from "../constants/brainwaves";

ChartJS.register(
    CategoryScale,
    LinearScale,
    PointElement,
    LineElement,
    Title,
    Tooltip,
    Legend
);

export default function Analytics() {
    // Subscribe to Zustand store
    const { data, isLoading } = useBCIStore();

    // Loading state
    if (isLoading) {
        return <LoadingSpinner message="Preparing analytics..." />;
    }

    // Empty state
    if (data.length === 0) {
        return (
            <Box>
                <Typography component="h2" variant="h6" sx={{ mb: 2 }}>
                    Analytics
                </Typography>
                <EmptyState
                    title="No Data to Analyze"
                    message="Upload a BCI recording to view detailed analytics and brainwave visualizations."
                />
            </Box>
        );
    }

    // Process data to extract time labels
    const timeLabels = data.map((item) => item.time);

    // Chart.js data configuration - using constants instead of hardcoded strings
    const attentionChartData = {
        labels: timeLabels,
        datasets: [
            {
                ...createDatasetConfig(BCI_COLUMNS.ATTENTION, METRIC_COLORS[BCI_COLUMNS.ATTENTION]),
                data: data.map((item) => item[BCI_COLUMNS.ATTENTION]),
            },
        ],
    };

    const meditationChartData = {
        labels: timeLabels,
        datasets: [
            {
                ...createDatasetConfig(BCI_COLUMNS.MEDITATION, METRIC_COLORS[BCI_COLUMNS.MEDITATION]),
                data: data.map((item) => item[BCI_COLUMNS.MEDITATION]),
            },
        ],
    };

    const wavesChartData = {
        labels: timeLabels,
        datasets: [
            {
                ...createDatasetConfig(BCI_COLUMNS.LOW_GAMMA, BRAINWAVE_COLORS[BCI_COLUMNS.LOW_GAMMA]),
                data: data.map((item) => item[BCI_COLUMNS.LOW_GAMMA]),
            },
            {
                ...createDatasetConfig(BCI_COLUMNS.LOW_BETA, BRAINWAVE_COLORS[BCI_COLUMNS.LOW_BETA]),
                data: data.map((item) => item[BCI_COLUMNS.LOW_BETA]),
            },
            {
                ...createDatasetConfig(BCI_COLUMNS.LOW_ALPHA, BRAINWAVE_COLORS[BCI_COLUMNS.LOW_ALPHA]),
                data: data.map((item) => item[BCI_COLUMNS.LOW_ALPHA]),
            },
            {
                ...createDatasetConfig(BCI_COLUMNS.THETA, BRAINWAVE_COLORS[BCI_COLUMNS.THETA]),
                data: data.map((item) => item[BCI_COLUMNS.THETA]),
            },
            {
                ...createDatasetConfig(BCI_COLUMNS.DELTA, BRAINWAVE_COLORS[BCI_COLUMNS.DELTA]),
                data: data.map((item) => item[BCI_COLUMNS.DELTA]),
            },
        ],
    };

    // Chart.js options
    const chartOptions = {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
            mode: 'index',
            intersect: false,
        },
        plugins: {
            legend: {
                display: true,
                position: "top",
            },
            tooltip: {
                enabled: true,
                backgroundColor: 'rgba(0, 0, 0, 0.8)',
                titleFont: { size: 14 },
                bodyFont: { size: 12 },
                padding: 12,
                cornerRadius: 8,
            },
        },
        scales: {
            x: {
                title: {
                    display: true,
                    text: "Time",
                },
                grid: {
                    display: false,
                },
            },
            y: {
                title: {
                    display: true,
                    text: "Value",
                },
                beginAtZero: true,
                grid: {
                    color: 'rgba(128, 128, 128, 0.2)',
                },
            },
        },
    };

    return (
        <Box sx={{ width: '100%', maxWidth: { sm: '100%', md: '1700px' } }}>
            <Typography component="h2" variant="h6" sx={{ mb: 2 }}>
                Analytics
            </Typography>

            {/* Statistical Summary Section */}
            <StatisticalSummary />

            {/* Focus Zones Analysis */}
            <FocusZones />

            {/* Charts Section */}
            <Typography variant="h6" gutterBottom>
                Time Series Charts
            </Typography>
            <Stack spacing={2}>
                <Grid container spacing={2}>
                    <Grid size={{ xs: 12, md: 6 }}>
                        <Card variant="outlined" sx={{ flexGrow: 1 }}>
                            <CardContent>
                                <Typography variant="subtitle2" gutterBottom>
                                    Attention Over Time
                                </Typography>
                                <Box height={300}>
                                    <Line data={attentionChartData} options={chartOptions} />
                                </Box>
                            </CardContent>
                        </Card>
                    </Grid>
                    <Grid size={{ xs: 12, md: 6 }}>
                        <Card variant="outlined" sx={{ flexGrow: 1 }}>
                            <CardContent>
                                <Typography variant="subtitle2" gutterBottom>
                                    Meditation Over Time
                                </Typography>
                                <Box height={300}>
                                    <Line data={meditationChartData} options={chartOptions} />
                                </Box>
                            </CardContent>
                        </Card>
                    </Grid>
                </Grid>
                <Grid container spacing={2}>
                    <Grid size={{ xs: 12 }}>
                        <Card variant="outlined" sx={{ flexGrow: 1 }}>
                            <CardContent>
                                <Typography variant="subtitle2" gutterBottom>
                                    Brainwaves Over Time
                                </Typography>
                                <Box height={400}>
                                    <Line data={wavesChartData} options={chartOptions} />
                                </Box>
                            </CardContent>
                        </Card>
                    </Grid>
                </Grid>
            </Stack>
        </Box>
    );
}
