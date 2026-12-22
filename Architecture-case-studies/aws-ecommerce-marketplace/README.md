# Grove | Homewares marketplace

Grove brings independent sellers and shoppers together in one storefront. Sellers upload product photos, publish listings and manage stock. Shoppers browse the collection, add items to their bag and follow their orders through checkout.

[Explore the AWS architecture](docs/architecture/README.md) / [Read the design decisions](docs/decisions/README.md) / [Try the demo](frontend/README.md#run-locally)

![Grove storefront with a collection of homewares and product listings](docs/architecture/storefront.png)

## Who gets the last mug?

Two shoppers add the same mug to their bags. The seller has only one left.

Grove lets both shoppers keep browsing. Adding a product to a bag doesn't reserve it, so an abandoned bag can't tie up a seller's stock. The trade-off is that an item can sell out before a shopper reaches checkout.

When the first order goes through, Grove sets the mug aside. If the shopper loses their connection and tries again, Grove recognizes the original order. If payment is declined, the mug goes back on sale.

## Explore the case study

- [Checkout and inventory](docs/architecture/README.md#how-checkout-protects-the-last-item) explains how Grove prevents duplicate orders and overselling.
- [AWS service choices](docs/decisions/README.md) compares the alternatives and explains when each decision might change.
- [Validation results](docs/validation.md) covers the local shopping and selling journeys, including simulated payments.
- [Cost analysis](docs/cost-optimization.md) shows which parts of the design drive monthly costs.

[Back to the architecture portfolio](../../README.md)
