// Centralized column name references - prevents typos and hardcoding
export const BCI_COLUMNS = {
  TIMESTAMP: 'Timestamp',
  SIGNAL: 'Signal',
  ATTENTION: 'Attention',
  MEDITATION: 'Meditation',
  DELTA: 'Delta',
  THETA: 'Theta',
  LOW_ALPHA: 'Low Alpha',
  HIGH_ALPHA: 'High Alpha',
  LOW_BETA: 'Low Beta',
  HIGH_BETA: 'High Beta',
  LOW_GAMMA: 'Low Gamma',
  MIDDLE_GAMMA: 'Middle Gamma',
};

// Scientifically-appropriate colors for brainwave visualization
export const BRAINWAVE_COLORS = {
  // Delta (0.5-4 Hz) - Deep sleep, slowest waves
  [BCI_COLUMNS.DELTA]: '#7B68EE',       // Medium slate blue

  // Theta (4-8 Hz) - Drowsiness, meditation
  [BCI_COLUMNS.THETA]: '#4169E1',       // Royal blue

  // Alpha (8-12 Hz) - Relaxed awareness
  [BCI_COLUMNS.LOW_ALPHA]: '#32CD32',   // Lime green
  [BCI_COLUMNS.HIGH_ALPHA]: '#228B22',  // Forest green

  // Beta (12-30 Hz) - Active thinking
  [BCI_COLUMNS.LOW_BETA]: '#FFD700',    // Gold
  [BCI_COLUMNS.HIGH_BETA]: '#FFA500',   // Orange

  // Gamma (30+ Hz) - Higher cognition
  [BCI_COLUMNS.LOW_GAMMA]: '#DC143C',   // Crimson
  [BCI_COLUMNS.MIDDLE_GAMMA]: '#8B0000', // Dark red
};

// Composite metric colors
export const METRIC_COLORS = {
  [BCI_COLUMNS.ATTENTION]: '#E74C3C',   // Vibrant red
  [BCI_COLUMNS.MEDITATION]: '#3498DB',  // Bright blue
};

// Chart dataset configurations
export const createDatasetConfig = (label, color) => ({
  label,
  borderColor: color,
  backgroundColor: color,
  borderWidth: 2,
  tension: 0.4,
  pointRadius: 0,
});
