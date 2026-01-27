import React from 'react';
import { Box, Typography, Button, Card, CardContent } from '@mui/material';
import ErrorOutlineIcon from '@mui/icons-material/ErrorOutline';

class ErrorBoundary extends React.Component {
  constructor(props) {
    super(props);
    this.state = { hasError: false, error: null, errorInfo: null };
  }

  static getDerivedStateFromError(error) {
    return { hasError: true, error };
  }

  componentDidCatch(error, errorInfo) {
    this.setState({ errorInfo });
    console.error('ErrorBoundary caught:', error, errorInfo);
  }

  handleReset = () => {
    this.setState({ hasError: false, error: null, errorInfo: null });
  };

  render() {
    if (this.state.hasError) {
      return (
        <Box
          display="flex"
          justifyContent="center"
          alignItems="center"
          minHeight="100vh"
          p={3}
        >
          <Card sx={{ maxWidth: 500 }}>
            <CardContent>
              <Box display="flex" alignItems="center" gap={2} mb={2}>
                <ErrorOutlineIcon color="error" sx={{ fontSize: 40 }} />
                <Typography variant="h5">Something went wrong</Typography>
              </Box>

              <Typography variant="body2" color="text.secondary" mb={2}>
                {this.state.error?.message || 'An unexpected error occurred while rendering the application.'}
              </Typography>

              {import.meta.env.DEV && this.state.errorInfo && (
                <Box
                  component="pre"
                  sx={{
                    fontSize: '0.75rem',
                    overflow: 'auto',
                    maxHeight: 200,
                    bgcolor: 'grey.900',
                    p: 1,
                    borderRadius: 1,
                    mb: 2
                  }}
                >
                  {this.state.errorInfo.componentStack}
                </Box>
              )}

              <Box display="flex" gap={2}>
                <Button
                  variant="contained"
                  onClick={() => window.location.reload()}
                >
                  Reload Application
                </Button>
                <Button
                  variant="outlined"
                  onClick={this.handleReset}
                >
                  Try Again
                </Button>
              </Box>
            </CardContent>
          </Card>
        </Box>
      );
    }

    return this.props.children;
  }
}

export default ErrorBoundary;
