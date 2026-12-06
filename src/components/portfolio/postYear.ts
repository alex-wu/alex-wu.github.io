import type { CollectionEntry } from "astro:content";
import dayjs from "dayjs";
import utc from "dayjs/plugin/utc";
import timezone from "dayjs/plugin/timezone";
import config from "@/config";
import { resolveTimezone } from "@/utils/resolveTimezone";

dayjs.extend(utc);
dayjs.extend(timezone);

/** Publication year of a post, read in the post's (or the site's) timezone. */
export function postYear({ data }: CollectionEntry<"posts">): string {
  const tz = resolveTimezone(data.timezone ?? config.site.timezone);
  return String(dayjs(data.pubDatetime).tz(tz).year());
}
