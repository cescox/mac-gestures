// @ts-check
import { defineConfig } from "astro/config";
import preact from "@astrojs/preact";
import tailwindcss from "@tailwindcss/vite";
import yaml from '@modyfi/vite-plugin-yaml';


// `react` and `react-dom` are also npm aliases for `@preact/compat` in package.json: the
// integration's alias covers only what Vite bundles, and server rendering in Node needs
// dependencies such as Motion to resolve React on disk.
export default defineConfig({
  integrations: [preact({ compat: true })],
  vite: { plugins: [yaml(), tailwindcss()] },
  build: {
    inlineStylesheets: "always",
  },
});
