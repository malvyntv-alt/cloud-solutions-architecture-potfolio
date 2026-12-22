BEGIN;
CREATE SCHEMA IF NOT EXISTS payments;
CREATE TABLE IF NOT EXISTS payments.receipts (
    id uuid PRIMARY KEY,
    order_id uuid NOT NULL UNIQUE REFERENCES orders.purchases(id),
    customer uuid NOT NULL,
    request_id uuid NOT NULL,
    amount_cents bigint NOT NULL CHECK (amount_cents > 0),
    outcome text NOT NULL CHECK (outcome IN ('approved','declined')),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (customer, request_id)
);

-- This is a sandbox settlement operation. The caller never supplies an amount.
CREATE OR REPLACE FUNCTION payments.simulate(
    buyer uuid, purchase uuid, request_key uuid, receipt uuid, decision text
) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    purchase_row orders.purchases%ROWTYPE;
    previous payments.receipts%ROWTYPE;
    line jsonb;
BEGIN
    SELECT * INTO purchase_row FROM orders.purchases
    WHERE customer = buyer AND id = purchase FOR UPDATE;
    IF NOT FOUND THEN RETURN 'missing'; END IF;

    SELECT * INTO previous FROM payments.receipts WHERE order_id = purchase;
    IF FOUND THEN
        IF previous.request_id = request_key AND previous.outcome = decision THEN
            RETURN 'replay';
        END IF;
        RETURN 'conflict';
    END IF;
    IF purchase_row.status <> 'pending_payment' THEN RETURN 'conflict'; END IF;

    INSERT INTO payments.receipts(id, order_id, customer, request_id, amount_cents, outcome)
    VALUES (receipt, purchase, buyer, request_key, purchase_row.total_cents, decision);
    IF decision = 'declined' THEN
        -- Use the same lock ordering as checkout, including archived listings.
        FOR line IN SELECT value FROM jsonb_array_elements(purchase_row.lines)
                    ORDER BY value->>'product_id' LOOP
            UPDATE catalog.products SET stock = stock + (line->>'quantity')::integer,
                version = version + 1 WHERE id = (line->>'product_id')::uuid;
            IF NOT FOUND THEN RAISE EXCEPTION 'Missing product for stock restoration'; END IF;
        END LOOP;
    END IF;
    UPDATE orders.purchases SET status = CASE WHEN decision = 'approved'
        THEN 'simulated_paid' ELSE 'payment_failed' END WHERE id = purchase;
    RETURN 'created';
END;
$$;
REVOKE ALL ON FUNCTION payments.simulate(uuid,uuid,uuid,uuid,text) FROM PUBLIC;
GRANT USAGE ON SCHEMA payments TO payments;
GRANT EXECUTE ON FUNCTION payments.simulate(uuid,uuid,uuid,uuid,text) TO payments;
GRANT SELECT ON payments.receipts TO payments;
COMMIT;
