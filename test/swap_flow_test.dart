import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/models/billing.dart';
import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/models/furniture_product.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/report_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/billing_service.dart';
import 'package:forgeroom/services/image_gen_service.dart';
import 'package:forgeroom/services/storage_service.dart';

const _alt = FurnitureProduct(name: 'KIVIK sofa', retailer: 'IKEA', price: 'RM 2,000');
const _old = FurnitureProduct(
    name: 'GLOSTAD 2-seat sofa', retailer: 'IKEA', price: 'RM 1,650', alternatives: [_alt]);

DesignReport _design({String? id = 'd1', bool swapped = false, String? render = 'https://x/r.png'}) =>
    DesignReport(
      id: id,
      title: 'T',
      roomType: 'Living room',
      style: 'Japandi',
      description: '',
      dimensions: const RoomDimensions(lengthM: 4, widthM: 4, heightM: 2.7),
      vlmAnalysis: '',
      layoutRecommendations: const [],
      colorPalette: const [],
      decorationIdeas: const [],
      generatedImageUrl: render,
      furniture: [swapped ? _alt : _old],
    );

final _log = <String>[];
bool _uploadFails = false;

class _Storage extends StorageService {
  _Storage() : super(AuthService());
  @override
  Future<DesignReport> swapPiece(String designId, int index, int alternative) async {
    _log.add('swap');
    return _design(swapped: true);
  }

  @override
  Future<String?> uploadImage(Uint8List bytes, {String contentType = 'image/png'}) async {
    _log.add('upload');
    if (_uploadFails) return null;
    return 'https://x/new.png';
  }

  @override
  Future<DesignReport> setRender(String designId, String url) async {
    _log.add('setRender');
    return _design(swapped: true, render: url);
  }
}

class _Billing extends BillingService {
  _Billing({this.quota = false}) : super(AuthService());
  final bool quota;
  @override
  Future<String> startGeneration({bool rerender = false}) async {
    _log.add('ticket');
    if (quota) {
      throw QuotaExceeded(Billing(
          plan: 'free', quota: 2, used: 2, remaining: 0, price: '15', paymentsEnabled: false, canBuy: false));
    }
    return 'gen1';
  }

  @override
  Future<Billing> me() async => Billing(
      plan: 'free', quota: 2, used: 1, remaining: 1, price: '15', paymentsEnabled: false, canBuy: false);
}

class _ImageGen extends ImageGenService {
  _ImageGen({this.bytes}) : super(AuthService());
  final Uint8List? bytes;
  @override
  Future<Uint8List?> swapInRender({
    required Uint8List render,
    required FurnitureProduct oldPiece,
    required FurnitureProduct newPiece,
  }) async {
    _log.add('render ${oldPiece.name}->${newPiece.name}');
    return bytes;
  }
}

DesignFlowProvider _flow({bool quota = false, Uint8List? bytes}) {
  final flow = DesignFlowProvider(
      auth: AuthService(),
      storage: _Storage(),
      billing: _Billing(quota: quota),
      imageGen: _ImageGen(bytes: bytes));
  flow.history = [_design()];
  flow.report = _design();
  return flow;
}

Future<T> _withHttp<T>(Future<T> Function() body) => http.runWithClient(
    body, () => MockClient((_) async => http.Response.bytes([1, 2, 3], 200)));

void main() {
  dotenv.testLoad();
  setUp(() {
    _log.clear();
    _uploadFails = false;
    SharedPreferences.setMockInitialValues({});
  });

  test('swap only replaces the piece in history and report, no ticket', () async {
    final flow = _flow();
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0));
    expect(r, SwapResult.swapped);
    expect(_log, ['swap']);
    expect(flow.history.first.furniture.first.name, 'KIVIK sofa');
    expect(flow.report!.furniture.first.name, 'KIVIK sofa');
  });

  test('re-render: ticket, swap, render, upload, setRender; result rerendered', () async {
    final flow = _flow(bytes: Uint8List.fromList([9]));
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0, rerender: true));
    expect(r, SwapResult.rerendered);
    expect(_log, ['ticket', 'swap', 'render GLOSTAD 2-seat sofa->KIVIK sofa', 'upload', 'setRender']);
    expect(flow.report!.generatedImageUrl, 'https://x/new.png');
    expect(flow.auth.generationId, isNull);
  });

  test('re-render with no designs left returns quotaExceeded and does not swap', () async {
    final flow = _flow(quota: true);
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0, rerender: true));
    expect(r, SwapResult.quotaExceeded);
    expect(_log, ['ticket']);
    expect(flow.billingState, isNotNull);
    expect(flow.report!.furniture.first.name, 'GLOSTAD 2-seat sofa');
  });

  test('re-render failure keeps the swap and returns renderFailed', () async {
    final flow = _flow(bytes: null);
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0, rerender: true));
    expect(r, SwapResult.renderFailed);
    expect(_log, ['ticket', 'swap', 'render GLOSTAD 2-seat sofa->KIVIK sofa']);
    expect(flow.report!.furniture.first.name, 'KIVIK sofa');
  });

  test('render ok but upload fails returns renderNotSaved', () async {
    _uploadFails = true;
    final flow = _flow(bytes: Uint8List.fromList([9]));
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0, rerender: true));
    expect(r, SwapResult.renderNotSaved);
    expect(_log, ['ticket', 'swap', 'render GLOSTAD 2-seat sofa->KIVIK sofa', 'upload']);
  });

  Future<void> pump(WidgetTester tester, DesignReport d) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final flow = DesignFlowProvider(auth: AuthService(), storage: _Storage(), billing: _Billing())
      ..viewReport(d);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: flow),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
      ],
      child: const MaterialApp(home: ReportScreen()),
    ));
  }

  testWidgets('Swap shows only for a saved design with alternatives', (tester) async {
    await pump(tester, _design());
    await tester.pumpAndSettle();
    expect(find.text('Swap'), findsOneWidget);
  });

  testWidgets('no Swap for an unsaved design', (tester) async {
    await pump(tester, _design(id: null));
    await tester.pumpAndSettle();
    expect(find.text('Swap'), findsNothing);
  });

  testWidgets('tapping Swap opens the sheet listing the alternatives', (tester) async {
    await pump(tester, _design());
    await tester.tap(find.text('Swap'));
    await tester.pumpAndSettle();
    expect(find.text('Swap the GLOSTAD 2-seat sofa'), findsOneWidget);
    expect(find.text('KIVIK sofa'), findsOneWidget);
    expect(find.textContaining('+RM 350'), findsOneWidget);
    await tester.tap(find.text('KIVIK sofa'));
    await tester.pumpAndSettle();
    expect(find.text('Swap only · free'), findsOneWidget);
    expect(find.text('Swap and re-render · uses 1 design'), findsOneWidget);
  });
}
