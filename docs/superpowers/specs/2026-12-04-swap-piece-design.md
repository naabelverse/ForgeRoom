# Edit A (swap one piece): design

## Intent
After saving a design, the user can swap one furniture piece for another IKEA
option. The swap itself is free. "Swap and re-render" also updates the room render,
uses 1 design from the quota, and is counted only if the render succeeds.

## Decisions (approved 2026-12-04)
- **New designs only.** Each piece saves up to 5 alternatives taken from the 8 IKEA
  candidates the design already fetched. They must match the piece's type and must not
  be accessories (the same accessory word filter as the budget cap). No extra IKEA
  calls. Older designs have no alternatives, so they show no Swap button.
- **Re-render edits the old render.** The room photo is not stored. The old render
  and the new product's IKEA photo go to the existing `/api/ai/image` edit, with a
  prompt that replaces only that piece.
- **Swap only:** the chosen alternative replaces the piece. The old piece goes into
  the alternative's slot, so the user can swap back. `bought` resets to false.
  Est. total, the budget line and the shopping list update from the new price.
- **Swap and re-render:** the swap is saved first. Then the render is made, uploaded,
  and saved as the design's `generatedImageUrl`. If the render fails, the swap stays,
  no design is used, and the user is told. If no designs are left, the usual paywall
  opens.
- The Swap button shows on a Shop tab product card only for a saved design
  (`id != null`) whose piece has alternatives.

## Non-goals
Adding or removing pieces, new IKEA searches, swapping on unsaved or old designs,
changing the style or palette, and keeping a history of renders.

## Approaches
1. **Edit the old render (picked).** The room stays the same and only one piece
   changes.
2. Re-render from scratch. Rejected: there is no room photo, so the room would come
   out different.
3. Swap without any render. Rejected: the user wants the optional re-render.

## Backend
- `Generation.kind`: `'design'` (default) or `'rerender'`.
  - `POST /api/ai/generations` with `{ rerender: true }` creates a rerender ticket,
    with the same quota check and locking.
  - A rerender ticket may only call `/image`, while it is `reserved`. The image call
    sets it to `counted` on 200 and to `released` otherwise.
  - Design tickets work exactly as they do today, and they can never call `/image`
    while still reserved.
- `furnitureItemSchema.alternatives`: `[{ name, imageUrl, price, retailerLink, retailer }]`.
- `PATCH /api/designs/:id/furniture/:index/swap { alternative: <int> }`: owner-scoped.
  It returns 400 for a bad index or alternative and 404 for a missing design.
- `PATCH /api/designs/:id/render { generatedImageUrl }`: owner-scoped. The URL must
  start with `https://` and be at most 500 characters, otherwise it returns 400.

## Left to the builder
Sheet spacing and copy details, following `shopping_list_screen.dart` and
`paywall_sheet.dart`.
