import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/widgets/admin_table.dart';
import 'package:forgeroom/admin/widgets/admin_widgets.dart';

void main() {
  testWidgets('palette strip draws its colours at full height (they were 0 px tall)', (tester) async {
    final colors = paletteColors([
      {'name': 'Warm Cream', 'hex': '#EFE6D5'},
      {'name': 'Moss Sage', 'hex': '#7C8B6A'},
    ]);
    expect(colors, hasLength(2));
    await tester.pumpWidget(MaterialApp(home: Center(child: PaletteStrip(colors, width: 90, height: 18))));
    final bars = find.descendant(of: find.byType(PaletteStrip), matching: find.byType(ColoredBox));
    expect(bars, findsNWidgets(2));
    expect(tester.getSize(bars.first).height, greaterThan(14)); // 18 minus the hairline border
  });

  testWidgets('a full flex cell keeps a gap before the next column, fixed columns keep their width', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 420,
          child: AdminTable<String>(
            columns: [
              AdminColumn('Name', (r) => Text(r, maxLines: 1, overflow: TextOverflow.ellipsis)),
              AdminColumn('Sign-in', width: 84, (r) => const Text('Google')),
              AdminColumn('Role', width: 70, (r) => const Text('User')),
            ],
            rows: const ['A name long enough to fill its whole column'],
            idOf: (r) => r,
            page: 1,
            total: 1,
          ),
        ),
      ),
    ));
    // Was 0: "Noor AzamiGoogle" at 1024 px.
    final name = find.textContaining('A name long');
    expect(tester.getTopLeft(find.text('Google')).dx - tester.getTopRight(name).dx, greaterThanOrEqualTo(12));
    final cell = find.ancestor(of: find.text('Google'), matching: find.byType(SizedBox)).first;
    expect(tester.getSize(cell).width, 84);
  });

  testWidgets('a table too wide for its space scrolls sideways instead of squeezing its flex column', (tester) async {
    Widget table(double width) => MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: width,
              child: AdminTable<String>(
                columns: [
                  AdminColumn('When', width: 132, (r) => const Text('7 Dec')),
                  AdminColumn('User', (r) => Text(r, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  AdminColumn('Result', width: 300, (r) => const Text('OK')),
                ],
                rows: const ['Aina'],
                idOf: (r) => r,
                page: 1,
                total: 1,
              ),
            ),
          ),
        );
    // 32 padding + 132 + (90 + 16) + 300 = 570.
    await tester.pumpWidget(table(400));
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.getSize(find.text('Aina')).width, greaterThan(0)); // Generations' User was 0 px at 1024
    await tester.pumpWidget(table(570));
    expect(find.byType(SingleChildScrollView), findsNothing);
  });

  testWidgets('confirm dialog keeps Cancel beside the confirm pill, not stacked above it', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () => confirmDestructive(c,
              title: 'Grant 30 days Pro?', body: 'They get Pro for 30 days with no payment.', confirmLabel: 'Grant', destructive: false),
          child: const Text('go'),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Cancel')).dy, tester.getCenter(find.text('Grant')).dy);
    expect(tester.getSize(find.byType(PillButton)).width, lessThan(200)); // as wide as its label
  });

  test('ownerName names a deleted account', () {
    expect(ownerName({'name': 'Aina'}), 'Aina');
    expect(ownerName(null), 'Deleted user');
  });

  testWidgets('detail line reads label and value to screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: Column(children: [DetailLine('Plan', 'Free'), DetailLine('Phone', '')]))));
    expect(find.bySemanticsLabel('Plan: Free'), findsOneWidget);
    expect(find.bySemanticsLabel('Phone: —'), findsOneWidget);
    semantics.dispose();
  });
}
