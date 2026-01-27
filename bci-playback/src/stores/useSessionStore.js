import { create } from 'zustand';
import { persist } from 'zustand/middleware';

// Generate unique ID for sessions
const generateId = () => `session_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;

export const useSessionStore = create(
  persist(
    (set, get) => ({
      // Stored sessions (persisted to localStorage)
      sessions: [],

      // Currently selected sessions for comparison
      selectedSessions: [], // Array of session IDs (max 2)

      // Add a new session
      addSession: (data, fileName, columns) => {
        const { sessions } = get();

        // Calculate session metrics
        const duration = data.length > 1
          ? Math.round((data[data.length - 1].Timestamp - data[0].Timestamp) / 1000)
          : 0;

        const avgAttention = Math.round(
          data.reduce((sum, row) => sum + (row.Attention || 0), 0) / data.length
        );

        const avgMeditation = Math.round(
          data.reduce((sum, row) => sum + (row.Meditation || 0), 0) / data.length
        );

        const newSession = {
          id: generateId(),
          fileName,
          columns,
          data,
          createdAt: new Date().toISOString(),
          metrics: {
            duration,
            dataPoints: data.length,
            avgAttention,
            avgMeditation,
            maxAttention: Math.max(...data.map(d => d.Attention || 0)),
            minAttention: Math.min(...data.map(d => d.Attention || 0)),
            maxMeditation: Math.max(...data.map(d => d.Meditation || 0)),
            minMeditation: Math.min(...data.map(d => d.Meditation || 0)),
          },
        };

        // Keep max 10 sessions to avoid localStorage limits
        const updatedSessions = [newSession, ...sessions].slice(0, 10);

        set({ sessions: updatedSessions });
        return newSession.id;
      },

      // Remove a session
      removeSession: (sessionId) => {
        const { sessions, selectedSessions } = get();
        set({
          sessions: sessions.filter(s => s.id !== sessionId),
          selectedSessions: selectedSessions.filter(id => id !== sessionId),
        });
      },

      // Clear all sessions
      clearAllSessions: () => {
        set({ sessions: [], selectedSessions: [] });
      },

      // Select session for comparison (max 2)
      selectSession: (sessionId) => {
        const { selectedSessions } = get();

        if (selectedSessions.includes(sessionId)) {
          // Deselect if already selected
          set({ selectedSessions: selectedSessions.filter(id => id !== sessionId) });
        } else if (selectedSessions.length < 2) {
          // Add to selection if less than 2 selected
          set({ selectedSessions: [...selectedSessions, sessionId] });
        } else {
          // Replace the first selection if 2 already selected
          set({ selectedSessions: [selectedSessions[1], sessionId] });
        }
      },

      // Clear selection
      clearSelection: () => {
        set({ selectedSessions: [] });
      },

      // Get session by ID
      getSession: (sessionId) => {
        const { sessions } = get();
        return sessions.find(s => s.id === sessionId);
      },

      // Get selected sessions data
      getSelectedSessionsData: () => {
        const { sessions, selectedSessions } = get();
        return selectedSessions.map(id => sessions.find(s => s.id === id)).filter(Boolean);
      },
    }),
    {
      name: 'bci-sessions-storage',
      // Only persist session metadata, not full data (to save space)
      partialize: (state) => ({
        sessions: state.sessions.map(s => ({
          ...s,
          // Limit data storage - keep only first 1000 points per session
          data: s.data.slice(0, 1000),
        })),
      }),
    }
  )
);
