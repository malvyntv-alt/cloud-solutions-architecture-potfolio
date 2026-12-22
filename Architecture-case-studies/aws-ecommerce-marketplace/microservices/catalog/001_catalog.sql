BEGIN;
CREATE SCHEMA IF NOT EXISTS catalog;
CREATE TABLE IF NOT EXISTS catalog.products (
    id uuid PRIMARY KEY,
    seller_id uuid NOT NULL,
    sku varchar(64) NOT NULL,
    name varchar(160) NOT NULL,
    description text NOT NULL,
    price_cents integer NOT NULL CHECK (price_cents > 0),
    stock integer NOT NULL CHECK (stock >= 0),
    active boolean NOT NULL DEFAULT true,
    version bigint NOT NULL DEFAULT 1,
    UNIQUE (seller_id, sku)
);
ALTER TABLE catalog.products ADD COLUMN IF NOT EXISTS image_id uuid;
GRANT USAGE ON SCHEMA catalog TO catalog;
GRANT SELECT, INSERT, UPDATE (name, description, price_cents, stock, active, version, image_id)
    ON catalog.products TO catalog;
COMMIT;
