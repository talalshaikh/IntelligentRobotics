import { Card, CardContent, Typography } from "@mui/material";
import { DataGrid } from "@mui/x-data-grid";

export default function DataTable({ data, columns }) {
    // Ensure columns are trimmed and formatted
    const formattedColumns = columns.map(column => ({
        field: column,
        flex: 1 // Adjust column width dynamically
    }));

    // Ensure rows have a unique `id` field
    const formattedRows = data.map((row, index) => ({ id: index, ...row }));

    return (
        formattedRows.length > 0 ? (
            <Card variant="outlined" sx={{ width: '100%' }}>
                <CardContent>
                    <Typography component="h2" variant="subtitle2" gutterBottom>
                        Details
                    </Typography>
                    <DataGrid
                        rows={data.map((row, index) => ({ id: index, ...row }))}
                        columns={formattedColumns}
                        pageSize={10}
                        rowsPerPageOptions={[10, 25, 50]}
                    />
                </CardContent>
            </Card>
        ) : (
            <Typography variant="body1" color="text.secondary">
                No data available to display.
            </Typography>
        )
    );
}
