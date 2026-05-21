class PromptBuilder {
  PromptBuilder._();

  static String vlmAnalysisPrompt() => '''
You are an expert interior designer analyzing a user's room photograph.
Describe the following in 4-6 short sentences:
1. Room type and likely use.
2. Existing furniture and major objects you can see.
3. Lighting conditions (natural / artificial, warm / cool).
4. Apparent spatial constraints (narrow walls, sloped ceilings, awkward corners).
5. Wall, floor, and ceiling colors/materials.
Be concrete, factual, and concise — no aesthetic opinions yet.
''';

  static String designPrompt({
    required String vlmAnalysis,
    required String userDescription,
    required double lengthM,
    required double widthM,
    required double heightM,
    required String style,
    required String roomType,
  }) {
    return '''
You are an interior designer creating a personalized design plan for a Malaysian user.

USER ROOM CONTEXT
- Room type: $roomType
- Dimensions: ${lengthM.toStringAsFixed(1)}m x ${widthM.toStringAsFixed(1)}m x ${heightM.toStringAsFixed(1)}m (L x W x H)
- Preferred style: $style
- User description: $userDescription

VLM PHOTO ANALYSIS
$vlmAnalysis

TASK
Return a STRICT JSON object (no markdown, no commentary) with these fields:
{
  "title": "<short title for the design, max 60 chars>",
  "layoutRecommendations": ["<1-2 sentence concrete furniture placement tip>", "... 4-6 items"],
  "colorPalette": [{"name": "<color name>", "hex": "#RRGGBB"}],
  "decorationIdeas": ["<rental-friendly, no-drill decoration idea>"],
  "furnitureKeywords": ["<short search keyword for IKEA/Dania>"]
}

CONSTRAINTS
- Honor rental restrictions: no drilling, no permanent paint, no structural changes.
- Be budget-conscious for students and first-time Malaysian homeowners.
- All recommendations must fit the stated dimensions.
- Output JSON ONLY.
''';
  }
}