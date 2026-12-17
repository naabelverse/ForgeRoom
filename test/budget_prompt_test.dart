import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/services/llm_service.dart';
import 'package:forgeroom/utils/prompt_builder.dart';

String prompt(int? b) => PromptBuilder.designPrompt(
    vlmAnalysis: 'v',
    userDescription: 'd',
    lengthM: 4,
    widthM: 3,
    heightM: 2.8,
    style: 'Japandi',
    roomType: 'Bedroom',
    budgetRm: b);

void main() {
  test('no budget leaves the prompt without budget or maxPrice', () {
    expect(prompt(null), isNot(contains('Budget:')));
    expect(prompt(null), isNot(contains('maxPrice')));
  });
  test('a budget puts the figure and per-piece maxPrice in the prompt', () {
    expect(prompt(2000), contains('- Budget: RM2,000 in total'));
    expect(prompt(2000), contains('"maxPrice"'));
    expect(prompt(2000), contains('- The maxPrice values add up'));
  });
  test('draft reads maxPrice as number, numeric string or null', () {
    final d = LlmDesignDraft.fromJson({
      'furnitureKeywords': [
        {'type': 'bed', 'finish': 'oak', 'maxPrice': 900},
        {'type': 'rug', 'maxPrice': '150'},
        {'type': 'lamp'},
        'mirror',
        {'type': 'desk', 'maxPrice': '1,200'},
        {'type': 'chair', 'maxPrice': 'RM450'},
      ]
    });
    expect(d.furnitureMaxPrices, [900.0, 150.0, null, null, 1200.0, 450.0]);
  });
  test('DesignReport round-trips budgetRm and old designs load with null', () {
    const r = DesignReport(
      title: 'T',
      roomType: 'Bedroom',
      style: 'Modern',
      description: '',
      dimensions: RoomDimensions(lengthM: 3, widthM: 3, heightM: 2.7),
      vlmAnalysis: '',
      layoutRecommendations: [],
      colorPalette: [],
      decorationIdeas: [],
      furniture: [],
      budgetRm: 2000,
    );
    expect(DesignReport.fromJson(r.toJson()).budgetRm, 2000);
    expect(r.copyWith(isFavourite: true).budgetRm, 2000);
    final j = r.toJson()..remove('budgetRm');
    expect(DesignReport.fromJson(j).budgetRm, isNull);
  });

  // Runs 10, 13, 19, 20 (AQ): a Malay description gave mixed-language results.
  test('both prompts ask for English output', () {
    expect(prompt(null), contains('Write every text value in English, even when the user description is in'));
    expect(PromptBuilder.vlmAnalysisPrompt(), contains('Write in English.'));
  });

  // 2026-12-17: the plan talked about a radiator; Malaysian homes use aircon.
  test('both prompts set a Malaysian home with no radiators', () {
    expect(PromptBuilder.vlmAnalysisPrompt(), contains('anything that looks like a radiator is really an aircon'));
    expect(prompt(null), contains('Never\n  mention radiators'));
    expect(PromptBuilder.vlmAnalysisPrompt(), isNot(contains('fan or radiator')));
  });

  // 2026-12-17: the layout named armchairs that were not in the shopping list.
  test('layout places only pieces the user buys or keeps', () {
    // Run D: a free-text layout still named a bookcase, so each piece now has
    // its own placement and the model writes no free layout.
    expect(prompt(null), contains('"placement": "<1-2 sentences naming this piece'));
    expect(prompt(null), isNot(contains('"layoutRecommendations"')));
    expect(prompt(null), contains('bookcases or floor lamps, that the user will not buy or keep'));
  });

  test('layout comes from kept then bought pieces, first 4 only, old plans still parse', () {
    final d = LlmDesignDraft.fromJson({
      'layoutRecommendations': ['Put a tall bookcase by the window.'],
      'keepItems': [{'item': 'grey sofa', 'placement': 'Keep the sofa on the left wall.'}],
      'furnitureKeywords': [
        {'type': 'rug', 'finish': '', 'placement': 'Rug under the sofa.'},
        {'type': 'coffee table', 'finish': 'oak', 'placement': 'Table in front of the sofa.'},
        {'type': 'tv bench', 'finish': '', 'placement': ''},
        {'type': 'floor lamp', 'finish': '', 'placement': 'Lamp by the window.'},
        {'type': 'bookcase', 'finish': '', 'placement': 'Bookcase in the alcove.'},
      ],
    });
    expect(d.layoutRecommendations, [
      'Keep the sofa on the left wall.',
      'Rug under the sofa.',
      'Table in front of the sofa.',
      'Lamp by the window.',
    ]);
    expect(d.keepItems, ['grey sofa']);
    final old = LlmDesignDraft.fromJson({
      'layoutRecommendations': ['Sofa on the long wall.'],
      'keepItems': ['grey sofa'],
      'furnitureKeywords': ['rug'],
    });
    expect(old.layoutRecommendations, ['Sofa on the long wall.']);
    expect(old.keepItems, ['grey sofa']);
  });

  // 2026-12-17: fixed features change only when the user asks in About the room.
  test('fixed features and rental limits give way only to the user description', () {
    expect(prompt(null), contains('stay exactly as they are unless the user description explicitly\nasks to change one'));
    expect(prompt(null), contains('no structural\n  changes, unless the user description explicitly asks for that change'));
  });
}
