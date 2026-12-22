import { Amplify } from "aws-amplify";
import { fetchAuthSession } from "aws-amplify/auth";
const env = import.meta.env;
export const demo = env.DEV && !env.VITE_API_URL;
export const simulated = demo || env.VITE_SIMULATE_PAYMENTS === "true";
export const configured =
  demo ||
  !!(env.VITE_API_URL && env.VITE_COGNITO_CLIENT_ID && env.VITE_COGNITO_ISSUER);
if (!demo && configured)
  Amplify.configure({
    Auth: {
      Cognito: {
        userPoolId: env.VITE_COGNITO_ISSUER.split("/").pop(),
        userPoolClientId: env.VITE_COGNITO_CLIENT_ID,
      },
    },
  });

export type Product = {
  id: string;
  name: string;
  description: string;
  price_cents: number;
  sku: string;
  stock: number;
  version: number;
  seller_id: string;
  image_id?: string;
  active: boolean;
};
export type Profile = {
  seller_id: string;
  display_name: string;
  description: string;
  version: number;
};
export type Cart = { items: Record<string, number>; version: number };
export type Order = {
  id: string;
  total_cents: number;
  status: string;
  created_at: string;
  lines: {
    product_id: string;
    quantity: number;
    name: string;
    unit_cents: number;
  }[];
};
export type User = { seller: boolean; id: string };
export class ApiError extends Error {
  constructor(
    public status: number,
    msg: string,
  ) {
    super(msg);
  }
}
let localToken = "",
  renew = 0;
async function token() {
  if (!demo) return (await fetchAuthSession()).tokens?.accessToken;
  if (Date.now() > renew) {
    const r = await fetch("/api/session");
    if (!r.ok)
      throw Error("The local marketplace is starting. Try again in a moment.");
    const data = await r.json();
    if (!data.ready)
      throw Error(
        "The local marketplace is preparing the catalog. Try again shortly.",
      );
    localToken = data.token;
    renew = Date.now() + 900000;
  }
  return localToken;
}
export async function session(): Promise<User | null> {
  if (!configured) return null;
  const t = await token();
  if (!t) return null;
  if (typeof t === "string")
    return { id: "d7a39026-1728-4cbb-9841-7cb11f411d75", seller: true };
  const groups = t.payload["cognito:groups"];
  return {
    seller: Array.isArray(groups) && groups.includes("sellers"),
    id: String(t.payload.sub),
  };
}
export async function api<T>(
  path: string,
  method = "GET",
  body?: unknown,
  key?: string,
): Promise<T> {
  const t = await token();
  if (!t) throw new ApiError(401, "Sign in again to continue.");
  const headers: Record<string, string> = { Authorization: "Bearer " + t };
  if (key) headers["Idempotency-Key"] = key;
  if (body)
    headers["Content-Type"] =
      body instanceof File ? body.type : "application/json";
  const res = await fetch(
    (demo ? "/api" : env.VITE_API_URL.replace(/\/$/, "")) + path,
    {
      method,
      headers,
      body: body instanceof File ? body : JSON.stringify(body),
    },
  );
  if (!res.ok) {
    const detail = (await res.json().catch(() => ({}))).detail;
    throw new ApiError(
      res.status,
      typeof detail === "string"
        ? detail
        : "Request failed (" +
            res.status +
            "). Check your input and try again.",
    );
  }
  if (res.status === 204) return undefined as T;
  return (
    path.startsWith("/media/") ? await res.blob() : await res.json()
  ) as T;
}
export async function all(path: string) {
  const list: Product[] = [];
  for (;;) {
    const page = await api<Product[]>(
      path +
        "?limit=100" +
        (list.length ? "&after=" + list[list.length - 1].id : ""),
    );
    list.push(...page);
    if (page.length < 100) return list;
  }
}
export const money = (cents: number) =>
  new Intl.NumberFormat("en-US", {
    style: "currency",
    currency: "USD",
    minimumFractionDigits: cents % 100 ? 2 : 0,
  }).format(cents / 100);
export function requestKey(action: string) {
  const old = sessionStorage.getItem(action);
  if (old) return old;
  const id = crypto.randomUUID();
  sessionStorage.setItem(action, id);
  return id;
}
