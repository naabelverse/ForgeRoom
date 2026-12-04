import 'dart:async';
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
int _swaps = 0; // odd = swapped, even = swapped back
bool _ticketDown = false;

class _Storage extends StorageService {
  _Storage() : super(AuthService());
  @override
  Future<DesignReport> swapPiece(String designId, int index, int alternative) async {
    _log.add('swap');
    _swaps++;
    return _design(swapped: _swaps.isOdd);
  }

  @override
  Future<String?> uploadImage(Uint8List bytes, {String contentType = 'image/png', bool private = false}) async {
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

class _FailingStorage extends _Storage {
  @override
  Future<DesignReport> swapPiece(String designId, int index, int alternative) async =>
      throw Exception('500');
}

class _Billing extends BillingService {
  _Billing({this.quota = false}) : super(AuthService());
  final bool quota;
  @override
  Future<String> startGeneration({bool rerender = false}) async {
    _log.add('ticket');
    if (_ticketDown) throw Exception('offline');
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

/// A render that only finishes when the test completes [done].
class _SlowImageGen extends ImageGenService {
  _SlowImageGen(this.done) : super(AuthService());
  final Completer<Uint8List?> done;
  @override
  Future<Uint8List?> swapInRender({
    required Uint8List render,
    required FurnitureProduct oldPiece,
    required FurnitureProduct newPiece,
  }) =>
      done.future;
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
    _swaps = 0;
    _ticketDown = false;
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

  test('re-render: swap, ticket, render, upload, setRender; result rerendered', () async {
    final flow = _flow(bytes: Uint8List.fromList([9]));
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0, rerender: true));
    expect(r, SwapResult.rerendered);
    expect(_log, ['swap', 'ticket', 'render GLOSTAD 2-seat sofa->KIVIK sofa', 'upload', 'setRender']);
    expect(flow.report!.generatedImageUrl, 'https://x/new.png');
    expect(flow.auth.generationId, isNull);
  });

  test('re-render with no designs left swaps back and returns quotaExceeded', () async {
    final flow = _flow(quota: true);
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0, rerender: true));
    expect(r, SwapResult.quotaExceeded);
    expect(_log, ['swap', 'ticket', 'swap']);
    expect(flow.billingState, isNotNull);
    expect(flow.report!.furniture.first.name, 'GLOSTAD 2-seat sofa');
  });

  test('re-render failure keeps the swap and returns renderFailed', () async {
    final flow = _flow(bytes: null);
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0, rerender: true));
    expect(r, SwapResult.renderFailed);
    expect(_log, ['swap', 'ticket', 'render GLOSTAD 2-seat sofa->KIVIK sofa']);
    expect(flow.report!.furniture.first.name, 'KIVIK sofa');
  });

  test('render ok but upload fails returns renderNotSaved', () async {
    _uploadFails = true;
    final flow = _flow(bytes: Uint8List.fromList([9]));
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0, rerender: true));
    expect(r, SwapResult.renderNotSaved);
    expect(_log, ['swap', 'ticket', 'render GLOSTAD 2-seat sofa->KIVIK sofa', 'upload']);
  });

  test('a failed swap takes no ticket, so no design is held', () async {
    final flow = DesignFlowProvider(
        auth: AuthService(), storage: _FailingStorage(), billing: _Billing(), imageGen: _ImageGen());
    flow.history = [_design()];
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0, rerender: true));
    expect(r, SwapResult.failed);
    expect(_log, isEmpty);
  });

  test('a ticket error swaps back and returns failed', () async {
    _ticketDown = true;
    final flow = _flow(bytes: Uint8List.fromList([9]));
    final r = await _withHttp(() => flow.swapPiece(_design(), 0, 0, rerender: true));
    expect(r, SwapResult.failed);
    expect(_log, ['swap', 'ticket', 'swap']);
    expect(flow.report!.furniture.first.name, 'GLOSTAD 2-seat sofa');
    expect(flow.auth.generationId, isNull);
  });

  Future<void> pump(WidgetTester tester, DesignReport d, {bool quota = false, ImageGenService? imageGen}) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final flow = DesignFlowProvider(auth: AuthService(), storage: _Storage(), billing: _Billing(quota: quota), imageGen: imageGen)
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

  Future<void> pickAndRun(WidgetTester tester, String action) async {
    await tester.tap(find.text('Swap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('KIVIK sofa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
  }

  testWidgets('Swap only closes the sheet and says Swapped.', (tester) async {
    await pump(tester, _design());
    await pickAndRun(tester, 'Swap only · free');
    expect(find.text('Swap the GLOSTAD 2-seat sofa'), findsNothing);
    expect(find.text('Swapped.'), findsOneWidget);
  });

  testWidgets('re-render with no designs left opens the paywall, no snackbar', (tester) async {
    await pump(tester, _design(), quota: true);
    await _withHttp(() async => pickAndRun(tester, 'Swap and re-render · uses 1 design'));
    expect(find.text('Maybe later'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  Future<void> swipeDown(WidgetTester tester) async {
    await tester.drag(find.text('Swap the GLOSTAD 2-seat sofa'), const Offset(0, 600));
    await tester.pumpAndSettle();
  }

  testWidgets('an idle Swap sheet closes with a swipe down', (tester) async {
    await pump(tester, _design());
    await tester.tap(find.text('Swap'));
    await tester.pumpAndSettle();
    await swipeDown(tester);
    expect(find.text('Swap the GLOSTAD 2-seat sofa'), findsNothing);
  });

  testWidgets('a swipe down does not close the sheet while re-rendering', (tester) async {
    final done = Completer<Uint8List?>();
    await pump(tester, _design(), imageGen: _SlowImageGen(done));
    await tester.runAsync(() async {
      await http.runWithClient(() async {
        await tester.tap(find.text('Swap'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('KIVIK sofa'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Swap and re-render · uses 1 design'));
        // Let the swap, ticket and old-render download finish; the render hangs.
        for (var i = 0; i < 20 && !find.textContaining('Re-rendering').evaluate().isNotEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      }, () => MockClient((_) async => http.Response.bytes([1, 2, 3], 200)));
    });
    expect(find.text('Re-rendering… about 40 seconds'), findsOneWidget);
    await tester.drag(find.text('Swap the GLOSTAD 2-seat sofa'), const Offset(0, 600));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Swap the GLOSTAD 2-seat sofa'), findsOneWidget, reason: 'swipe must not close a busy sheet');
    await tester.binding.handlePopRoute(); // back button
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Swap the GLOSTAD 2-seat sofa'), findsOneWidget, reason: 'back must not close a busy sheet');
    done.complete(null);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Swapped. The new render failed, so no design was used.'), findsOneWidget);
  });
}
