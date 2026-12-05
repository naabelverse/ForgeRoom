import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:forgeroom/utils/theme.dart';
import 'package:forgeroom/widgets/design_rating_card.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/models/design_rating.dart';
import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/billing_service.dart';
import 'package:forgeroom/services/storage_service.dart';
import 'package:forgeroom/utils/constants.dart';

DesignReport _design({String? id, String? localId}) => DesignReport(
      id: id,
      localId: localId,
      title: 'T',
      roomType: 'Living room',
      style: 'Japandi',
      description: '',
      dimensions: const RoomDimensions(lengthM: 4, widthM: 4, heightM: 2.7),
      vlmAnalysis: '',
      layoutRecommendations: const [],
      colorPalette: const [],
      decorationIdeas: const [],
      furniture: const [],
    );

var _uploads = <bool>[]; // private flag per upload
DesignReport? _saved;
bool _uploadThrows = false;
bool _saveThrows = false;
var _deleted = <String>[];

class _Storage extends StorageService {
  _Storage() : super(AuthService());
  @override
  Future<String?> uploadImage(Uint8List bytes,
      {String contentType = 'image/png', bool private = false}) async {
    _uploads.add(private);
    if (_uploadThrows) throw Exception('boom');
    return 'https://x/room.jpg';
  }

  @override
  Future<void> deleteImage(String url) async => _deleted.add(url);

  @override
  Future<DesignReport> saveDesign(DesignReport report) async {
    if (_saveThrows) throw Exception('offline');
    _saved = report;
    return _design(id: 'd1').copyWith(roomPhotoUrl: report.roomPhotoUrl);
  }

  @override
  Future<DesignReport> rateDesign(String id, DesignRating r) async =>
      _design(id: id).copyWith(rating: r);
}

DesignFlowProvider _flow() => DesignFlowProvider(
    auth: AuthService(), storage: _Storage(), billing: BillingService(AuthService()));

void main() {
  dotenv.testLoad();
  for (final url in ['https://evil.example/api/images/1', '${AppConstants.apiBaseUrl}@evil.example/api/images/1']) {
  test('fetchOwnImage skips foreign host $url without a request', () async {
    var hit = false;
    final out = await http.runWithClient(
        () => StorageService(AuthService()).fetchOwnImage(url),
        () => MockClient((_) async {
              hit = true;
              return http.Response('x', 200);
            }));
    expect(out, isNull);
    expect(hit, false);
  });
  }

  testWidgets('a failed Love it reverts the selection', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DesignRatingCard(
                rating: null, onSubmit: (_) async => throw Exception('no')))));
    await tester.tap(find.text('Love it'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't save your rating. Try again."), findsOneWidget);
    final pill = tester.widget<Material>(
        find.ancestor(of: find.text('Love it'), matching: find.byType(Material)).first);
    expect(pill.color, ForgeColors.paper);
  });

  setUp(() {
    _uploads = [];
    _saved = null;
    _uploadThrows = false;
    _saveThrows = false;
    _deleted = [];
    SharedPreferences.setMockInitialValues({});
  });

  test('DesignRating round-trip and report without rating', () {
    final r = DesignRating.fromJson({
      'value': 'down',
      'reasons': ['other'],
      'comment': 'x',
      'ratedAt': '2026-12-05T00:00:00.000Z',
    });
    expect(r.liked, false);
    expect(r.ratedAt, isNotNull);
    expect(r.toJson(), {'value': 'down', 'reasons': ['other'], 'comment': 'x'});
    expect(const DesignRating(liked: true).toJson(),
        {'value': 'up', 'reasons': <String>[], 'comment': ''});
    final d = DesignReport.fromJson({'title': 'T'});
    expect(d.rating, isNull);
    expect(d.toJson().containsKey('rating'), false);
  });

  test('imageContentType sniffs magic bytes', () {
    expect(imageContentType(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0, 0])), 'image/png');
    expect(imageContentType(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])), 'image/jpeg');
    expect(
        imageContentType(Uint8List.fromList(
            [0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50])),
        'image/webp');
  });

  test('save uploads the room photo privately and stores the url', () async {
    final flow = _flow()
      ..roomPhoto = Uint8List.fromList([0xFF, 0xD8, 0xFF])
      ..report = _design(localId: 'l1');
    await flow.saveCurrentReport();
    expect(_uploads, [true]);
    expect(_saved!.roomPhotoUrl, 'https://x/room.jpg');
  });

  test('upload failure still saves, without the photo url', () async {
    _uploadThrows = true;
    final flow = _flow()
      ..roomPhoto = Uint8List.fromList([0xFF, 0xD8, 0xFF])
      ..report = _design(localId: 'l1');
    await flow.saveCurrentReport();
    expect(_saved, isNotNull);
    expect(_saved!.roomPhotoUrl, isNull);
  });

  test('a report opened from History is not saved again', () async {
    final r = _design(id: 'd1');
    final flow = _flow()
      ..roomPhoto = Uint8List.fromList([0xFF, 0xD8, 0xFF])
      ..report = r;
    expect(await flow.saveCurrentReport(), same(r));
    expect(_uploads, isEmpty);
    expect(_saved, isNull);
  });

  test('a failed save deletes the photo it just uploaded and rethrows', () async {
    _saveThrows = true;
    final flow = _flow()
      ..roomPhoto = Uint8List.fromList([0xFF, 0xD8, 0xFF])
      ..report = _design(localId: 'l1');
    await expectLater(flow.saveCurrentReport(), throwsException);
    expect(_deleted, ['https://x/room.jpg']);
  });

  test('a failed save without a photo deletes nothing', () async {
    _saveThrows = true;
    final flow = _flow()..report = _design(localId: 'l1');
    await expectLater(flow.saveCurrentReport(), throwsException);
    expect(_deleted, isEmpty);
  });

  test('rateCurrentReport updates report and history, keeps localId', () async {
    final flow = _flow()
      ..report = _design(id: 'd1', localId: 'l1')
      ..history = [_design(id: 'd1')];
    await flow.rateCurrentReport(const DesignRating(liked: false, reasons: ['other']));
    expect(flow.report!.rating!.liked, false);
    expect(flow.report!.localId, 'l1');
    expect(flow.history.first.rating!.liked, false);
  });
}
