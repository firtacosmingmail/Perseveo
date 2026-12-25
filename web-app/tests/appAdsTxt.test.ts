import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

// AdMob verifies the apps by crawling /app-ads.txt; the body must stay exact.
describe("public/app-ads.txt", () => {
  it("holds exactly the AdMob seller line and a trailing newline", () => {
    const body = readFileSync(join(process.cwd(), "public", "app-ads.txt"), "utf8");
    expect(body).toBe("google.com, pub-5156448354942178, DIRECT, f08c47fec0942fa0\n");
  });
});
