import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/models/furniture_product.dart';
import 'package:forgeroom/services/design_pdf.dart';

DesignReport _report({
  String title = 'Calm Japandi living room',
  List<String>? layout,
  List<String>? ideas,
  bool isDemo = false,
  int? budgetRm,
}) =>
    DesignReport(
      budgetRm: budgetRm,
      title: title,
      roomType: 'Living room',
      style: 'Japandi',
      description: 'A calm room.',
      dimensions:
          const RoomDimensions(lengthM: 4.2, widthM: 3.6, heightM: 2.8),
      vlmAnalysis: '',
      layoutRecommendations: layout ?? ['Sofa on the long wall', 'Rug centred'],
      colorPalette: const [
        ColorSwatchEntry(name: 'Oat — warm', hex: '#E8DCC8'),
        ColorSwatchEntry(name: 'Clay', hex: '#A84E2A'),
      ],
      decorationIdeas: ideas ?? ['Paper lantern', 'Linen throw'],
      furniture: const [
        FurnitureProduct(name: 'KIVIK Sofa', price: 'RM1,299', retailer: 'IKEA'),
        FurnitureProduct(name: 'ÅRSTID Floor lamp', price: 'RM449', retailer: 'IKEA'),
        FurnitureProduct(name: 'LACK Table', price: 'RM99', retailer: 'IKEA'),
        FurnitureProduct(name: 'Oak shelf', retailer: 'IKEA'),
      ],
      isDemo: isDemo,
    );

int _pages(List<int> bytes) =>
    RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<List<int>> build(DesignReport r) async =>
      buildDesignPdf(r, fonts: await DesignPdfFonts.load());

  test('makes a PDF with at least 2 pages', () async {
    final b = await build(_report());
    expect(latin1.decode(b.sublist(0, 4)), '%PDF');
    expect(_pages(b), greaterThanOrEqualTo(2));
  });

  test('works without a render', () async {
    final b = await buildDesignPdf(_report(),
        fonts: await DesignPdfFonts.load(), render: null);
    expect(latin1.decode(b.sublist(0, 4)), '%PDF');
  });

  test('long plans build with no overflow', () async {
    final long = List.filled(70, 'word').join(' ').substring(0, 300);
    final b = await build(_report(
      title: 'T' * 60,
      layout: List.filled(6, long),
      ideas: List.filled(5, long),
    ));
    // Plan text this size fits on page 2, so only the floor is asserted here.
    expect(_pages(b), greaterThanOrEqualTo(2));
  });

  test('very long plans flow onto more pages', () async {
    final long = List.filled(70, 'word').join(' ').substring(0, 300);
    final b = await build(_report(
      layout: List.filled(40, long),
      ideas: List.filled(5, long),
    ));
    expect(_pages(b), greaterThanOrEqualTo(3));
  });

  test('demo report builds', () async {
    await build(_report(isDemo: true));
  });

  test('a budget design builds', () async {
    final b = await build(_report(budgetRm: 2000));
    expect(b, isNotEmpty);
  });

  test('file name uses the title', () {
    expect(designPdfFileName(_report()),
        'ForgeRoom - Calm Japandi living room.pdf');
  });

  test('file name drops characters a file path cannot hold', () {
    expect(designPdfFileName(_report(title: 'Bed/study: "cosy"? <1|2>\\')),
        'ForgeRoom - Bed-study- -cosy-- -1-2--.pdf');
  });
}
