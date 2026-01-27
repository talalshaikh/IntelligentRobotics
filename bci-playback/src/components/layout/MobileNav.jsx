import { useState } from 'react';
import {
  AppBar,
  Toolbar,
  IconButton,
  Typography,
  Box,
  SwipeableDrawer,
  List,
  ListItem,
  ListItemButton,
  ListItemIcon,
  ListItemText,
  Divider,
  BottomNavigation,
  BottomNavigationAction,
  Paper,
  Button,
  Badge,
} from '@mui/material';
import {
  Menu as MenuIcon,
  HomeRounded,
  AnalyticsRounded,
  PlayCircleOutline,
  CompareArrows,
  CloudUpload as CloudUploadIcon,
  DarkMode,
  LightMode,
  Close as CloseIcon,
  HelpRounded,
} from '@mui/icons-material';
import { useNavigate, useLocation } from 'react-router-dom';
import { useThemeStore } from '../../stores/useThemeStore';
import { useBCIStore } from '../../stores/useBCIStore';
import { useSessionStore } from '../../stores/useSessionStore';
import Papa from 'papaparse';

// Default headers for BCI data when CSV has no header row
const DEFAULT_BCI_HEADERS = [
  'Timestamp', 'Signal', 'Attention', 'Meditation',
  'Delta', 'Theta', 'Low Alpha', 'High Alpha',
  'Low Beta', 'High Beta', 'Low Gamma', 'High Gamma'
];

// Check if first row looks like headers (contains non-numeric text)
const hasHeaderRow = (firstRow) => {
  if (!firstRow || firstRow.length === 0) return false;
  const firstValue = String(firstRow[0]).trim();
  return isNaN(Number(firstValue)) || firstValue === '';
};

const navItems = [
  { label: 'Overview', icon: <HomeRounded />, path: '/' },
  { label: 'Playback', icon: <PlayCircleOutline />, path: '/playback' },
  { label: 'Analytics', icon: <AnalyticsRounded />, path: '/analytics' },
  { label: 'Compare', icon: <CompareArrows />, path: '/compare' },
];

export default function MobileNav() {
  const [drawerOpen, setDrawerOpen] = useState(false);
  const navigate = useNavigate();
  const location = useLocation();
  const { mode, toggleTheme } = useThemeStore();
  const { fileName, setFileData, setLoading, setError } = useBCIStore();
  const { sessions, addSession } = useSessionStore();

  const currentNavIndex = navItems.findIndex(item => item.path === location.pathname);

  const handleNavigation = (path) => {
    navigate(path);
    setDrawerOpen(false);
  };

  const handleFileUpload = (event) => {
    const file = event.target.files[0];
    if (file) {
      setLoading(true);
      setDrawerOpen(false);

      // First pass: check if file has headers
      Papa.parse(file, {
        header: false,
        preview: 1,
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
                columns = Object.keys(data[0]);
              } else {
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

              setFileData(formattedData, file.name, columns);
              addSession(formattedData, file.name, columns);
            },
            error: (error) => {
              setError(`Failed to parse CSV: ${error.message}`);
            }
          });
        }
      });
    }
  };

  return (
    <>
      {/* Top App Bar - Mobile Only */}
      <AppBar
        position="fixed"
        sx={{
          display: { xs: 'block', md: 'none' },
          bgcolor: 'background.paper',
          color: 'text.primary',
        }}
        elevation={1}
      >
        <Toolbar>
          <IconButton
            edge="start"
            color="inherit"
            aria-label="menu"
            onClick={() => setDrawerOpen(true)}
            sx={{ mr: 2 }}
          >
            <MenuIcon />
          </IconButton>

          <Typography variant="h6" component="div" sx={{ flexGrow: 1 }}>
            BCI Playback
          </Typography>

          <IconButton color="inherit" onClick={toggleTheme}>
            {mode === 'dark' ? <LightMode /> : <DarkMode />}
          </IconButton>
        </Toolbar>
      </AppBar>

      {/* Swipeable Drawer - Mobile Only */}
      <SwipeableDrawer
        anchor="left"
        open={drawerOpen}
        onClose={() => setDrawerOpen(false)}
        onOpen={() => setDrawerOpen(true)}
        sx={{ display: { xs: 'block', md: 'none' } }}
      >
        <Box sx={{ width: 280 }} role="presentation">
          {/* Drawer Header */}
          <Box sx={{ p: 2, display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <Typography variant="h6">Menu</Typography>
            <IconButton onClick={() => setDrawerOpen(false)}>
              <CloseIcon />
            </IconButton>
          </Box>

          <Divider />

          {/* File Upload */}
          <Box sx={{ p: 2 }}>
            <Button
              component="label"
              variant="contained"
              startIcon={<CloudUploadIcon />}
              fullWidth
              size="large"
            >
              Upload CSV
              <input
                type="file"
                accept=".csv"
                hidden
                onChange={handleFileUpload}
              />
            </Button>
            {fileName && (
              <Typography variant="caption" color="success.main" sx={{ mt: 1, display: 'block' }}>
                Loaded: {fileName}
              </Typography>
            )}
          </Box>

          <Divider />

          {/* Navigation Items */}
          <List>
            {navItems.map((item) => (
              <ListItem key={item.path} disablePadding>
                <ListItemButton
                  selected={location.pathname === item.path}
                  onClick={() => handleNavigation(item.path)}
                >
                  <ListItemIcon>
                    {item.path === '/compare' ? (
                      <Badge badgeContent={sessions.length} color="primary" max={9}>
                        {item.icon}
                      </Badge>
                    ) : (
                      item.icon
                    )}
                  </ListItemIcon>
                  <ListItemText primary={item.label} />
                </ListItemButton>
              </ListItem>
            ))}
          </List>

          <Divider />

          {/* Theme Toggle & Help */}
          <List>
            <ListItem disablePadding>
              <ListItemButton onClick={toggleTheme}>
                <ListItemIcon>
                  {mode === 'dark' ? <LightMode /> : <DarkMode />}
                </ListItemIcon>
                <ListItemText primary={mode === 'dark' ? 'Light Mode' : 'Dark Mode'} />
              </ListItemButton>
            </ListItem>
            <ListItem disablePadding>
              <ListItemButton
                selected={location.pathname === '/help'}
                onClick={() => handleNavigation('/help')}
              >
                <ListItemIcon>
                  <HelpRounded />
                </ListItemIcon>
                <ListItemText primary="Help" />
              </ListItemButton>
            </ListItem>
          </List>
        </Box>
      </SwipeableDrawer>

      {/* Bottom Navigation - Mobile Only */}
      <Paper
        sx={{
          display: { xs: 'block', md: 'none' },
          position: 'fixed',
          bottom: 0,
          left: 0,
          right: 0,
          zIndex: 1100,
        }}
        elevation={3}
      >
        <BottomNavigation
          value={currentNavIndex}
          onChange={(event, newValue) => {
            navigate(navItems[newValue].path);
          }}
          showLabels
        >
          {navItems.map((item) => (
            <BottomNavigationAction
              key={item.path}
              label={item.label}
              icon={
                item.path === '/compare' ? (
                  <Badge badgeContent={sessions.length} color="primary" max={9}>
                    {item.icon}
                  </Badge>
                ) : (
                  item.icon
                )
              }
            />
          ))}
        </BottomNavigation>
      </Paper>

      {/* Spacer for fixed AppBar */}
      <Toolbar sx={{ display: { xs: 'block', md: 'none' } }} />
    </>
  );
}
