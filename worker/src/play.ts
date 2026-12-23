import { importPKCS8, SignJWT } from "jose";
import { AppError } from "./errors";

/**
 * Google Play Developer API (subscriptions) with a service account.
 *
 * The service account's JSON key is the `PLAY_SERVICE_ACCOUNT_JSON` secret;
 * the account must be invited in Play Console with "View financial data"
 * (or "Manage orders and subscriptions") for this app.
 */

const SCOPE = "https://www.googleapis.com/auth/androidpublisher";
const TOKEN_URL = "https://oauth2.googleapis.com/token";
const API = "https://androidpublisher.googleapis.com/androidpublisher/v3";

export type FetchFn = (input: string, init?: RequestInit) => Promise<Response>;

/** Google's `subscriptionState`. */
export type SubscriptionState =
  | "SUBSCRIPTION_STATE_ACTIVE"
  | "SUBSCRIPTION_STATE_IN_GRACE_PERIOD"
  | "SUBSCRIPTION_STATE_CANCELED"
  | "SUBSCRIPTION_STATE_ON_HOLD"
  | "SUBSCRIPTION_STATE_PAUSED"
  | "SUBSCRIPTION_STATE_EXPIRED"
  | "SUBSCRIPTION_STATE_PENDING"
  | "SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED"
  | "SUBSCRIPTION_STATE_UNSPECIFIED";

/** Subset of SubscriptionPurchaseV2 we use. */
export interface SubscriptionPurchaseV2 {
  subscriptionState?: SubscriptionState;
  linkedPurchaseToken?: string;
  testPurchase?: object;
  lineItems?: {
    productId?: string;
    expiryTime?: string;
    autoRenewingPlan?: { autoRenewEnabled?: boolean };
  }[];
}

export interface PlaySubscription {
  state: SubscriptionState;
  productId: string;
  /** Entitlement end, unix ms (null if Google gave none). */
  expiryMs: number | null;
  autoRenewing: boolean;
  linkedToken: string | null;
  test: boolean;
}

/**
 * States that still give access until `expiryTime`. CANCELED = auto-renew
 * turned off, paid period not over yet.
 */
export const ENTITLED_STATES: readonly SubscriptionState[] = [
  "SUBSCRIPTION_STATE_ACTIVE",
  "SUBSCRIPTION_STATE_IN_GRACE_PERIOD",
  "SUBSCRIPTION_STATE_CANCELED",
];

interface ServiceAccount {
  client_email: string;
  private_key: string;
}

let cachedToken: { key: string; token: string; expiresAt: number } | null = null;

/** Test hook. */
export function resetPlayTokenCache(): void {
  cachedToken = null;
}

export class PlayClient {
  private readonly account: ServiceAccount;

  constructor(
    serviceAccountJson: string | undefined,
    private readonly packageName: string,
    private readonly fetchFn: FetchFn = (i, init) => fetch(i, init),
    private readonly now: () => number = Date.now,
  ) {
    if (!serviceAccountJson) {
      throw new AppError("upstream_error", "PLAY_SERVICE_ACCOUNT_JSON secret is not set");
    }
    let parsed: unknown;
    try {
      parsed = JSON.parse(serviceAccountJson);
    } catch (e) {
      throw new AppError("upstream_error", "PLAY_SERVICE_ACCOUNT_JSON is not JSON", undefined, e);
    }
    const a = parsed as Partial<ServiceAccount>;
    if (typeof a.client_email !== "string" || typeof a.private_key !== "string") {
      throw new AppError("upstream_error", "PLAY_SERVICE_ACCOUNT_JSON lacks client_email/private_key");
    }
    this.account = { client_email: a.client_email, private_key: a.private_key };
  }

  /** OAuth access token (cached per isolate until 5 min before expiry). */
  async accessToken(): Promise<string> {
    const t = this.now();
    if (cachedToken && cachedToken.key === this.account.client_email && cachedToken.expiresAt - 300_000 > t) {
      return cachedToken.token;
    }
    const key = await importPKCS8(this.account.private_key, "RS256");
    const iat = Math.floor(t / 1000);
    const assertion = await new SignJWT({ scope: SCOPE })
      .setProtectedHeader({ alg: "RS256", typ: "JWT" })
      .setIssuer(this.account.client_email)
      .setAudience(TOKEN_URL)
      .setIssuedAt(iat)
      .setExpirationTime(iat + 3600)
      .sign(key);
    const res = await this.fetchFn(TOKEN_URL, {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }).toString(),
    });
    if (!res.ok) {
      throw new AppError("upstream_error", `google token ${res.status}: ${(await res.text()).slice(0, 200)}`);
    }
    const json = (await res.json()) as { access_token?: string; expires_in?: number };
    if (!json.access_token) throw new AppError("upstream_error", "google token: no access_token");
    cachedToken = {
      key: this.account.client_email,
      token: json.access_token,
      expiresAt: t + (json.expires_in ?? 3600) * 1000,
    };
    return json.access_token;
  }

  /**
   * The subscription behind [purchaseToken]. A token Google doesn't know
   * (or for another app) is `purchase_invalid`; Google being down or our
   * credentials being wrong is `upstream_error` (the app retries later).
   */
  async subscription(purchaseToken: string): Promise<PlaySubscription> {
    const url =
      `${API}/applications/${encodeURIComponent(this.packageName)}` +
      `/purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`;
    const res = await this.fetchFn(url, { headers: { authorization: `Bearer ${await this.accessToken()}` } });
    if (res.status === 400 || res.status === 404 || res.status === 410) {
      throw new AppError("purchase_invalid", `google play ${res.status}`);
    }
    if (!res.ok) {
      throw new AppError("upstream_error", `google play ${res.status}: ${(await res.text()).slice(0, 200)}`);
    }
    return toSubscription((await res.json()) as SubscriptionPurchaseV2);
  }
}

/** The line item with the latest expiry decides product and end date. */
export function toSubscription(raw: SubscriptionPurchaseV2): PlaySubscription {
  let best: { productId: string; expiryMs: number | null; autoRenewing: boolean } | null = null;
  for (const item of raw.lineItems ?? []) {
    if (!item.productId) continue;
    const parsed = item.expiryTime ? Date.parse(item.expiryTime) : Number.NaN;
    const expiryMs = Number.isFinite(parsed) ? parsed : null;
    if (best == null || (expiryMs ?? 0) > (best.expiryMs ?? 0)) {
      best = { productId: item.productId, expiryMs, autoRenewing: item.autoRenewingPlan?.autoRenewEnabled === true };
    }
  }
  if (best == null) throw new AppError("purchase_invalid", "no line items");
  return {
    state: raw.subscriptionState ?? "SUBSCRIPTION_STATE_UNSPECIFIED",
    productId: best.productId,
    expiryMs: best.expiryMs,
    autoRenewing: best.autoRenewing,
    linkedToken: raw.linkedPurchaseToken ?? null,
    test: raw.testPurchase != null,
  };
}
