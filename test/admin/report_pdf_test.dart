import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/report_pdf.dart';
import 'package:forgeroom/services/design_pdf.dart';

Map<String, dynamic> reportFixture() => {
      'month': '2026-11',
      'generatedAt': '2026-12-01T02:00:00.000Z',
      'current': {
        'newUsers': 18,
        'activeUsers': 40,
        'avgDailyActive': 6.5,
        'designs': 120,
        'cost': 12.3456,
        'likedPct': 88,
      },
      'previous': {
        'newUsers': 12,
        'activeUsers': 30,
        'avgDailyActive': 5,
        'designs': 90,
        'cost': 9.5,
        'likedPct': 83,
      },
      'daily': [
        for (var i = 1; i <= 30; i++) {'date': '2026-11-${i.toString().padLeft(2, '0')}', 'n': i % 7},
      ],
      'ai': {
        'calls': {'vlm': 100, 'llm': 100, 'image': 80, 'ikea': 50},
        'cost': {'vlm': 1.0, 'llm': 2.0, 'image': 8.0, 'ikea': 0.0},
        'total': 11.0,
        'okRate': 97.5,
        'avgMs': 4200,
      },
      'ratings': {
        'rated': 50,
        'up': 44,
        'down': 6,
        'feedbackCount': 12,
        'feedbackAvg': 4.25,
        'support': 5,
        'supportResolved': 4,
        'topStyle': {'name': 'Japandi', 'n': 20},
      },
      'budget': {'amount': 50, 'pct': 24},
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('changeLabel', () {
    expect(changeLabel(18, 12), '+50%');
    expect(changeLabel(5, 0), '—');
    expect(changeLabel(null, 3), '—');
    expect(changeLabel(88, 83, points: true), '+5 pts');
    expect(changeLabel(9, 10), '-10%');
    expect(changeLabel(4, 4), '0%');
  });

  test('reportMonths lists 12 months, newest first', () {
    final m = reportMonths(DateTime(2026, 1, 15));
    expect(m.length, 12);
    expect(m.take(2), ['2026-01', '2025-12']);
    expect(m.last, '2025-02');
  });

  test('reportFileName', () {
    expect(reportFileName('2026-11'), 'forgeroom-report-2026-11.pdf');
  });

  test('buildReportPdf builds one page from a full report', () async {
    final bytes = await buildReportPdf(reportFixture(), fonts: await DesignPdfFonts.load());
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    // Page objects are uncompressed, so this counts pages (not /Pages).
    expect(RegExp(r'/Type\s*/Page(?!s)').allMatches(String.fromCharCodes(bytes)).length, 1);
  });

  test('buildReportPdf builds with a part-month (8 days) of daily rows', () async {
    final r = reportFixture()
      ..['daily'] = [
        for (var i = 1; i <= 8; i++) {'date': '2026-11-0$i', 'n': i},
      ];
    final bytes = await buildReportPdf(r, fonts: await DesignPdfFonts.load());
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('buildReportPdf builds with a peak of 1 user', () async {
    final r = reportFixture()
      ..['daily'] = [
        {'date': '2026-11-01', 'n': 1},
      ];
    final bytes = await buildReportPdf(r, fonts: await DesignPdfFonts.load());
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('buildReportPdf builds with nulls and no daily rows', () async {
    final empty = {'newUsers': 0, 'activeUsers': null, 'avgDailyActive': null, 'designs': 0, 'cost': 0, 'likedPct': null};
    final r = {
      'month': '2026-11',
      'generatedAt': '2026-12-01T02:00:00.000Z',
      'current': empty,
      'previous': empty,
      'daily': [],
      'ai': {
        'calls': {'vlm': 0, 'llm': 0, 'image': 0, 'ikea': 0},
        'cost': {'vlm': 0, 'llm': 0, 'image': 0, 'ikea': 0},
        'total': 0,
        'okRate': null,
        'avgMs': null,
      },
      'ratings': {
        'rated': 0,
        'up': 0,
        'down': 0,
        'feedbackCount': 0,
        'feedbackAvg': null,
        'support': 0,
        'supportResolved': 0,
        'topStyle': null,
      },
      'budget': null,
    };
    final bytes = await buildReportPdf(r, fonts: await DesignPdfFonts.load());
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
