# Grove | Homewares marketplace

Grove brings independent sellers and shoppers together in one storefront. Sellers publish listings and manage stock. Shoppers browse the collection, fill their bags and place orders.

**Design focus** &mdash; Prevent overselling when two shoppers want the last item and avoid duplicate orders when a buyer retries checkout.

[Architecture](#aws-architecture) / [Service choices](docs/decisions/README.md) / [Local demo](frontend/README.md#run-locally) / [Validation](docs/validation.md)

![Grove storefront with a collection of homewares and product listings](docs/architecture/storefront.png)

## AWS architecture

[![Grove AWS design showing the storefront, sign-in, marketplace services, data stores and order processing](docs/architecture/marketplace.svg)](docs/architecture/marketplace.png)

[View full size](docs/architecture/marketplace.png) / [Explore the architecture](docs/architecture/README.md) / [Read the design decisions](docs/decisions/README.md)

## Who gets the last mug?

Two shoppers add the same mug to their bags. The seller has only one left.

Grove lets both shoppers keep browsing. Adding a product to a bag doesn't reserve it, so an abandoned bag can't tie up a seller's stock. The trade-off is that an item can sell out before a shopper reaches checkout.

When the first order goes through, Grove sets the mug aside. If the shopper loses their connection and tries again, Grove recognizes the original order. If payment is declined, the mug goes back on sale.

[![How the six marketplace services work together, from product listings to checkout and order processing](docs/architecture/services.svg)](docs/architecture/services.png)

[View full size](docs/architecture/services.png) / [Follow an order through the services](docs/architecture/README.md#microservices-and-event-processing)

## More architecture views

<details>
<summary>Network design and private access</summary>

[![Network routes across two Availability Zones and access to private services](docs/architecture/network.svg)](docs/architecture/network.png)

</details>

<details>
<summary>How a service update reaches shoppers</summary>

[![Release process from code review through image publishing and deployment](docs/architecture/delivery.svg)](docs/architecture/delivery.png)

</details>

<details>
<summary>How marketplace data can be recovered in another region</summary>

[![Regional backup copies and manual recovery steps](docs/architecture/recovery.svg)](docs/architecture/recovery.png)

</details>

## Explore the case study

- [Checkout and inventory](docs/architecture/README.md#how-checkout-protects-the-last-item) explains how Grove prevents duplicate orders and overselling.
- [AWS service choices](docs/decisions/README.md) compares the alternatives and explains when each decision might change.
- [Validation results](docs/validation.md) covers the local shopping and selling journeys, including simulated payments.
- [Cost analysis](docs/cost-optimization.md) shows which parts of the design drive monthly costs.

[Back to the architecture portfolio](../../README.md)
