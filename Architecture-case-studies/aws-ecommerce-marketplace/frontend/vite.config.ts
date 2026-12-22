import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";

const services = [
  "session",
  "catalog",
  "cart",
  "orders",
  "payments",
  "sellers",
  "media",
];
export default defineConfig({
  plugins: [react(), tailwindcss()],
  server: {
    host: "127.0.0.1",
    strictPort: true,
    proxy: Object.fromEntries(
      services.map((name, i) => [
        "/api/" + name,
        {
          target: "http://127.0.0.1:" + (18790 + i),
          rewrite: (p: string) => p.slice(4),
        },
      ]),
    ),
  },
});
