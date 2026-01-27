import { useMemo } from 'react';
import { Box, CssBaseline } from "@mui/material";
import { ThemeProvider } from '@mui/material/styles';
import { BrowserRouter as Router, Routes, Route } from 'react-router-dom';

import SideMenu from "./components/SideMenu";
import MobileNav from "./components/layout/MobileNav";
import Home from "./pages/Home";
import Playback from "./pages/Playback";
import Analytics from "./pages/Analytics";
import Compare from "./pages/Compare";
import Help from "./pages/Help";
import ErrorBoundary from "./components/common/ErrorBoundary";

import { useThemeStore } from './stores/useThemeStore';
import { lightTheme, darkTheme } from './theme';

export default function Dashboard() {
  const { mode } = useThemeStore();

  // Memoize theme to prevent unnecessary re-renders
  const theme = useMemo(() => (mode === 'light' ? lightTheme : darkTheme), [mode]);

  return (
    <ThemeProvider theme={theme}>
      <CssBaseline />
      <ErrorBoundary>
        <Router>
          <Box sx={{ display: 'flex', minHeight: '100vh' }}>
            {/* Desktop Sidebar */}
            <SideMenu />

            {/* Mobile Navigation */}
            <MobileNav />

            {/* Main content */}
            <Box
              component="main"
              sx={{
                flexGrow: 1,
                overflow: 'auto',
                p: 2,
                pb: { xs: 8, md: 2 },
              }}
            >
              <Routes>
                <Route path="/" element={<Home />} />
                <Route path="/playback" element={<Playback />} />
                <Route path="/analytics" element={<Analytics />} />
                <Route path="/compare" element={<Compare />} />
                <Route path="/help" element={<Help />} />
              </Routes>
            </Box>
          </Box>
        </Router>
      </ErrorBoundary>
    </ThemeProvider>
  );
}
