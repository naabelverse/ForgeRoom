# TODO

Work that is agreed but can't be done yet, with what it is waiting for.

## Admin console

- **Refunds + Bayarcash re-check** (admin round 3, item 6).
  - **Waiting on:** a refund endpoint from Bayarcash. Phase 2 payments are live and a real sandbox FPX payment passed end to end on 2026-12-09, but the Bayarcash v3 API reference has no refund endpoint. The re-check button can use `GET /v3/transactions?order_number=` already.
  - **Then:** add a refund action on the Payments page, plus a button that re-checks a payment's status with Bayarcash.
  - See `docs/superpowers/specs/2026-12-08-admin-round-3-design.md` (item 6).
