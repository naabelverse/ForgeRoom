import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/billing.dart';
import '../services/billing_service.dart';
import '../models/design_rating.dart';
import '../models/design_report.dart';
import '../models/furniture_product.dart';
import '../utils/default_style.dart';
import '../utils/price_format.dart';
import '../services/auth_service.dart';
import '../services/furniture_api_service.dart';
import '../services/image_gen_service.dart';
import '../services/llm_service.dart';
import '../services/storage_service.dart';
import '../services/vlm_service.dart';

enum DesignFlowStage {
  idle,
  analyzingImage,
  generatingDesign,
  fetchingProducts,
  renderingImage,
  done,
  quotaExceeded,
  error,
}

enum SwapResult { swapped, rerendered, renderFailed, renderNotSaved, quotaExceeded, failed }

class DesignFlowProvider extends ChangeNotifier {
  DesignFlowProvider({
    required this.auth,
    VlmService? vlm,
    LlmService? llm,
    FurnitureApiService? furniture,
    StorageService? storage,
    ImageGenService? imageGen,
    BillingService? billing,
  })  : vlm = vlm ?? VlmService(auth),
        llm = llm ?? LlmService(auth),
        furniture = furniture ?? FurnitureApiService(auth),
        storage = storage ?? StorageService(auth),
        imageGen = imageGen ?? ImageGenService(auth),
        billing = billing ?? BillingService(auth);

  final AuthService auth;
  final VlmService vlm;
  final LlmService llm;
  final FurnitureApiService furniture;
  final StorageService storage;
  final ImageGenService imageGen;
  final BillingService billing;

  Billing? billingState;

  /// The last [refreshBilling] failed, so the UI offers a retry instead of hiding the plan.
  bool billingFailed = false;

  int _billingGen = 0; // bumped on sign-out so an in-flight refresh is dropped

  Future<void> refreshBilling() async {
    final gen = _billingGen;
    Billing? result;
    try {
      result = await billing.me();
    } catch (_) {}
    if (gen != _billingGen) return;
    billingState = result;
    billingFailed = result == null;
    notifyListeners();
  }

  void clearBilling() {
    _billingGen++;
    billingState = null;
    billingFailed = false;
    notifyListeners();
    unawaited(SharedPreferences.getInstance().then((p) => p.remove(_pendingKey)));
  }

  static const _pendingKey = 'pending_payment'; // "<orderNumber>|<epoch ms>"
  static const _pendingTtl = Duration(hours: 2);

  /// Opens Bayarcash's FPX page in a new tab (the app stays open behind it)
  /// and remembers the order so the app can pick up the result on return.
  Future<void> startCheckout({Future<bool> Function(Uri, {String? webOnlyWindowName})? launch}) async {
    final c = await billing.checkout();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingKey, '${c.orderNumber}|${DateTime.now().millisecondsSinceEpoch}');
    final open = launch ?? ((u, {webOnlyWindowName}) => launchUrl(u, webOnlyWindowName: webOnlyWindowName));
    final uri = Uri.parse(c.url);
    // A blocked pop-up: go there in this tab; the return page links back.
    if (!await open(uri) && !await open(uri, webOnlyWindowName: '_self')) {
      throw Exception("Couldn't open the payment page.");
    }
  }

  bool _checkingPayment = false;

  /// After a checkout, or when opened from the return page's link
  /// ([linkStatus] = ?payment=), polls billing every 3s for up to 30s until the
  /// payment settles. Returns the message to show, or null.
  Future<String?> checkPendingPayment({String? linkStatus, Duration every = const Duration(seconds: 3)}) async {
    if (_checkingPayment || !auth.isAuthenticated) return null;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_pendingKey)?.split('|');
    String? order;
    if (saved != null && saved.length == 2) {
      final at = DateTime.fromMillisecondsSinceEpoch(int.tryParse(saved[1]) ?? 0);
      if (DateTime.now().difference(at) < _pendingTtl) {
        order = saved[0];
      } else {
        await prefs.remove(_pendingKey);
      }
    }
    if (order == null && linkStatus == null) return null;
    const failed = 'Payment failed or was cancelled';
    // No order here (e.g. the link opened in another browser): trust only the server's Pro.
    if (order == null && linkStatus == 'failed') return failed;
    _checkingPayment = true;
    try {
      for (var i = 0; i < 10; i++) {
        if (i > 0) await Future.delayed(every);
        await refreshBilling();
        final b = billingState;
        if (b == null) continue;
        final pro = b.isPro && b.proUntil != null ? "You're on Pro until ${DateFormat('d MMM').format(b.proUntil!)}" : null;
        if (order == null) {
          if (pro != null) return pro;
          continue;
        }
        if (b.lastOrder != order || b.lastStatus == null || b.lastStatus == 'pending') continue;
        await prefs.remove(_pendingKey);
        return b.lastStatus == 'paid' ? pro : failed;
      }
      return null; // still pending: the next resume checks again
    } finally {
      _checkingPayment = false;
    }
  }

  Uint8List? roomPhoto;
  String description = '';
  double lengthM = 4;
  double widthM = 3;
  double heightM = 2.8;
  String style = DefaultStylePreference.fallbackStyle;
  String roomType = '';
  int? budgetRm;

  // The Explore mood the current design was started from, if any (e.g.
  // 'Moody & Bold'). Single source of truth for "Suggested for this mood" in
  // the style picker — never inferred from the seeded description. Empty when
  // the design wasn't started from a mood.
  String mood = '';

  // True once the user (or an Explore deep-link) has explicitly chosen a style
  // for the current design. While false, [loadDefaultStyle] may seed the style
  // from the saved preference; once true, an explicit pick always wins.
  bool _styleChosen = false;

  // The style a pristine form starts on — the resolved "Default style"
  // preference. Used as the baseline for [hasUnsavedInput] and [reset] so a
  // freshly-seeded default doesn't read as unsaved work. Updated by
  // [loadDefaultStyle]; starts equal to [style].
  String _defaultStyle = DefaultStylePreference.fallbackStyle;

  DesignFlowStage stage = DesignFlowStage.idle;
  String? error;
  DesignReport? report;
  List<DesignReport> history = const [];

  void setPhoto(Uint8List? b) {
    roomPhoto = b;
    notifyListeners();
  }

  void setDescription(String s) {
    description = s;
    notifyListeners();
  }

  void setDimensions({double? l, double? w, double? h}) {
    if (l != null) lengthM = l;
    if (w != null) widthM = w;
    if (h != null) heightM = h;
    notifyListeners();
  }

  void setStyle(String s) {
    style = s;
    _styleChosen = true;
    notifyListeners();
  }

  void setRoomType(String s) {
    roomType = s;
    notifyListeners();
  }

  void setBudget(int? rm) {
    budgetRm = rm;
    notifyListeners();
  }

  void setMood(String s) {
    mood = s;
    notifyListeners();
  }

  void viewReport(DesignReport r) {
    report = r;
    notifyListeners();
  }

  /// Seeds [style] from the saved "Default style" preference for a fresh
  /// design. Called when the Input screen is entered. No-op once the user (or
  /// an Explore deep-link) has explicitly chosen a style, so a per-design
  /// choice always wins over the default. "Auto" resolves to the fallback
  /// style, which equals the form's starting value, so it changes nothing.
  Future<void> loadDefaultStyle() async {
    final resolved = await DefaultStylePreference.resolvedStyleName();
    _defaultStyle = resolved;
    if (_styleChosen || style == resolved) return;
    style = resolved;
    notifyListeners();
  }

  /// Drops a style that was only seeded from the saved default (never chosen by
  /// the user) once it turns out to be hidden, back to the no-style fallback.
  void dropSeededStyleIf(bool Function(String) isHidden) {
    if (_styleChosen || !isHidden(style)) return;
    style = DefaultStylePreference.fallbackStyle;
    _defaultStyle = style;
    notifyListeners();
  }

  /// True when the design form holds in-progress work that would be lost on
  /// leaving — any input diverged from the initial defaults (mirrors [reset]).
  /// Used to decide whether closing the Design page needs a confirmation prompt.
  bool get hasUnsavedInput =>
      roomPhoto != null ||
      description.trim().isNotEmpty ||
      lengthM != 4 ||
      widthM != 3 ||
      heightM != 2.8 ||
      style != _defaultStyle ||
      roomType.isNotEmpty ||
      budgetRm != null ||
      mood.isNotEmpty;

  /// A design is being made (between Generate and its result or error).
  bool get isRunning => switch (stage) {
        DesignFlowStage.analyzingImage ||
        DesignFlowStage.generatingDesign ||
        DesignFlowStage.fetchingProducts ||
        DesignFlowStage.renderingImage => true,
        _ => false,
      };

  void reset() {
    _clearRenderRetry();
    roomPhoto = null;
    description = '';
    lengthM = 4;
    widthM = 3;
    heightM = 2.8;
    style = _defaultStyle;
    roomType = '';
    budgetRm = null;
    _styleChosen = false;
    mood = '';
    stage = DesignFlowStage.idle;
    error = null;
    report = null;
    notifyListeners();
  }

  // Run 24 (AE): a failed picture gives the design back and allows one retry.
  Future<Uint8List?> Function()? _renderAgain;
  String? _renderGenId;
  /// The picture failed and the design was given back (until a retry works).
  bool renderRefunded = false;
  bool get canRetryRender => _renderAgain != null;

  void _clearRenderRetry() {
    _renderAgain = null;
    _renderGenId = null;
    renderRefunded = false;
  }

  /// Retries the failed picture of the design just made. True once it shows.
  Future<bool> retryRender() async {
    final again = _renderAgain;
    final r = report;
    if (again == null || r == null) return false;
    _renderAgain = null; // one retry: the ticket allows no more
    auth.generationId = _renderGenId;
    try {
      final bytes = await again();
      if (bytes == null) return false;
      renderRefunded = false; // the server counted it again
      final url = await storage.uploadImage(bytes);
      if (url == null) return false;
      final id = r.id;
      final next = id == null
          ? r.copyWith(generatedImageUrl: url)
          : (await storage.setRender(id, url)).copyWith(localId: r.localId);
      if (id != null) history = history.map((h) => h.id == id ? next : h).toList();
      report = next;
      return true;
    } catch (_) {
      return false;
    } finally {
      auth.generationId = null;
      notifyListeners();
      unawaited(refreshBilling());
    }
  }

  Future<void> runDesignPipeline() async {
    error = null;
    report = null;
    _clearRenderRetry();
    // Before the first await: the loading screen builds next frame, and a
    // done/error/quota stage left by the last run would route it straight on.
    stage = DesignFlowStage.analyzingImage;
    notifyListeners();

    try {
      auth.generationId = await billing.startGeneration();

      String vlmAnalysis;
      if (roomPhoto != null) {
        vlmAnalysis = await vlm.analyzeRoom(imageBytes: roomPhoto!);
      } else {
        vlmAnalysis =
            'No room photo supplied; design based purely on user description.';
      }

      stage = DesignFlowStage.generatingDesign;
      notifyListeners();

      final draft = await llm.generateDesign(
        vlmAnalysis: vlmAnalysis,
        userDescription: description,
        lengthM: lengthM,
        widthM: widthM,
        heightM: heightM,
        style: style,
        roomType: roomType,
        budgetRm: budgetRm,
      );

      stage = DesignFlowStage.fetchingProducts;
      notifyListeners();

      final List<FurnitureProduct> products =
          await furniture.searchProducts(draft.furnitureKeywords,
              finishes: draft.furnitureFinishes,
              maxPrices: fitCaps(draft.furnitureMaxPrices, budgetRm));

      // Render a photoreal preview and persist it to the image store so the
      // History thumbnail has a durable, web-resolvable URL. Non-fatal: any
      // failure leaves generatedImageUrl null and the card uses the placeholder.
      stage = DesignFlowStage.renderingImage;
      notifyListeners();

      String? generatedImageUrl;
      Future<Uint8List?> render() => imageGen.generateRoomImage(
          style: style,
          roomType: roomType,
          description: description,
          lengthM: lengthM,
          widthM: widthM,
          heightM: heightM,
          roomPhoto: roomPhoto,
          products: products,
          paletteNames: draft.colorPalette
              .map((m) => m['name'] ?? '')
              .where((s) => s.isNotEmpty)
              .toList(),
          furniture: draft.furnitureKeywords,
          layout: draft.layoutRecommendations,
          // Pieces stay only on the user's request; with no description
          // the room is always cleared, whatever the plan returned.
          keep: description.trim().isEmpty ? const [] : draft.keepItems,
        );
      try {
        final bytes = await render();
        if (bytes == null) {
          // The server gave the design back; one retry on this ticket (AE).
          _renderAgain = render;
          _renderGenId = auth.generationId;
          renderRefunded = true;
        } else {
          generatedImageUrl = await storage.uploadImage(bytes);
        }
      } catch (_) {
        generatedImageUrl = null;
      }

      report = DesignReport(
        // Client-only correlation id. A single user can't generate two designs
        // within the same microsecond, so this uniquely tags this completion and
        // lets the notifications feed promote the right row on save — even when
        // two designs share a title. Not serialized; see DesignReport.localId.
        localId: DateTime.now().microsecondsSinceEpoch.toString(),
        title: draft.title,
        roomType: roomType,
        style: style,
        description: description,
        dimensions:
            RoomDimensions(lengthM: lengthM, widthM: widthM, heightM: heightM),
        roomPhotoUrl: null,
        generatedImageUrl: generatedImageUrl,
        vlmAnalysis: vlmAnalysis,
        layoutRecommendations: draft.layoutRecommendations,
        colorPalette: draft.colorPalette
            .map((m) => ColorSwatchEntry(name: m['name']!, hex: m['hex']!))
            .toList(),
        decorationIdeas: draft.decorationIdeas,
        furniture: products,
        isDemo: draft.isMock,
        budgetRm: budgetRm,
      );

      stage = DesignFlowStage.done;
      notifyListeners();
    } on QuotaExceeded catch (e) {
      billingState = e.billing;
      stage = DesignFlowStage.quotaExceeded;
      notifyListeners();
    } catch (e) {
      // A plain Exception carries a message meant for the user (e.g. the
      // admin's "AI designs paused" text); drop Dart's "Exception: " prefix.
      error = e.toString().replaceFirst('Exception: ', '');
      stage = DesignFlowStage.error;
      notifyListeners();
    } finally {
      auth.generationId = null;
      unawaited(refreshBilling());
    }
  }

  Future<DesignReport?> saveCurrentReport() async {
    final r = report;
    if (r == null) return null;
    // Already saved (opened from History, or saved once): never POST a copy.
    if (r.id != null) return r;
    var toSave = r;
    // Owner-only copy of the room photo, only for a fresh design (History
    // reports have no localId). Any failure saves without it.
    if (r.localId != null && roomPhoto != null && r.roomPhotoUrl == null) {
      try {
        final url = await storage.uploadImage(roomPhoto!,
            contentType: imageContentType(roomPhoto!), private: true);
        if (url != null) toSave = r.copyWith(roomPhotoUrl: url);
      } catch (_) {}
    }
    final DesignReport saved;
    try {
      saved = await storage.saveDesign(toSave);
    } catch (_) {
      // Don't leave the private photo behind when the design didn't save.
      final url = toSave.roomPhotoUrl;
      if (url != null && url != r.roomPhotoUrl) await storage.deleteImage(url);
      rethrow;
    }
    // Carry the client localId across the backend round-trip (the saved report
    // is rebuilt from the server response, which never sees localId) so the
    // notifications feed can match this save to its unsaved completion row.
    final withLocalId = saved.copyWith(localId: r.localId);
    report = withLocalId;
    notifyListeners();
    return withLocalId;
  }

  Future<void> rateCurrentReport(DesignRating rating) async {
    final r = report!;
    final updated = (await storage.rateDesign(r.id!, rating)).copyWith(localId: r.localId);
    report = updated;
    history = history.map((d) => d.id == updated.id ? updated : d).toList();
    notifyListeners();
  }

  Future<Uint8List?> loadRoomPhoto(DesignReport r) {
    final url = r.roomPhotoUrl;
    if (url == null || url.isEmpty) return Future.value(null);
    return storage.fetchOwnImage(url);
  }

  Future<void> loadHistory() async {
    try {
      history = await storage.fetchHistory();
      notifyListeners();
    } catch (e) {
      error = e.toString();
      notifyListeners();
    }
  }

  /// Optimistically flips the favourite flag in the in-memory list, then
  /// persists via the API. Reverts the local change if the request fails.
  Future<void> toggleFavourite(DesignReport report) async {
    final id = report.id;
    if (id == null) return;

    final previous = history;
    history = history
        .map((d) => d.id == id ? d.copyWith(isFavourite: !d.isFavourite) : d)
        .toList();
    notifyListeners();

    try {
      await storage.toggleFavourite(id);
    } catch (e) {
      history = previous;
      error = e.toString();
      notifyListeners();
    }
  }

  Future<bool> setBought(DesignReport report, int index, bool bought) async {
    final id = report.id;
    if (id == null) return false;

    DesignReport mark(DesignReport d, bool value) => d.copyWith(
        furniture: [
          for (var i = 0; i < d.furniture.length; i++)
            i == index ? d.furniture[i].copyWith(bought: value) : d.furniture[i],
        ]);

    history = history.map((d) => d.id == id ? mark(d, bought) : d).toList();
    if (this.report?.id == id) this.report = mark(this.report!, bought);
    notifyListeners();

    try {
      await storage.setBought(id, index, bought);
      return true;
    } catch (e) {
      // Revert only this piece so overlapping toggles don't clobber each other.
      history = history.map((d) => d.id == id ? mark(d, !bought) : d).toList();
      if (this.report?.id == id) this.report = mark(this.report!, !bought);
      error = e.toString();
      notifyListeners();
      return false;
    }
  }

  void _replaceDesign(DesignReport d) {
    history = history.map((h) => h.id == d.id ? d : h).toList();
    if (report?.id == d.id) report = d;
    notifyListeners();
  }

  /// Swaps piece [index] for its [alternative]; with [rerender], also redraws the
  /// room render (costs one design ticket).
  Future<SwapResult> swapPiece(DesignReport report, int index, int alternative,
      {bool rerender = false}) async {
    final id = report.id;
    if (id == null) return SwapResult.failed;
    final oldPiece = report.furniture[index];
    final newPiece = oldPiece.alternatives[alternative];
    try {
      // Swap first, so a failed swap never holds a ticket against the quota.
      try {
        _replaceDesign(await storage.swapPiece(id, index, alternative));
      } catch (_) {
        return SwapResult.failed;
      }
      if (!rerender) return SwapResult.swapped;
      try {
        auth.generationId = await billing.startGeneration(rerender: true);
      } catch (e) {
        // No ticket: undo the swap (the same slot swaps the old piece back).
        try {
          _replaceDesign(await storage.swapPiece(id, index, alternative));
        } catch (_) {}
        if (e is! QuotaExceeded) return SwapResult.failed;
        billingState = e.billing;
        notifyListeners();
        return SwapResult.quotaExceeded;
      }
      Uint8List? bytes;
      try {
        final url = report.generatedImageUrl;
        if (url == null || url.isEmpty) return SwapResult.renderFailed;
        final res =
            await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
        if (res.statusCode != 200) return SwapResult.renderFailed;
        bytes = await imageGen.swapInRender(
            render: res.bodyBytes, oldPiece: oldPiece, newPiece: newPiece);
      } catch (_) {
        return SwapResult.renderFailed;
      }
      if (bytes == null) return SwapResult.renderFailed;
      // The ticket is counted from here on; a save failure is not a render failure.
      try {
        final newUrl = await storage.uploadImage(bytes);
        if (newUrl == null) return SwapResult.renderNotSaved;
        _replaceDesign(await storage.setRender(id, newUrl));
        return SwapResult.rerendered;
      } catch (_) {
        return SwapResult.renderNotSaved;
      }
    } finally {
      if (rerender) {
        auth.generationId = null;
        unawaited(refreshBilling());
      }
    }
  }

  Future<void> deleteFromHistory(String id) async {
    await storage.deleteDesign(id);
    history = history.where((d) => d.id != id).toList();
    notifyListeners();
  }
}

/// Sniffs PNG / WebP by magic bytes; anything else is treated as JPEG.
String imageContentType(Uint8List b) {
  if (b.length >= 4 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
    return 'image/png';
  }
  if (b.length >= 12 &&
      b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 &&
      b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) {
    return 'image/webp';
  }
  return 'image/jpeg';
}
