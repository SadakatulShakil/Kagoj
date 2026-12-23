import { exportPKCS8, generateKeyPair, decodeJwt } from "jose";
import { beforeEach, describe, expect, it } from "vitest";
import type { AppError } from "../src/errors";
import { PlayClient, resetPlayTokenCache, toSubscription } from "../src/play";

async function serviceAccount(): Promise<string> {
  const { privateKey } = await generateKeyPair("RS256", { extractable: true });
  return JSON.stringify({ client_email: "kagoj@test.iam.gserviceaccount.com", private_key: await exportPKCS8(privateKey) });
}

describe("toSubscription", () => {
  it("takes the latest line item; reads state, renewal, test flag, linked token", () => {
    const s = toSubscription({
      subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
      linkedPurchaseToken: "old",
      testPurchase: {},
      lineItems: [
        { productId: "kagoj_premium_monthly", expiryTime: "2027-01-20T10:00:00Z" },
        { productId: "kagoj_premium_yearly", expiryTime: "2027-12-20T10:00:00Z", autoRenewingPlan: { autoRenewEnabled: true } },
      ],
    });
    expect(s).toEqual({
      state: "SUBSCRIPTION_STATE_ACTIVE",
      productId: "kagoj_premium_yearly",
      expiryMs: Date.parse("2027-12-20T10:00:00Z"),
      autoRenewing: true,
      linkedToken: "old",
      test: true,
    });
  });

  it("no line items → purchase_invalid", () => {
    expect(() => toSubscription({ subscriptionState: "SUBSCRIPTION_STATE_ACTIVE" })).toThrow(/no line items/);
  });
});

describe("PlayClient", () => {
  beforeEach(() => resetPlayTokenCache());

  it("signs a service-account JWT, caches the token, calls subscriptionsv2", async () => {
    const calls: { url: string; init?: RequestInit }[] = [];
    const client = new PlayClient(await serviceAccount(), "com.xpresolab.kagoj", async (url, init) => {
      calls.push({ url, init });
      if (url.startsWith("https://oauth2.googleapis.com/token")) {
        return Response.json({ access_token: "ya29.test", expires_in: 3600 });
      }
      return Response.json({
        subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
        lineItems: [{ productId: "kagoj_premium_monthly", expiryTime: "2027-01-20T10:00:00Z" }],
      });
    });
    const s1 = await client.subscription("tok.en-1");
    await client.subscription("tok.en-2");
    expect(s1.productId).toBe("kagoj_premium_monthly");

    expect(calls.filter((c) => c.url.includes("oauth2")).length).toBe(1); // cached
    const form = new URLSearchParams(String(calls[0]!.init!.body));
    expect(form.get("grant_type")).toBe("urn:ietf:params:oauth:grant-type:jwt-bearer");
    const claims = decodeJwt(form.get("assertion")!);
    expect(claims).toMatchObject({
      iss: "kagoj@test.iam.gserviceaccount.com",
      aud: "https://oauth2.googleapis.com/token",
      scope: "https://www.googleapis.com/auth/androidpublisher",
    });
    expect(calls[1]!.url).toBe(
      "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.xpresolab.kagoj/purchases/subscriptionsv2/tokens/tok.en-1",
    );
    expect((calls[1]!.init!.headers as Record<string, string>).authorization).toBe("Bearer ya29.test");
  });

  it("unknown token → purchase_invalid; Google down → upstream_error", async () => {
    const sa = await serviceAccount();
    const make = (status: number) =>
      new PlayClient(sa, "com.xpresolab.kagoj", async (url) =>
        url.includes("oauth2") ? Response.json({ access_token: "t" }) : new Response("nope", { status }),
      );
    const code = async (status: number) => {
      try {
        await make(status).subscription("x");
      } catch (e) {
        return (e as AppError).code;
      }
      return "none";
    };
    expect(await code(404)).toBe("purchase_invalid");
    expect(await code(400)).toBe("purchase_invalid");
    expect(await code(500)).toBe("upstream_error");
    expect(await code(401)).toBe("upstream_error");
  });

  it("missing or broken secret → upstream_error", () => {
    expect(() => new PlayClient(undefined, "p")).toThrow(/not set/);
    expect(() => new PlayClient("{", "p")).toThrow(/not JSON/);
    expect(() => new PlayClient("{}", "p")).toThrow(/client_email/);
  });
});
