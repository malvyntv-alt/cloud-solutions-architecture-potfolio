BEGIN;
CREATE SCHEMA IF NOT EXISTS orders;
CREATE TABLE IF NOT EXISTS orders.purchases (
    id uuid PRIMARY KEY,
    customer uuid NOT NULL,
    request_id uuid NOT NULL,
    cart_version bigint NOT NULL,
    lines jsonb NOT NULL,
    total_cents bigint NOT NULL CHECK (total_cents > 0),
    status text NOT NULL DEFAULT 'pending_payment',
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (customer, request_id),
    UNIQUE (customer, cart_version)
);
CREATE TABLE IF NOT EXISTS orders.outbox (
    order_id uuid REFERENCES orders.purchases(id),
    kind text CHECK (kind IN ('publish', 'clear')),
    due timestamptz NOT NULL DEFAULT now(),
    attempts integer NOT NULL DEFAULT 0,
    PRIMARY KEY (order_id, kind)
);
CREATE INDEX IF NOT EXISTS outbox_due ON orders.outbox (due);

-- Only this function can change catalog stock on behalf of the orders role.
CREATE OR REPLACE FUNCTION orders.take_stock(product uuid, qty integer)
RETURNS TABLE (name text, seller_id uuid, price_cents integer)
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    UPDATE catalog.products AS p
       SET stock = p.stock - qty, version = p.version + 1
     WHERE p.id = product AND p.active AND qty BETWEEN 1 AND 99 AND p.stock >= qty
    RETURNING p.name::text, p.seller_id, p.price_cents;
$$;
REVOKE ALL ON FUNCTION orders.take_stock(uuid, integer) FROM PUBLIC;
GRANT USAGE ON SCHEMA orders TO orders;
GRANT EXECUTE ON FUNCTION orders.take_stock(uuid, integer) TO orders;
GRANT SELECT, INSERT ON orders.purchases TO orders;
GRANT SELECT, INSERT, UPDATE, DELETE ON orders.outbox TO orders;
COMMIT;
