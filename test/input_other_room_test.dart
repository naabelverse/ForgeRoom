import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/screens/input_screen.dart';
import 'package:forgeroom/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Other room: a typed room replaces the chip; a preset name picks '
      'the preset', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final flow = DesignFlowProvider(auth: AuthService());
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: const MaterialApp(home: Scaffold(body: InputScreen())),
    ));
    await tester.pumpAndSettle();

    Future<void> typeOther(String chip, String room) async {
      await tester.tap(find.text(chip).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, room);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
    }

    await typeOther('Other', '  Bathroom ');
    expect(flow.roomType, 'Bathroom');
    expect(find.text('Other'), findsOneWidget); // budget's chip remains

    await typeOther('Bathroom', 'kitchen');
    expect(flow.roomType, 'Kitchen');
    expect(find.text('Other'), findsNWidgets(2));
  });
}
