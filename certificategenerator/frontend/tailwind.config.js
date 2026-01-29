/** @type {import('tailwindcss').Config} */
export default {
  content: [
    "./index.html",
    "./src/**/*.{js,ts,jsx,tsx}",
  ],
  theme: {
    extend: {
      colors: {
        'hwu-burgundy': '#980031',
        'bcs-blue': '#0067B3',
      }
    },
  },
  plugins: [],
}
