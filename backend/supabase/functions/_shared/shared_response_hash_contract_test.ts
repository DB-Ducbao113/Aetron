import { jsonResponse, sha256 } from "./recovery_email.ts";
import { secureJsonResponse, sha256Hex } from "./security.ts";

Deno.test("recovery JSON preserves status, UTF-8 body, CORS, request ID and header overrides", async () => {
  const req = new Request("https://example.invalid/recover", {
    headers: {
      origin: "https://aetrongps.vercel.app",
      "x-request-id": "audit-contract-1",
    },
  });
  const overrides: Record<string, string>[] = [{}, {
    "X-Request-Id": "override",
    "Content-Type": "application/problem+json",
  }];
  for (const extra of overrides) {
    const response = jsonResponse(
      req,
      { message: "Đường chạy", nullable: null },
      429,
      extra,
    );
    const canonical = secureJsonResponse(
      req,
      { message: "Đường chạy", nullable: null },
      429,
      extra,
    );
    if (response.status !== 429) throw new Error("Status changed");
    if (await response.text() !== '{"message":"Đường chạy","nullable":null}') {
      throw new Error("Body changed");
    }
    if (
      response.headers.get("access-control-allow-origin") !==
        "https://aetrongps.vercel.app"
    ) throw new Error("CORS changed");
    if (
      response.headers.get("x-request-id") !==
        (extra["X-Request-Id"] ?? "audit-contract-1")
    ) throw new Error("Request ID changed");
    if (
      JSON.stringify([...response.headers]) !==
        JSON.stringify([...canonical.headers])
    ) throw new Error("Headers diverged");
    await canonical.body?.cancel();
  }
});

Deno.test("shared SHA256 wrappers preserve known UTF-8 digests", async () => {
  const vectors = [
    ["", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"],
    ["abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"],
    [
      "Aetron · đường chạy 🚶",
      "44d3a0dc65b100338b96f912329ddd94a1718a77b65bf8c851505214ce30d815",
    ],
  ];
  for (const [input, expected] of vectors) {
    if (
      await sha256(input) !== expected || await sha256Hex(input) !== expected
    ) throw new Error("SHA256 contract changed");
  }
});
