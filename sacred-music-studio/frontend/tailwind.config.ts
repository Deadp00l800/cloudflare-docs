import type { Config } from "tailwindcss"

const config: Config = {
  content: [
    "./app/**/*.{ts,tsx}",
    "./components/**/*.{ts,tsx}",
  ],
  theme: {
    extend: {
      colors: {
        parchment: {
          50:  "#fdf8f0",
          100: "#f8edda",
          200: "#f0d9b0",
          300: "#e5c07b",
          400: "#d4a044",
          500: "#b8832a",
          600: "#9a6820",
          700: "#7d521a",
          800: "#654019",
          900: "#523417",
        },
        sacred: {
          50:  "#f0f4ff",
          100: "#dde6ff",
          200: "#c2d0ff",
          300: "#9cb0ff",
          400: "#7485ff",
          500: "#4f5af7",
          600: "#3b3aeb",
          700: "#312fcf",
          800: "#292aa7",
          900: "#262983",
        },
      },
      fontFamily: {
        serif: ["Georgia", "Cambria", "serif"],
      },
    },
  },
  plugins: [],
}

export default config
