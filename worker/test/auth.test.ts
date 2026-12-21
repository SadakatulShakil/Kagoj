import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type JWTVerifyGetKey } from "jose";
import { beforeAll, describe, expect, it } from "vitest";
import { verifyFirebaseIdToken } from "../src/auth";
import { AppError } from "../src/errors";

const PROJECT = "kagoj-64762";
const NOW = new Date("2026-12-21T10:00:00Z");
const nowSec = Math.floor(NOW.getTime() / 1000);

let jwks: JWTVerifyGetKey;
let privateKey: CryptoKey;
let otherKey: CryptoKey;

beforeAll(async () => {
  const pair = await generateKeyPair("RS256");
  privateKey = pair.privateKey;
  otherKey = (await generateKeyPair("RS256")).privateKey;
  const jwk = { ...(await exportJWK(pair.publicKey)), kid: "k1", alg: "RS256" };
  jwks = createLocalJWKSet({ keys: [jwk] });
});

async function token(overrides: Record<string, unknown> = {}, key = privateKey): Promise<string> {
  const claims = {
    aud: PROJECT,
    iss: `https://securetoken.google.com/${PROJECT}`,
    sub: "uid_123",
    auth_time: nowSec - 60,
    iat: nowSec - 60,
    exp: nowSec + 3000,
    firebase: { sign_in_provider: "anonymous" },
    ...overrides,
  };
  return new SignJWT(claims).setProtectedHeader({ alg: "RS256", kid: "k1" }).sign(key);
}

async function codeOf(p: Promise<unknown>): Promise<string> {
  try {
    await p;
    return "ok";
  } catch (e) {
    return e instanceof AppError ? e.code : "other";
  }
}

describe("verifyFirebaseIdToken", () => {
  it("accepts a valid token", async () => {
    const user = await verifyFirebaseIdToken(`Bearer ${await token()}`, PROJECT, jwks, NOW);
    expect(user).toEqual({ uid: "uid_123", anonymous: true });
  });

  it.each([
    ["wrong audience", { aud: "other-project" }],
    ["wrong issuer", { iss: "https://securetoken.google.com/other-project" }],
    ["expired", { exp: nowSec - 120 }],
    ["empty sub", { sub: "" }],
    ["future auth_time", { auth_time: nowSec + 3600 }],
  ])("rejects %s", async (_, claims) => {
    expect(await codeOf(verifyFirebaseIdToken(`Bearer ${await token(claims)}`, PROJECT, jwks, NOW))).toBe(
      "unauthenticated",
    );
  });

  it("rejects a token signed by another key", async () => {
    const t = await token({}, otherKey);
    expect(await codeOf(verifyFirebaseIdToken(`Bearer ${t}`, PROJECT, jwks, NOW))).toBe("unauthenticated");
  });

  it("rejects a missing header", async () => {
    expect(await codeOf(verifyFirebaseIdToken(null, PROJECT, jwks, NOW))).toBe("unauthenticated");
    expect(await codeOf(verifyFirebaseIdToken("Basic abc", PROJECT, jwks, NOW))).toBe("unauthenticated");
  });
});
