import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/screens/loading_screen.dart';
import 'package:forgeroom/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('each step draws its illustration at full size', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final flow = DesignFlowProvider(auth: AuthService());
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: const MaterialApp(home: LoadingScreen()),
    ));

    final art = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_ArtPainter');
    for (final stage in [
      DesignFlowStage.analyzingImage,
      DesignFlowStage.generatingDesign,
      DesignFlowStage.fetchingProducts,
      DesignFlowStage.renderingImage,
    ]) {
      flow.stage = stage;
      flow.notifyListeners(); // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      await tester.pump(const Duration(seconds: 1));
      final size = tester.getSize(art.last);
      expect(size.width, greaterThan(100), reason: '$stage art is ${size.width}x${size.height}');
    }
  });
}
