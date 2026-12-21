import { createRemoteJWKSet, errors as joseErrors, jwtVerify, type JWTVerifyGetKey } from "jose";
import { AppError } from "./errors";

/** Google's public keys for Firebase Auth ID tokens. */
export const FIREBASE_JWKS_URL = new URL(
  "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
);

// Module scope: reused across requests in the same isolate (jose caches keys
// and refetches on an unknown `kid`).
let remoteJwks: JWTVerifyGetKey | undefined;

function defaultJwks(): JWTVerifyGetKey {
  remoteJwks ??= createRemoteJWKSet(FIREBASE_JWKS_URL, { cacheMaxAge: 6 * 60 * 60 * 1000 });
  return remoteJwks;
}

export interface FirebaseUser {
  uid: string;
  anonymous: boolean;
}

/**
 * Verifies a Firebase ID token per
 * https://firebase.google.com/docs/auth/admin/verify-id-tokens#verify_id_tokens_using_a_third-party_jwt_library
 * Throws AppError("unauthenticated") on any failure.
 */
export async function verifyFirebaseIdToken(
  authorization: string | null,
  projectId: string,
  jwks: JWTVerifyGetKey = defaultJwks(),
  now: Date = new Date(),
): Promise<FirebaseUser> {
  const match = authorization?.match(/^Bearer\s+(.+)$/i);
  if (!match?.[1]) throw new AppError("unauthenticated", "missing bearer token");

  try {
    const { payload } = await jwtVerify(match[1], jwks, {
      algorithms: ["RS256"],
      audience: projectId,
      issuer: `https://securetoken.google.com/${projectId}`,
      currentDate: now,
      clockTolerance: 30,
    });
    const nowSec = Math.floor(now.getTime() / 1000);
    if (typeof payload.sub !== "string" || payload.sub.length === 0 || payload.sub.length > 128) {
      throw new AppError("unauthenticated", "bad sub");
    }
    if (typeof payload.auth_time !== "number" || payload.auth_time > nowSec + 30) {
      throw new AppError("unauthenticated", "bad auth_time");
    }
    if (typeof payload.iat !== "number" || payload.iat > nowSec + 30) {
      throw new AppError("unauthenticated", "bad iat");
    }
    const firebase = payload.firebase as { sign_in_provider?: string } | undefined;
    return { uid: payload.sub, anonymous: firebase?.sign_in_provider === "anonymous" };
  } catch (e) {
    if (e instanceof AppError) throw e;
    // Couldn't fetch Google's keys: our problem, not a bad token.
    if (e instanceof joseErrors.JWKSTimeout || !(e instanceof joseErrors.JOSEError)) {
      throw new AppError("upstream_error", "jwks unavailable", undefined, e);
    }
    throw new AppError("unauthenticated", e.code, undefined, e);
  }
}
