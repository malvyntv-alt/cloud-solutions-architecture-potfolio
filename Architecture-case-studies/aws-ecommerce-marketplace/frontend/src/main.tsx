import {
  useEffect,
  useState,
  useRef,
  type FormEvent,
  type ReactNode,
} from "react";
import { createRoot } from "react-dom/client";
import {
  signIn,
  signOut,
  confirmSignIn,
  signUp,
  confirmSignUp,
} from "aws-amplify/auth";
import {
  ArrowRight,
  Heart,
  ShoppingBag,
  Search,
  X,
  Plus,
  Minus,
  Trash2,
  Store,
  Package,
  LogOut,
  ChevronDown,
  ImageIcon,
  ArrowUpRight,
} from "lucide-react";
import {
  api,
  ApiError,
  session,
  all,
  configured,
  demo,
  simulated,
  money,
  requestKey,
  type Product,
  type Cart,
  type User,
  type Profile,
  type Order,
} from "./api";
import "@fontsource-variable/dm-sans";
import "@fontsource/dm-serif-display/400.css";
import "./style.css";

function Brand() {
  return (
    <span className="brand">
      <svg viewBox="-20 -20 40 40" width="38" height="38" aria-hidden="true">
        {Array.from({ length: 10 }, (_, i) => (
          <ellipse
            key={i}
            transform={"rotate(" + i * 36 + ")"}
            cx="0"
            cy="-10"
            rx="4.3"
            ry="9.6"
          />
        ))}
      </svg>
      Grove
    </span>
  );
}
function Photo({ p }: { p: Product }) {
  const [url, set] = useState("");
  useEffect(() => {
    let alive = true,
      src = "";
    set("");
    if (p.image_id)
      api<Blob>("/media/" + p.seller_id + "/" + p.image_id)
        .then((data) => {
          if (alive) {
            src = URL.createObjectURL(data);
            set(src);
          }
        })
        .catch(() => {});
    return () => {
      alive = false;
      if (src) URL.revokeObjectURL(src);
    };
  }, [p.image_id, p.seller_id]);
  const tile =
    demo && !p.image_id && /^GROVE-[0-8]$/.test(p.sku)
      ? Number(p.sku.slice(-1))
      : -1;
  return (
    <div
      role="img"
      aria-label={p.name}
      className="photo"
      style={
        tile >= 0
          ? {
              backgroundImage: "url(/objects.png)",
              backgroundPosition:
                (tile % 3) * 50 + "% " + Math.floor(tile / 3) * 50 + "%",
              backgroundSize: "300%",
            }
          : url
            ? { backgroundImage: "url(" + url + ")" }
            : {}
      }
    >
      {tile < 0 && !url && <ImageIcon />}
    </div>
  );
}
function Access({ done }: { done: () => void }) {
  const [step, set] = useState("Sign in"),
    [email, emailSet] = useState(""),
    [error, fail] = useState(""),
    [busy, wait] = useState(false);
  const code = ["Confirm email", "Verification code"].includes(step);
  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    wait(true);
    fail("");
    const data = new FormData(e.currentTarget),
      password = String(data.get("password")),
      pin = String(data.get("code"));
    try {
      if (step === "Create account") {
        await signUp({ username: email, password });
        set("Confirm email");
        return;
      }
      if (step === "Confirm email") {
        await confirmSignUp({ username: email, confirmationCode: pin });
        set("Sign in");
        return;
      }
      const r =
        code || step === "New password"
          ? await confirmSignIn({ challengeResponse: code ? pin : password })
          : await signIn({ username: email, password });
      if (r.isSignedIn) return done();
      const next = r.nextStep.signInStep;
      if (next === "CONFIRM_SIGN_UP") set("Confirm email");
      else if (next === "CONFIRM_SIGN_IN_WITH_NEW_PASSWORD_REQUIRED")
        set("New password");
      else if (next === "CONFIRM_SIGN_IN_WITH_TOTP_CODE")
        set("Verification code");
      else
        throw Error(
          "Additional sign-in setup required. Contact your account administrator.",
        );
    } catch (e) {
      fail((e as Error).message);
    } finally {
      wait(false);
    }
  }
  return (
    <main className="welcome">
      <Brand />
      <form className="stack" onSubmit={submit}>
        <h1>{step}</h1>
        <label>
          Email
          <input
            type="email"
            required
            value={email}
            disabled={code || step === "New password"}
            onChange={(e) => emailSet(e.target.value)}
          />
        </label>
        {code ? (
          <label>
            Verification code
            <input name="code" required />
          </label>
        ) : (
          <label>
            Password
            <input required type="password" name="password" />
          </label>
        )}
        {step !== "Sign in" && !code && (
          <small>
            14 or more characters with uppercase, lowercase, a number and a
            symbol.
          </small>
        )}
        {error && <p role="alert">{error}</p>}
        <button disabled={busy} className="primary">
          {step}
        </button>
        <button
          type="button"
          onClick={() => {
            set(step === "Sign in" ? "Create account" : "Sign in");
            fail("");
          }}
        >
          {step === "Sign in" ? "Create account" : "Back to sign in"}
        </button>
      </form>
    </main>
  );
}
function Dialog({
  title,
  close,
  children,
}: {
  title: string;
  close: () => void;
  children: ReactNode;
}) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    ref.current?.showModal();
    return () => ref.current?.close();
  }, []);
  return (
    <dialog
      ref={ref}
      onCancel={(e) => {
        e.preventDefault();
        close();
      }}
      aria-label={title}
    >
      <div className="row">
        <h2>{title}</h2>
        <button aria-label="Close" onClick={close}>
          <X />
        </button>
      </div>
      {children}
    </dialog>
  );
}
const demoRank = (p: Product) =>
  demo && p.sku.startsWith("GROVE-") ? Number(p.sku.slice(-1)) : -1;
function Shop({ user }: { user: User }) {
  const [products, setProducts] = useState<Product[]>([]),
    [cart, setCart] = useState<Cart>({ items: {}, version: 0 });
  const [orders, setOrders] = useState<Order[]>([]),
    [panel, show] = useState(""),
    [selected, pick] = useState<Product>();
  const [profile, setProfile] = useState<Profile>(),
    [inventory, setInventory] = useState<Product[]>([]);
  const [maker, setMaker] = useState<Profile>(),
    [editing, edit] = useState<Product>();
  const [filter, filterBy] = useState("All pieces"),
    [sort, sortBy] = useState("Featured"),
    [query, search] = useState("");
  const [busy, wait] = useState(false),
    [error, fail] = useState(""),
    [ready, loaded] = useState(false);
  const [saved, save] = useState<string[]>(() =>
    JSON.parse(localStorage.getItem("grove:" + user.id) || "[]"),
  );
  const [receipt, setReceipt] = useState<{
    id: string;
    outcome: string;
    amount_cents: number;
  }>();
  const [notice, tell] = useState("");
  const count = Object.values(cart.items).reduce((a, b) => a + b, 0);
  const lines = Object.entries(cart.items).map(([id, n]) => ({
    id,
    n,
    p: products.find((p) => p.id === id),
  }));
  const total = lines.reduce((v, l) => v + (l.p?.price_cents || 0) * l.n, 0);
  const blocked = lines.some((l) => !l.p || l.n > l.p.stock);
  function open(page: string) {
    fail("");
    tell("");
    show(page);
  }
  async function load() {
    const [items, c] = await Promise.all([all("/catalog"), api<Cart>("/cart")]);
    setProducts(items.sort((a, b) => demoRank(a) - demoRank(b)));
    setCart(c);
    loaded(true);
  }
  async function run(action: () => Promise<void>) {
    if (busy) return;
    wait(true);
    fail("");
    tell("");
    try {
      await action();
    } catch (e) {
      if (e instanceof ApiError && e.status === 409) {
        await load().catch(() => {});
        if (panel === "Review order") show("Your bag");
      }
      fail((e as Error).message);
    } finally {
      wait(false);
    }
  }
  useEffect(() => {
    void run(load);
  }, []);
  function favorite(id: string) {
    const next = saved.includes(id)
      ? saved.filter((x) => x !== id)
      : [...saved, id];
    save(next);
    localStorage.setItem("grove:" + user.id, JSON.stringify(next));
  }
  function details(p: Product) {
    pick(p);
    setMaker(undefined);
    open("Product details");
    void run(async () => {
      try {
        setMaker(await api<Profile>("/sellers/" + p.seller_id));
      } catch {
        setMaker(undefined);
      }
    });
  }
  function change(id: string, n: number) {
    void run(async () => {
      setCart(
        await api<Cart>(
          "/cart/items/" + id + "?version=" + cart.version,
          n ? "PUT" : "DELETE",
          n ? { quantity: n } : undefined,
        ),
      );
      open("Your bag");
    });
  }
  function history() {
    void run(async () => {
      setOrders(await api<Order[]>("/orders?limit=100"));
      open("Orders");
    });
  }
  async function seller() {
    const inv = await all("/sellers/me/inventory");
    let prof: Profile | undefined;
    try {
      prof = await api<Profile>("/sellers/me");
    } catch (e) {
      if (!(e instanceof ApiError && e.status === 404)) throw e;
    }
    setInventory(inv);
    setProfile(prof);
    open("Seller studio");
  }
  function checkout() {
    void run(async () => {
      const id = requestKey(
        "checkout:" + user.id + ":" + cart.version + ":" + total,
      );
      const order = await api<Order>(
        "/orders",
        "POST",
        { cart_version: cart.version, expected_total_cents: total },
        id,
      );
      setOrders([order]);
      open("Order placed");
      for (let i = 0; i < 12; i++) {
        await new Promise((resolve) => setTimeout(resolve, 500));
        const c = await api<Cart>("/cart");
        if (c.version !== cart.version) {
          setCart(c);
          break;
        }
      }
      await load();
    });
  }
  function pay(o: Order, outcome: string) {
    void run(async () => {
      const r = await api<{
        id: string;
        outcome: string;
        amount_cents: number;
      }>(
        "/payments",
        "POST",
        { order_id: o.id, outcome },
        requestKey(o.id + ":" + outcome),
      );
      setReceipt(r);
      open("Payment receipt");
      await load();
    });
  }
  function listing(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const data = new FormData(e.currentTarget);
    void run(async () => {
      const file = data.get("file") as File;
      let image_id = editing?.image_id;
      if (file.size > 4194304) throw Error("Choose a PNG or JPEG up to 4 MiB.");
      if (file.size)
        image_id = (await api<{ image_id: string }>("/media", "POST", file))
          .image_id;
      const fields = {
        name: data.get("name"),
        description: data.get("description"),
        stock: Number(data.get("stock")),
        price_cents: Math.round(Number(data.get("price")) * 100),
        image_id,
      };
      if (editing)
        await api("/catalog/" + editing.id, "PUT", {
          ...fields,
          version: editing.version,
        });
      else await api("/catalog", "POST", { ...fields, sku: data.get("sku") });
      await load();
      await seller();
      tell("Listing saved.");
    });
  }
  function focusShop() {
    document
      .getElementById("collection")
      ?.scrollIntoView({ behavior: "smooth" });
  }
  const matches = products.filter(
    (p) =>
      (p.name + " " + p.description)
        .toLowerCase()
        .includes(query.trim().toLowerCase()) &&
      (filter === "Saved"
        ? saved.includes(p.id)
        : filter === "Under $100"
          ? p.price_cents < 10000
          : filter === "In stock"
            ? p.stock > 0
            : true),
  );
  if (sort !== "Featured")
    matches.sort(
      (a, b) =>
        (a.price_cents - b.price_cents) *
        (sort === "Price: low to high" ? 1 : -1),
    );
  const status = (
    <>
      {error && <p role="alert">{error}</p>}
      {notice && <p role="status">{notice}</p>}
    </>
  );
  return (
    <>
      <header>
        <div className="wrap nav">
          <button
            onClick={() => {
              filterBy("All pieces");
              search("");
              window.scrollTo(0, 0);
            }}
          >
            <Brand />
          </button>
          <label className="search">
            <Search size={20} />
            <input
              type="search"
              aria-label="Search products"
              placeholder="Search the collection"
              value={query}
              onChange={(e) => search(e.target.value)}
            />
          </label>
          <nav>
            {user.seller && (
              <button aria-label="Seller studio" onClick={() => run(seller)}>
                <Store />
                <span>Sell</span>
              </button>
            )}
            <button aria-label="Orders" onClick={history}>
              <Package />
              <span>Orders</span>
            </button>
            <button
              aria-label="Saved"
              onClick={() => {
                filterBy("Saved");
                search("");
                focusShop();
              }}
            >
              <Heart fill={saved.length ? "currentColor" : "none"} />
            </button>
            <button
              aria-label={"Your bag, " + count + " items"}
              onClick={() =>
                run(async () => {
                  await load();
                  open("Your bag");
                })
              }
            >
              <ShoppingBag />
              <b>{count}</b>
            </button>
            {!demo && (
              <button
                aria-label="Sign out"
                onClick={async () => {
                  await signOut();
                  location.reload();
                }}
              >
                <LogOut />
              </button>
            )}
          </nav>
        </div>
      </header>
      <main className="wrap">
        {!query && filter !== "Saved" && (
          <section className="hero">
            <div className="kicker">The home collection</div>
            <h1>
              Room for
              <br />
              character.
            </h1>
            <button className="primary" onClick={focusShop}>
              Shop the collection <ArrowRight size={19} />
            </button>
          </section>
        )}
        <section id="collection">
          <div className="row heading">
            <h2>
              {query
                ? "Search results"
                : filter === "Saved"
                  ? "Saved pieces"
                  : "Shop the edit"}
            </h2>
            <label className="sort">
              <select
                aria-label="Sort products"
                value={sort}
                onChange={(e) => sortBy(e.target.value)}
              >
                {["Featured", "Price: low to high", "Price: high to low"].map(
                  (v) => (
                    <option key={v}>{v}</option>
                  ),
                )}
              </select>
              <ChevronDown size={17} />
            </label>
          </div>
          <div className="filters">
            {["All pieces", "In stock", "Under $100", "Saved"].map((v) => (
              <button
                key={v}
                aria-pressed={filter === v}
                onClick={() => filterBy(v)}
              >
                {v}
              </button>
            ))}
          </div>
          {!panel && status}
          {!ready && (
            <p>
              {busy ? (
                "Loading the collection…"
              ) : (
                <button onClick={() => run(load)}>Retry</button>
              )}
            </p>
          )}
          {ready && !matches.length && (
            <p className="empty">
              {filter === "Saved"
                ? "Tap a heart to save a piece here."
                : "No matching products."}
            </p>
          )}
          <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-x-5 gap-y-10">
            {matches.map((p) => (
              <article key={p.id}>
                <button className="tile" onClick={() => details(p)}>
                  <Photo p={p} />
                  <div className="row">
                    <strong>{p.name}</strong>
                    <span>{money(p.price_cents)}</span>
                  </div>
                </button>
                <button
                  className="heart"
                  aria-label={"Save " + p.name}
                  aria-pressed={saved.includes(p.id)}
                  onClick={() => favorite(p.id)}
                >
                  <Heart
                    size={18}
                    fill={saved.includes(p.id) ? "currentColor" : "none"}
                  />
                </button>
                {p.stock ? (
                  <button
                    className="quick"
                    disabled={
                      busy || (cart.items[p.id] || 0) >= Math.min(99, p.stock)
                    }
                    aria-label={"Add " + p.name}
                    onClick={() => change(p.id, (cart.items[p.id] || 0) + 1)}
                  >
                    <Plus size={19} />
                  </button>
                ) : (
                  <small>Sold out</small>
                )}
              </article>
            ))}
          </div>
        </section>
        <footer className="row">
          <Brand />
          <small>
            {demo
              ? "Local demo · Simulated payments"
              : "Independent home goods"}
          </small>
        </footer>
      </main>
      {panel && (
        <Dialog key={panel} title={panel} close={() => open("")}>
          {status}
          <fieldset disabled={busy} className="stack">
            {panel === "Product details" && selected && (
              <>
                <Photo p={selected} />
                <div className="row">
                  <h3>{selected.name}</h3>
                  <strong>{money(selected.price_cents)}</strong>
                </div>
                {maker && <small>By {maker.display_name}</small>}
                <p>{selected.description}</p>
                <small>
                  {selected.stock ? selected.stock + " in stock" : "Sold out"}
                </small>
                <button
                  className="primary"
                  disabled={
                    (cart.items[selected.id] || 0) >=
                    Math.min(99, selected.stock)
                  }
                  onClick={() =>
                    change(selected.id, (cart.items[selected.id] || 0) + 1)
                  }
                >
                  Add to bag <ShoppingBag size={18} />
                </button>
              </>
            )}
            {panel === "Your bag" &&
              (!count ? (
                <p>Your bag is empty.</p>
              ) : (
                <>
                  {lines.map(({ p, n, id }) => (
                    <div className="line" key={id}>
                      {p && <Photo p={p} />}
                      <div className="grow">
                        <strong>{p?.name || "Unavailable"}</strong>
                        <div className="flex gap-3 items-center mt-2">
                          <button
                            aria-label="Decrease"
                            disabled={n === 1}
                            onClick={() => change(id, n - 1)}
                          >
                            <Minus size={16} />
                          </button>
                          {n}
                          <button
                            aria-label="Increase"
                            disabled={!p || n >= Math.min(99, p.stock)}
                            onClick={() => change(id, n + 1)}
                          >
                            <Plus size={16} />
                          </button>
                          <button
                            aria-label="Remove"
                            onClick={() => change(id, 0)}
                          >
                            <Trash2 size={16} />
                          </button>
                        </div>
                      </div>
                      {p && money(n * p.price_cents)}
                    </div>
                  ))}
                  <div className="row">
                    <strong>Total</strong>
                    <strong>{money(total)}</strong>
                  </div>
                  {blocked && (
                    <p>Remove unavailable items or reduce their quantity.</p>
                  )}
                  <button
                    className="primary"
                    disabled={blocked}
                    onClick={() => open("Review order")}
                  >
                    Checkout <ArrowRight />
                  </button>
                </>
              ))}
            {panel === "Review order" && (
              <>
                {lines.map((l) => (
                  <p key={l.id}>
                    {l.n} × {l.p?.name} · {money(l.n * (l.p?.price_cents || 0))}
                  </p>
                ))}
                <p>
                  {simulated
                    ? "Test checkout only. No real money will move."
                    : "This creates a pending order. Online payments are unavailable."}
                </p>
                <button className="primary" onClick={checkout}>
                  Place order · {money(total)}
                </button>
                <button onClick={() => open("Your bag")}>Back to bag</button>
              </>
            )}
            {(panel === "Orders" || panel === "Order placed") && (
              <>
                {!orders.length && <p>No orders yet.</p>}
                {orders.map((o) => (
                  <section className="order stack" key={o.id}>
                    <div className="row">
                      <strong>#{o.id.slice(0, 8)}</strong>
                      {money(o.total_cents)}
                    </div>
                    <small>
                      {new Date(o.created_at).toLocaleDateString()} ·{" "}
                      {o.status.replaceAll("_", " ")}
                    </small>
                    {o.lines.map((l) => (
                      <p key={l.product_id}>
                        {l.quantity} × {l.name}
                      </p>
                    ))}
                    {o.status === "pending_payment" && simulated && (
                      <>
                        <button
                          className="primary"
                          onClick={() => pay(o, "approved")}
                        >
                          Simulate approval
                        </button>
                        <button onClick={() => pay(o, "declined")}>
                          Simulate decline
                        </button>
                      </>
                    )}
                    {["payment_failed", "simulated_paid"].includes(
                      o.status,
                    ) && (
                      <button
                        onClick={() =>
                          run(async () => {
                            setReceipt(await api("/payments/" + o.id));
                            open("Payment receipt");
                          })
                        }
                      >
                        View receipt <ArrowUpRight size={16} />
                      </button>
                    )}
                  </section>
                ))}
              </>
            )}
            {panel === "Payment receipt" && receipt && (
              <>
                <h3>Simulation {receipt.outcome}</h3>
                <p>{money(receipt.amount_cents)} · No real payment taken.</p>
                <small>{receipt.id}</small>
                <button className="primary" onClick={history}>
                  View orders
                </button>
              </>
            )}
            {panel === "Seller studio" && (
              <>
                <form
                  className="stack"
                  onSubmit={(e) => {
                    e.preventDefault();
                    const d = new FormData(e.currentTarget);
                    void run(async () => {
                      setProfile(
                        await api("/sellers/me", "PUT", {
                          ...Object.fromEntries(d),
                          version: profile?.version || 0,
                        }),
                      );
                      tell("Profile saved.");
                    });
                  }}
                >
                  <label>
                    Shop name
                    <input
                      name="display_name"
                      required
                      maxLength={100}
                      defaultValue={profile?.display_name}
                    />
                  </label>
                  <label>
                    About the shop
                    <textarea
                      name="description"
                      maxLength={2000}
                      defaultValue={profile?.description}
                    />
                  </label>
                  <button className="outline">Save profile</button>
                </form>
                <div className="row">
                  <h3>Inventory</h3>
                  <button
                    className="primary"
                    onClick={() => {
                      edit(undefined);
                      open("New listing");
                    }}
                  >
                    <Plus size={16} />
                    New listing
                  </button>
                </div>
                {inventory.map((p) => (
                  <div key={p.id} className="line">
                    <Photo p={p} />
                    <div className="grow">
                      <strong>{p.name}</strong>
                      <small className="block">
                        {p.active ? p.stock + " in stock" : "Archived"} ·{" "}
                        {money(p.price_cents)}
                      </small>
                    </div>
                    {p.active && (
                      <button
                        className="outline"
                        onClick={() =>
                          run(async () => {
                            edit(await api("/catalog/" + p.id));
                            open("Edit listing");
                          })
                        }
                      >
                        Edit
                      </button>
                    )}
                  </div>
                ))}
              </>
            )}
            {(panel === "New listing" || panel === "Edit listing") && (
              <form className="stack" onSubmit={listing}>
                <label>
                  Product name
                  <input
                    name="name"
                    defaultValue={editing?.name}
                    maxLength={160}
                    required
                  />
                </label>
                {!editing && (
                  <label>
                    SKU
                    <input
                      name="sku"
                      required
                      pattern="[A-Za-z0-9._\-]+"
                      maxLength={64}
                    />
                  </label>
                )}
                <label>
                  Description
                  <textarea
                    name="description"
                    maxLength={4000}
                    defaultValue={editing?.description}
                  />
                </label>
                <label>
                  Price (USD)
                  <input
                    name="price"
                    type="number"
                    required
                    step=".01"
                    min=".01"
                    defaultValue={editing && editing.price_cents / 100}
                  />
                </label>
                <label>
                  Stock
                  <input
                    name="stock"
                    type="number"
                    required
                    min="0"
                    defaultValue={editing?.stock}
                  />
                </label>
                <label>
                  Image (JPEG or PNG)
                  <input
                    name="file"
                    type="file"
                    accept="image/jpeg,image/png"
                  />
                </label>
                <button className="primary">Save listing</button>
                {editing && (
                  <button
                    type="button"
                    onClick={() => {
                      if (confirm("Archive this listing?"))
                        void run(async () => {
                          await api(
                            "/catalog/" +
                              editing.id +
                              "?version=" +
                              editing.version,
                            "DELETE",
                          );
                          await load();
                          await seller();
                        });
                    }}
                  >
                    Archive listing
                  </button>
                )}
              </form>
            )}
          </fieldset>
        </Dialog>
      )}
    </>
  );
}
function App() {
  const [user, set] = useState<User | null>(),
    [error, fail] = useState("");
  useEffect(() => {
    session()
      .then(set)
      .catch((e) => fail(e.message));
  }, []);
  if (!configured || error)
    return (
      <main className="welcome">
        <Brand />
        <p>
          {error ||
            "Configure the API and Cognito settings before building the storefront."}
        </p>
        <button className="primary" onClick={() => location.reload()}>
          Retry
        </button>
      </main>
    );
  if (user === undefined)
    return (
      <div className="welcome">
        <Brand />
        Opening the shop…
      </div>
    );
  return user ? (
    <Shop user={user} />
  ) : (
    <Access done={() => location.reload()} />
  );
}
createRoot(document.getElementById("root")!).render(<App />);
