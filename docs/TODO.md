# TODO

Work that is agreed but can't be done yet, with what it is waiting for.

## Admin console

- **Refunds through the Bayarcash API** (admin round 3, item 6).
  - **Done:** the Payments detail panel has "Check with Bayarcash" (`GET /v3/transactions?order_number=`, applies a missed success or a refund made in Bayarcash) and "Mark as refunded" (records a refund sent outside the app and ends the pass).
  - **Waiting on:** a refund endpoint from Bayarcash. The v3 API reference has none, so the money still goes back by hand.
  - **Then:** make "Mark as refunded" call that endpoint before it records the refund.
