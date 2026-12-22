BEGIN;
CREATE SCHEMA IF NOT EXISTS sellers;
CREATE TABLE IF NOT EXISTS sellers.profiles (
    seller_id uuid PRIMARY KEY,
    display_name varchar(100) NOT NULL,
    description varchar(2000) NOT NULL,
    version bigint NOT NULL DEFAULT 1
);
CREATE OR REPLACE VIEW sellers.inventory AS
SELECT seller_id, id, sku, name, price_cents, stock, active, version, image_id
FROM catalog.products;
GRANT USAGE ON SCHEMA sellers TO sellers;
GRANT SELECT, INSERT, UPDATE (display_name, description, version) ON sellers.profiles TO sellers;
GRANT SELECT ON sellers.inventory TO sellers;
COMMIT;
