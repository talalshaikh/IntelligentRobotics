import { styled } from '@mui/material/styles';
import MuiDrawer, { drawerClasses } from '@mui/material/Drawer';
import Divider from '@mui/material/Divider';
import Box from '@mui/material/Box';
import MenuContent from './MenuContent';
import InputFileUpload from './InputFileUpload';
import ThemeToggle from './layout/ThemeToggle';

import myLogo from '../assets/AimMetafy_Logo.png';

const drawerWidth = 240;

const Drawer = styled(MuiDrawer)({
    width: drawerWidth,
    flexShrink: 0,
    boxSizing: 'border-box',
    mt: 10,
    [`& .${drawerClasses.paper}`]: {
        width: drawerWidth,
        boxSizing: 'border-box',
    },
});

const Logo = styled("img")({
    width: "100%",
    maxWidth: "80%",
    height: "auto",
});

export default function SideMenu() {
    return (
        <Drawer
            variant="permanent"
            sx={{
                display: { xs: 'none', md: 'block' },
                [`& .${drawerClasses.paper}`]: {
                    backgroundColor: 'background.paper',
                },
            }}
        >
            <Box
                sx={{
                    display: 'flex',
                    justifyContent: 'center',
                    mt: 'calc(var(--template-frame-height, 0px) + 4px)',
                    p: 1.5,
                }}
            >
                <Logo src={myLogo} alt="AimMetafy Logo" />
            </Box>
            <InputFileUpload />
            <Divider />
            <MenuContent />
            <Divider />
            {/* Theme Toggle at bottom of sidebar */}
            <Box sx={{ p: 1, display: 'flex', justifyContent: 'center' }}>
                <ThemeToggle />
            </Box>
        </Drawer>
    );
}
