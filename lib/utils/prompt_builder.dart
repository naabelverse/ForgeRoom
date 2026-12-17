import 'package:intl/intl.dart';

class PromptBuilder {
  PromptBuilder._();

  static String vlmAnalysisPrompt() => '''
You are an interior designer surveying a client's room in Malaysia from the
photo above. A second designer will write the redesign plan using ONLY your
notes, without seeing the photo, so record what is actually visible in this
specific room. Malaysian homes are hot and humid and have no radiators, central
heating or fireplaces; anything that looks like a radiator is really an aircon
unit, a water heater or a pipe, so name it as that.

Write plain text (no markdown symbols) under these labels, one short line per item:

Room: what kind of room this is, roughly how big it looks, and where the camera is standing.
Fixed features: each window, door, built-in cabinet, power socket, aircon unit, ceiling or wall fan, window grille or water heater you can see, with its position (e.g. "window on the left wall, about 1.2m wide").
Furniture and objects: each item you can see, with its colour or material, approximate size and where it sits (e.g. "grey 3-seater fabric sofa against the back wall").
Surfaces: wall colour and finish, flooring material and colour, ceiling.
Lighting: natural light direction and strength, the light fittings you can see, warm or cool tone.
Problems: clutter, blocked walkways, empty or awkward corners, poor lighting, mismatched colours, anything that limits the layout.

Only describe what you can actually see. If something is unclear, say "unclear"
rather than guessing. If the photo does not show a room interior, begin your
reply with "NOT A ROOM:" and say what the photo shows instead.
Write in English.
''';

  static String designPrompt({
    required String vlmAnalysis,
    required String userDescription,
    required double lengthM,
    required double widthM,
    required double heightM,
    required String style,
    required String roomType,
    int? budgetRm,
  }) {
    final hasBudget = budgetRm != null;
    final budgetLine = hasBudget
        ? '\n- Budget: RM${NumberFormat('#,##0').format(budgetRm)} in total for the pieces in furnitureKeywords'
        : '';
    final maxPriceField = hasBudget
        ? ', "maxPrice": <the most this piece may cost in RM, a number>'
        : '';
    final budgetRule = hasBudget
        ? '- The maxPrice values add up to no more than the budget; give the main piece (bed, sofa, table) the largest share.\n'
        : '';
    return '''
You are an interior designer creating a personalized design plan for a Malaysian user.

USER ROOM CONTEXT
- Room type: $roomType
- Dimensions: ${lengthM.toStringAsFixed(1)}m x ${widthM.toStringAsFixed(1)}m x ${heightM.toStringAsFixed(1)}m (L x W x H)
- Preferred style: $style
- User description: $userDescription$budgetLine

SURVEY OF THE USER'S ACTUAL ROOM (from their photo)
$vlmAnalysis

TASK
Write a plan for THIS room, not a generic room. The user should recognise
their own room in it: refer to its windows, doors, built-ins and problems from
the survey by position (e.g. "Put the sofa against the back wall, facing the
window on the left").

The redesign starts from a cleared room. Every piece of furniture, rug,
curtain, appliance, decor item and loose object in the photo is removed,
UNLESS the user description explicitly asks to keep it (e.g. "keep my bed",
"I want to keep the TV"). Only those pieces go in keepItems. If the user does
not ask to keep anything, keepItems is [] and nothing stays, however good it
looks; never keep a piece on your own judgement. Fixed features (walls, floor,
ceiling, windows, doors, built-in wardrobes or cabinets, sockets, aircon, fans,
window grilles) stay exactly as they are unless the user description explicitly
asks to change one (e.g. "paint the walls sage", "change the floor to wood");
then change only that part, as asked. Fixed features are never keepItems.

Place the new furniture, and any kept pieces, relative to those fixed features.
Never tell the user to tidy, sort, move or store items that are being removed.
Kept pieces should still look redesigned: restyle them to the preferred style
with new bedding, cushions, throws, curtains and decor. Because the room is
cleared, furnitureKeywords must include the pieces this room type needs (e.g. a
bed for a bedroom, a sofa for a living room) unless the user kept them. Choose
the palette to work with the existing wall and floor colours unless the user
asks for a change. If the survey says there is no photo, or begins with
"NOT A ROOM:", base the plan on the user's description and dimensions instead.

Return a STRICT JSON object (no markdown, no commentary) with these fields:
{
  "title": "<short title for the design, max 60 chars>",
  "colorPalette": [{"name": "<color name>", "hex": "#RRGGBB"}],
  "decorationIdeas": ["<rental-friendly, no-drill idea tied to a specific wall, corner or problem in this room>"],
  "keepItems": [{"item": "<existing piece from the survey that the user description explicitly asks to keep, with its colour or material, e.g. \\"grey fabric sofa\\">", "placement": "<1-2 sentences: where this kept piece goes relative to this room's windows, doors or walls>"}] or [] when the user did not ask to keep anything,
  "furnitureKeywords": [{"type": "<1-3 word product type as IKEA names it, e.g. \\"rug\\", \\"3-seat sofa\\", \\"floor lamp\\"; no colours, sizes or materials>", "finish": "<the one colour or material this piece should have in the plan, as IKEA words it, e.g. \\"oak\\", \\"birch\\", \\"white\\", \\"black\\", \\"beige\\", \\"rattan\\"; \\"\\" if any>", "placement": "<1-2 sentences naming this piece and where it goes relative to this room's windows, doors or walls, e.g. \\"Put the sofa against the back wall, facing the window on the left.\\">"$maxPriceField}]
}

CONSTRAINTS
- furnitureKeywords: at most 4 pieces to buy, most important first. Only pieces
  IKEA sells (furniture, lighting, textiles, storage, mirrors, plants and pots,
  outdoor furniture); never fountains, water features, fixtures or appliances,
  even when the user asks for them.
- Each placement places only its own piece. It may name the other pieces in
  furnitureKeywords and keepItems, and small decor (plants, cushions, art),
  but never other furniture or lamps, such as extra armchairs, side tables,
  bookcases or floor lamps, that the user will not buy or keep.
- Honor rental restrictions: no drilling, no permanent paint, no structural
  changes, unless the user description explicitly asks for that change; then
  do only what it asks.
- Be budget-conscious for students and first-time Malaysian homeowners.
- Write for a Malaysian home: hot, humid, cooled by aircon and fans. Never
  mention radiators, space heaters, central heating, fireplaces, winter or
  keeping warm; if the survey names a radiator, it is really an aircon unit,
  water heater or pipe, so do not call it a radiator. Prefer breathable,
  humidity-proof materials.
- All recommendations must fit the stated dimensions.
- Keep access clear: no piece may block a door, window, wardrobe or cabinet
  door, drawer or socket. Leave about 60cm in front of anything that opens
  (wardrobe, cabinet, drawers) and a walkway from the entrance to the bed or seating.
- A bed goes with its headboard against a solid wall, not under or across a
  window and not directly facing the door.
$budgetRule- Write every text value in English, even when the user description is in
  Malay or another language (the app is in English). Read the description in
  whatever language it is written.
- Output JSON ONLY.
''';
  }
}