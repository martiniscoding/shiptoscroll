// @ts-check
import { defineConfig } from "astro/config";
import sitemap from "@astrojs/sitemap";
import { SITE_URL } from "./src/config.ts";

export default defineConfig({
  site: SITE_URL,
  integrations: [
    sitemap({
      // /locked is an app surface, 404 is not a page worth indexing.
      filter: (page) => !page.includes("/locked"),
    }),
  ],
});
