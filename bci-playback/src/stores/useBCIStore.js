import { create } from 'zustand';
import { devtools } from 'zustand/middleware';

export const useBCIStore = create(
  devtools((set, get) => ({
    // State
    data: [],
    fileName: '',
    columns: [],
    isLoading: false,
    error: null,

    // Computed values
    getMetrics: () => {
      const { data, columns } = get();
      if (data.length === 0) {
        return {
          sessionDuration: 0,
          totalDataPoints: 0,
          totalAttributes: 0,
          avgAttention: 0,
          avgMeditation: 0,
        };
      }

      const duration = data.length > 1
        ? Math.round((data[data.length - 1].Timestamp - data[0].Timestamp) / 1000 / 60)
        : 0;

      const avgAttention = Math.round(
        data.reduce((sum, row) => sum + (row.Attention || 0), 0) / data.length
      );

      const avgMeditation = Math.round(
        data.reduce((sum, row) => sum + (row.Meditation || 0), 0) / data.length
      );

      return {
        sessionDuration: duration,
        totalDataPoints: data.length,
        totalAttributes: columns.length,
        avgAttention,
        avgMeditation,
      };
    },

    // Actions
    setFileData: (parsedData, uploadedFileName, columnNames) =>
      set({
        data: parsedData,
        fileName: uploadedFileName,
        columns: columnNames,
        error: null,
        isLoading: false,
      }, false, 'setFileData'),

    setLoading: (isLoading) =>
      set({ isLoading }, false, 'setLoading'),

    setError: (error) =>
      set({ error, isLoading: false }, false, 'setError'),

    resetData: () =>
      set({
        data: [],
        fileName: '',
        columns: [],
        error: null,
        isLoading: false,
      }, false, 'resetData'),
  }), { name: 'BCI-Store' })
);
