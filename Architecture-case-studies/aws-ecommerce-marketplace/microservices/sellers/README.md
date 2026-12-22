# Sellers API

Approved merchants can create and edit a storefront profile and inspect their own inventory. A Cognito administrator controls membership in the sellers group. This API does not grant privileges. Seller IDs come from signed access-token subjects and match Catalog's seller_id.

| Method | Path | Behavior |
| --- | --- | --- |
| PUT | /sellers/me | Create with version 0 or replace using the current version. Returns 409 on a stale edit. |
| GET | /sellers/me | Read the caller's own profile. |
| GET | /sellers/{seller_id} | Any authenticated shopper can read the public profile. |
| GET | /sellers/me/inventory | Seller-only inventory including archived listings, stock, SKU and product versions. Use limit and after for paging. |
| GET | /health | Check profile and inventory view access. |

Example first PUT

```json
{"display_name":"Maple Studio","description":"Handmade tableware","version":0}
```

Profile names are display labels. Use the seller UUID for identity. Inventory edits go through Catalog. Profiles are optional for users already approved through Cognito.

Create a sellers database login and secret. Apply [001_sellers.sql](001_sellers.sql) after the updated Catalog migration. Configure db_secrets.sellers and image_tags.sellers. Run the [integrated tests](../README.md) to verify profile visibility and seller isolation.
