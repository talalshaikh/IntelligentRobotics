import { create } from 'zustand';

export const usePlaybackStore = create((set, get) => ({
  // Playback state
  isPlaying: false,
  currentIndex: 0,
  playbackSpeed: 1, // 0.5x, 1x, 2x, 4x

  // Interval reference (stored outside React for cleanup)
  intervalId: null,

  // Actions
  play: () => {
    const { isPlaying, intervalId } = get();
    if (isPlaying) return;

    // Clear any existing interval
    if (intervalId) clearInterval(intervalId);

    set({ isPlaying: true });
  },

  pause: () => {
    const { intervalId } = get();
    if (intervalId) {
      clearInterval(intervalId);
    }
    set({ isPlaying: false, intervalId: null });
  },

  toggle: () => {
    const { isPlaying, play, pause } = get();
    if (isPlaying) {
      pause();
    } else {
      play();
    }
  },

  setCurrentIndex: (index) => set({ currentIndex: index }),

  incrementIndex: (maxIndex) => {
    const { currentIndex, pause } = get();
    if (currentIndex >= maxIndex - 1) {
      pause();
      set({ currentIndex: maxIndex - 1 });
    } else {
      set({ currentIndex: currentIndex + 1 });
    }
  },

  setPlaybackSpeed: (speed) => set({ playbackSpeed: speed }),

  seekTo: (index) => {
    set({ currentIndex: Math.max(0, index) });
  },

  reset: () => {
    const { pause } = get();
    pause();
    set({ currentIndex: 0 });
  },

  setIntervalId: (id) => set({ intervalId: id }),

  // Get interval delay based on speed
  getIntervalDelay: () => {
    const { playbackSpeed } = get();
    // Base interval is 1000ms (1 second per data point)
    return 1000 / playbackSpeed;
  },
}));
