import { List, ListItem, ListItemButton, ListItemIcon, ListItemText, Stack, Badge } from "@mui/material";
import { HomeRounded, AnalyticsRounded, HelpRounded, PlayCircleOutline, CompareArrows } from "@mui/icons-material";
import { NavLink, useLocation } from "react-router-dom";
import { useSessionStore } from "../stores/useSessionStore";

const mainListItems = [
    { text: 'Overview', icon: <HomeRounded />, path: '/' },
    { text: 'Playback', icon: <PlayCircleOutline />, path: '/playback' },
    { text: 'Analytics', icon: <AnalyticsRounded />, path: '/analytics' },
    { text: 'Compare', icon: <CompareArrows />, path: '/compare', showBadge: true },
];

const secondaryListItems = [
    { text: 'Help', icon: <HelpRounded />, path: '/help' },
];

export default function MenuContent() {
    const location = useLocation();
    const { sessions } = useSessionStore();

    return (
        <Stack sx={{ flexGrow: 1, p: 1, justifyContent: 'space-between' }}>
            <List dense>
                {mainListItems.map((item, index) => (
                    <ListItem key={index} disablePadding sx={{ display: 'block' }}>
                        <ListItemButton
                            component={NavLink}
                            to={item.path}
                            selected={location.pathname === item.path}
                        >
                            <ListItemIcon>
                                {item.showBadge ? (
                                    <Badge badgeContent={sessions.length} color="primary" max={9}>
                                        {item.icon}
                                    </Badge>
                                ) : (
                                    item.icon
                                )}
                            </ListItemIcon>
                            <ListItemText primary={item.text} />
                        </ListItemButton>
                    </ListItem>
                ))}
            </List>

            <List dense>
                {secondaryListItems.map((item, index) => (
                    <ListItem key={index} disablePadding sx={{ display: 'block' }}>
                        <ListItemButton
                            component={NavLink}
                            to={item.path}
                            selected={location.pathname === item.path}
                        >
                            <ListItemIcon>{item.icon}</ListItemIcon>
                            <ListItemText primary={item.text} />
                        </ListItemButton>
                    </ListItem>
                ))}
            </List>
        </Stack>
    );
}
