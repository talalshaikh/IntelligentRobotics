import { Card, CardContent, Typography } from "@mui/material";

export default function StatCard({ title, value }) {
    return (
        <Card variant="outlined" sx={{ flexGrow: 1 }}>
            <CardContent>
                {/* <Typography component="h3" variant="h5" gutterBottom>
                    {title}
                </Typography> */}
                <Typography component="h2" variant="subtitle2" gutterBottom>
                    {title}
                </Typography>
                <Typography variant="h4" component="p">
                    {value}
                </Typography>
            </CardContent>
        </Card>
    )
}