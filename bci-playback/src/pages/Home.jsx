import { Box, Stack, Typography } from "@mui/material";
import Grid from '@mui/material/Grid2';
import StatCard from "../components/StatCard";
import DataTable from "../components/DataTable";
import EmptyState from "../components/common/EmptyState";
import LoadingSpinner from "../components/common/LoadingSpinner";
import { useBCIStore } from "../stores/useBCIStore";

export default function Home() {
    // Subscribe to Zustand store
    const { data, columns, isLoading, getMetrics } = useBCIStore();
    const metrics = getMetrics();

    // Loading state
    if (isLoading) {
        return <LoadingSpinner message="Processing BCI data..." />;
    }

    // Empty state
    if (data.length === 0) {
        return (
            <Box sx={{ width: '100%', maxWidth: { sm: '100%', md: '1700px' } }}>
                <Typography component="h2" variant="h6" sx={{ mb: 2 }}>
                    Overview
                </Typography>
                <EmptyState
                    title="Welcome to BCI Playback"
                    message="Upload a CSV file from your BCI device to visualize and analyze your brainwave data."
                />
            </Box>
        );
    }

    const stats = [
        {
            title: "Session Duration",
            value: metrics.sessionDuration > 0 ? `${metrics.sessionDuration} Minutes` : "< 1 Minute"
        },
        { title: "Total Data Points", value: `${metrics.totalDataPoints}` },
        { title: "Avg Attention", value: `${metrics.avgAttention}%` },
        { title: "Avg Meditation", value: `${metrics.avgMeditation}%` },
    ];

    return (
        <Box sx={{ width: '100%', maxWidth: { sm: '100%', md: '1700px' } }}>
            <Typography component="h2" variant="h6" sx={{ mb: 2 }}>
                Overview
            </Typography>
            <Stack gap={2}>
                <Grid container spacing={2}>
                    {stats.map((stat, index) => (
                        <Grid key={index} size={{ xs: 12, sm: 6, lg: 3 }}>
                            <StatCard title={stat.title} value={stat.value} />
                        </Grid>
                    ))}
                </Grid>
                <DataTable data={data} columns={columns} />
            </Stack>
        </Box>
    );
}
