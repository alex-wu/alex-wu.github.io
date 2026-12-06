import type { APIRoute } from "astro";
import { robotsPolicy } from "@/components/portfolio/robotsPolicy";

const getRobotsTxt = (sitemapURL: URL) => `
User-agent: *
Allow: /
${robotsPolicy}
Sitemap: ${sitemapURL.href}
`;

export const GET: APIRoute = ({ site }) => {
  const sitemapURL = new URL("sitemap-index.xml", site);
  return new Response(getRobotsTxt(sitemapURL));
};
