import { styled } from '@mui/material/styles';
import Stack from '@mui/material/Stack';
import Button from '@mui/material/Button';
import Box from '@mui/material/Box';
import CloudUploadIcon from '@mui/icons-material/CloudUpload';
import Papa from 'papaparse';
import { Typography, CircularProgress } from '@mui/material';
import { useBCIStore } from '../stores/useBCIStore';
import { useSessionStore } from '../stores/useSessionStore';

// Default headers for BCI data when CSV has no header row
const DEFAULT_BCI_HEADERS = [
    'Timestamp', 'Signal', 'Attention', 'Meditation',
    'Delta', 'Theta', 'Low Alpha', 'High Alpha',
    'Low Beta', 'High Beta', 'Low Gamma', 'High Gamma'
];

const VisuallyHiddenInput = styled('input')({
    clip: 'rect(0 0 0 0)',
    clipPath: 'inset(50%)',
    height: 1,
    overflow: 'hidden',
    position: 'absolute',
    bottom: 0,
    left: 0,
    whiteSpace: 'nowrap',
    width: 1,
});

// Check if first row looks like headers (contains non-numeric text)
const hasHeaderRow = (firstRow) => {
    if (!firstRow || firstRow.length === 0) return false;
    // If first cell is not a valid number, assume it's a header
    const firstValue = String(firstRow[0]).trim();
    return isNaN(Number(firstValue)) || firstValue === '';
};

export default function InputFileUpload() {
    // Use Zustand stores
    const { fileName, isLoading, error, setFileData, setLoading, setError } = useBCIStore();
    const { addSession } = useSessionStore();

    const handleFileUpload = (event) => {
        const file = event.target.files[0];
        if (file) {
            setLoading(true);

            // First pass: check if file has headers
            Papa.parse(file, {
                header: false,
                preview: 1, // Only read first row
                complete: (preview) => {
                    const firstRow = preview.data[0];
                    const hasHeaders = hasHeaderRow(firstRow);

                    // Second pass: parse with appropriate settings
                    Papa.parse(file, {
                        header: hasHeaders,
                        dynamicTyping: true,
                        skipEmptyLines: true,
                        transformHeader: hasHeaders ? (header) => header.trim() : undefined,
                        complete: (results) => {
                            if (results.errors.length > 0) {
                                console.error('CSV parsing errors:', results.errors);
                                setError(`CSV parsing error: ${results.errors[0].message}`);
                                return;
                            }

                            if (!results.data || results.data.length === 0) {
                                setError('CSV file is empty or invalid');
                                return;
                            }

                            let data = results.data;
                            let columns;

                            if (hasHeaders) {
                                // File has headers - use them
                                columns = Object.keys(data[0]);
                            } else {
                                // No headers - convert array rows to objects with default headers
                                columns = DEFAULT_BCI_HEADERS.slice(0, data[0].length);
                                data = data.map(row => {
                                    const obj = {};
                                    columns.forEach((col, i) => {
                                        obj[col] = row[i];
                                    });
                                    return obj;
                                });
                            }

                            const formattedData = data.map((row, index) => ({
                                id: index,
                                time: new Date(row.Timestamp).toLocaleTimeString(),
                                ...row,
                            }));

                            // Set data in BCI store (for current session viewing)
                            setFileData(formattedData, file.name, columns);

                            // Save session for comparison feature
                            addSession(formattedData, file.name, columns);
                        },
                        error: (error) => {
                            console.error('Failed to parse CSV:', error);
                            setError(`Failed to parse CSV: ${error.message}`);
                        }
                    });
                }
            });
        }
    };

    return (
        <Box
            sx={{
                display: 'flex',
                mt: 'calc(var(--template-frame-height, 0px) + 4px)',
                p: 1.5,
            }}
        >
            <Stack gap={1} width="100%">
                <Button
                    component="label"
                    role={undefined}
                    variant="contained"
                    tabIndex={-1}
                    startIcon={isLoading ? <CircularProgress size={20} color="inherit" /> : <CloudUploadIcon />}
                    size="large"
                    fullWidth
                    disabled={isLoading}
                >
                    {isLoading ? 'Processing...' : 'Upload CSV'}
                    <VisuallyHiddenInput
                        type="file"
                        accept=".csv"
                        onChange={handleFileUpload}
                    />
                </Button>

                {fileName && !error && (
                    <Typography variant="subtitle2" color="success.main" noWrap>
                        Loaded: {fileName}
                    </Typography>
                )}

                {error && (
                    <Typography variant="caption" color="error">
                        {error}
                    </Typography>
                )}
            </Stack>
        </Box>
    );
}
