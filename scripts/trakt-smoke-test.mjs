import { readFile } from "node:fs/promises";

const configText = await readFile(new URL("../src/config/trakt.ts", import.meta.url), "utf8");
const configured = configText.match(/\?\?\s*['"]([^'"]+)['"]/);
const clientId = process.env.EXPO_PUBLIC_TRAKT_CLIENT_ID || configured?.[1];

if (!clientId) {
  console.error("Missing EXPO_PUBLIC_TRAKT_CLIENT_ID. Add the Trakt Client ID to src/config/trakt.ts or your environment.");
  process.exit(1);
}

const headers = {
  Accept: "application/json",
  "trakt-api-version": "2",
  "trakt-api-key": clientId,
};

async function getJson(path) {
  const response = await fetch(`https://api.trakt.tv${path}`, { headers });
  if (!response.ok) {
    const body = await response.text().catch(() => "");
    const retry = response.headers.get("Retry-After");
    throw new Error(`GET ${path} returned HTTP ${response.status}${retry ? ` (Retry-After: ${retry}s)` : ""}: ${body.slice(0, 240)}`);
  }
  return response.json();
}

async function main() {
  const checks = [
    ["Trending Movies", "/movies/trending?page=1&limit=3&extended=full"],
    ["Trending TV Shows", "/shows/trending?page=1&limit=3&extended=full"],
    ["Movie Search", "/search/movie?query=The%20Matrix&page=1&limit=3&extended=full"],
    ["TV Show Search", "/search/show?query=Breaking%20Bad&page=1&limit=3&extended=full"],
  ];

  let failed = false;
  for (const [label, path] of checks) {
    try {
      const rows = await getJson(path);
      if (!Array.isArray(rows) || rows.length === 0) {
        throw new Error("The endpoint returned an empty or unexpected response.");
      }
      const sample = rows[0]?.movie ?? rows[0]?.show ?? rows[0];
      console.log(`PASS ${label}: ${rows.length} result(s); sample: ${sample?.title ?? "title field missing"}`);
    } catch (error) {
      failed = true;
      console.error(`FAIL ${label}: ${error instanceof Error ? error.message : String(error)}`);
    }
  }

  if (failed) process.exit(1);
  console.log("All Trakt smoke checks passed.");
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
