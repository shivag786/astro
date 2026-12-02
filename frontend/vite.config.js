import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// During development the PHP API is served by XAMPP at http://localhost/building/api
export default defineConfig({
  plugins: [react()],
  server: {
    port: 5173,
    proxy: {
      '/api': { target: 'http://localhost/building', changeOrigin: true },
    },
  },
  build: { outDir: 'dist', emptyOutDir: true },
});
