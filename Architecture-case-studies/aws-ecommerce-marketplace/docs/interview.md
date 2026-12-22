# Grove interview walkthrough

[Project overview](../README.md) / [Local setup and shutdown](../frontend/README.md) / [Architecture diagram](architecture/marketplace.png)

## A five-minute demo

Start the local demo before presenting. Keep the diagram open in another tab. Use synthetic data and keep the local session endpoint private.

| Time | Show | Explain |
| --- | --- | --- |
| 0:00 | Open the collection and select Cloud Mug. | Two shoppers can add the same last item. The stock decision happens at checkout. |
| 0:40 | In Sell, find the listing and note its stock. Add one mug to the bag. | The demo identity has both roles. In AWS, the proposed design uses Cognito and seller authorization. |
| 1:30 | Place the order and simulate a decline. Return to inventory and compare the count. | The pending order consumed one unit. The decline should restore that unit exactly once. |
| 2:30 | Add the mug again, place a fresh order, simulate approval and reopen the receipt in Orders. | A new purchase has its own identity. No funds moved. |
| 3:15 | Trace the diagram from the browser to Orders and then the queue. | Separate static delivery, authenticated traffic and asynchronous work. Point out where an event can be duplicated. |
| 4:20 | Open the [cost comparison](cost-optimization.md) and [review](well-architected.md). | Explain the decision to run locally and identify the cloud tests still needed. |

If Docker is unavailable, use the [storefront screenshot](architecture/storefront.png), [order tests](../microservices/orders/test_orders.py) and [event diagram](architecture/services.png) to walk through the same sequence.

## Questions to prepare for

**What if the checkout response times out?**

Retry with the original idempotency key. The order also has a buyer and cart-version uniqueness constraint. Together they guard against a second inventory deduction for the same cart.

**What if the shopper edits the cart during cleanup?**

Cleanup is conditional on the purchased version. A later edit changes the version, so the worker leaves that cart intact. This favors preserving user changes over immediately emptying the bag.

**What if the queue receives the same event twice?**

A worker can publish successfully and crash before recording success. A future fulfillment consumer must deduplicate on order ID and event type and verify payment status before shipping. The current consumer logs identifiers.

**What would you validate first on AWS?**

Trace one authorized request and one forbidden seller action through the real authentication and private routing path. Local emulation cannot establish that AWS permissions and network controls work together.

**How fast can the system recover?**

That remains unmeasured. The daily schedule describes backup frequency. A [rehearsal](runbooks/recovery.md#recovery-rehearsal) must establish which copy is usable and how long restoration, reconciliation and traffic cutover take.
