// @ts-check
import { defineConfig } from "astro/config";
import sitemap from "@astrojs/sitemap";
import { SITE_URL } from "./src/config.ts";

export default defineConfig({
  site: SITE_URL,
  // Applies to both `astro dev` and `astro preview`, so the site is always
  // at the same address locally. Override per run with --port.
  server: { port: 3001 },
  integrations: [
    sitemap({
      // /locked is an app surface, 404 is not a page worth indexing.
      filter: (page) => !page.includes("/locked"),
    }),
  ],
});
