import { create } from 'zustand';
import { persist } from 'zustand/middleware';

export const useThemeStore = create(
  persist(
    (set, get) => ({
      mode: 'dark', // 'light' or 'dark'

      toggleTheme: () =>
        set((state) => ({
          mode: state.mode === 'light' ? 'dark' : 'light'
        })),

      setTheme: (mode) => set({ mode }),

      isDark: () => get().mode === 'dark',
    }),
    {
      name: 'bci-theme-storage', // localStorage key
    }
  )
);
