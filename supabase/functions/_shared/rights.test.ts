import {
  evaluateTerritoryAccess,
  limitSignedUrlLifetimeSeconds,
} from "./rights.ts";

Deno.test("worldwide licence without exclusions does not require a country", () => {
  const result = evaluateTerritoryAccess("worldwide", [], null);
  if (!result.allowed || result.requiresCountry) {
    throw new Error("Unrestricted worldwide rights should work without geo lookup");
  }
});

Deno.test("worldwide licence excludes only explicitly listed countries", () => {
  const result = evaluateTerritoryAccess("worldwide", ["NG", "GH"], "US");
  if (!result.allowed || !result.requiresCountry) {
    throw new Error("Countries outside the exclusion list should be allowed");
  }
});

Deno.test("worldwide licence blocks an explicitly excluded country", () => {
  const result = evaluateTerritoryAccess("worldwide", ["NG", "GH"], "NG");
  if (result.allowed || result.code !== "RIGHTS_TERRITORY_NOT_ALLOWED") {
    throw new Error("An excluded country should be denied");
  }
});

Deno.test("allowlist allows only listed countries", () => {
  const allowed = evaluateTerritoryAccess("allowlist", ["NG", "US"], "US");
  const denied = evaluateTerritoryAccess("allowlist", ["NG", "US"], "GB");
  if (!allowed.allowed || denied.allowed) {
    throw new Error("Allowlist must include listed countries only");
  }
});

Deno.test("territory-limited licence fails closed without a verified country", () => {
  const result = evaluateTerritoryAccess("blocklist", ["NG"], null);
  if (result.allowed || result.code !== "RIGHTS_COUNTRY_UNVERIFIED") {
    throw new Error("A country-restricted licence requires trusted country data");
  }
});

Deno.test("empty allowlist is not treated as worldwide", () => {
  const result = evaluateTerritoryAccess("allowlist", [], "NG");
  if (result.allowed || result.code !== "RIGHTS_ALLOWLIST_EMPTY") {
    throw new Error("An empty allowlist must deny access");
  }
});

Deno.test("blocklist with no excluded countries is worldwide", () => {
  const result = evaluateTerritoryAccess("blocklist", [], null);
  if (!result.allowed || result.requiresCountry) {
    throw new Error("An empty blocklist should not require country detection");
  }
});

Deno.test("signed URL cannot outlive a licence", () => {
  const now = Date.parse("2026-12-14T10:00:00.000Z");
  const seconds = limitSignedUrlLifetimeSeconds(
    21_600,
    "2026-12-14T10:15:00.000Z",
    now,
  );
  if (seconds !== 900) throw new Error("Signed URL lifetime should be capped at licence expiry");
});

Deno.test("expired licence produces no signed URL lifetime", () => {
  const now = Date.parse("2026-12-14T10:00:00.000Z");
  const seconds = limitSignedUrlLifetimeSeconds(
    21_600,
    "2026-12-14T09:59:00.000Z",
    now,
  );
  if (seconds !== 0) throw new Error("Expired licence must not produce a signed URL");
});
