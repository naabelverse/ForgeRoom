# PDF share (mockup "PDF B") — short design

Approved 2026-12-04. First of four features (PDF B → Shopping list B → Budget A → Edit A).

## Intent
Let a user send a whole design as one tidy file (family, landlord, contractor),
instead of only the plain-text share that exists today.

## Approaches
1. **`pdf` + `printing` packages in the app** — chosen. `PdfPreview` gives preview,
   download and share on web (PWA) and Android; no backend change.
2. PDF built on the backend — more work and server load, no clear gain.
3. Browser print — web only; Android gets nothing.

## Design
- The Share icon on the report opens a **PDF preview** screen (mockup PDF B) with
  **Download** and **Share**.
- Page 1: "FORGEROOM" + date, title, room · size · style, the render, the palette,
  the shopping list with the estimated total.
- Page 2: layout steps, decoration ideas, and the "AI can make mistakes" note.
- Fonts: Young Serif (headings) and Albert Sans (body), as in the app.

## Builder's calls (user can change)
- "Share as text" stays as a small link on the preview screen, so today's text share is not lost.
- Demo designs are marked "Demo" on the PDF.
- If the render cannot be loaded, the PDF is still made without it.

## Non-goals
- IKEA product photos in the PDF (browsers may block them by CORS; the mockup has none).
