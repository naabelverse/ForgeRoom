import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/design_report.dart';
import '../models/furniture_product.dart';
import '../services/auth_service.dart';
import '../services/furniture_api_service.dart';
import '../services/llm_service.dart';
import '../services/storage_service.dart';
import '../services/vlm_service.dart';

enum DesignFlowStage { idle, analyzingImage, generatingDesign, fetchingProducts, done, error }

class DesignFlowProvider extends ChangeNotifier {
  DesignFlowProvider({
    required this.auth,
    VlmService? vlm,
    LlmService? llm,
    FurnitureApiService? furniture,
    StorageService? storage,
  })  : vlm = vlm ?? VlmService(),
        llm = llm ?? LlmService(),
        furniture = furniture ?? FurnitureApiService(),
        storage = storage ?? StorageService(auth);

  final AuthService auth;
  final VlmService vlm;
  final LlmService llm;
  final FurnitureApiService furniture;
  final StorageService storage;

  File? roomPhoto;
  String description = '';
  double lengthM = 4;
  double widthM = 3;
  double heightM = 2.8;
  String style = 'Minimalist';
  String roomType = 'Bedroom';

  DesignFlowStage stage = DesignFlowStage.idle;
  String? error;
  DesignReport? report;
  List<DesignReport> history = const [];

  void setPhoto(File? f) { roomPhoto = f; notifyListeners(); }
  void setDescription(String s) { description = s; notifyListeners(); }
  void setDimensions({double? l, double? w, double? h}) {
    if (l != null) lengthM = l;
    if (w != null) widthM = w;
    if (h != null) heightM = h;
    notifyListeners();
  }
  void setStyle(String s) { style = s; notifyListeners(); }
  void setRoomType(String s) { roomType = s; notifyListeners(); }
  void viewReport(DesignReport r) { report = r; notifyListeners(); }

  void reset() {
    roomPhoto = null;
    description = '';
    lengthM = 4;
    widthM = 3;
    heightM = 2.8;
    style = 'Minimalist';
    roomType = 'Bedroom';
    stage = DesignFlowStage.idle;
    error = null;
    report = null;
    notifyListeners();
  }

  Future<void> runDesignPipeline() async {
    error = null;
    report = null;

    try {
      stage = DesignFlowStage.analyzingImage;
      notifyListeners();

      String vlmAnalysis;
      if (roomPhoto != null) {
        vlmAnalysis = await vlm.analyzeRoom(imageFile: roomPhoto!);
      } else {
        vlmAnalysis = 'No room photo supplied; design based purely on user description.';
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
      );

      stage = DesignFlowStage.fetchingProducts;
      notifyListeners();

      final List<FurnitureProduct> products =
          await furniture.searchProducts(draft.furnitureKeywords);

      report = DesignReport(
        title: draft.title,
        roomType: roomType,
        style: style,
        description: description,
        dimensions: RoomDimensions(lengthM: lengthM, widthM: widthM, heightM: heightM),
        roomPhotoUrl: roomPhoto?.path,
        vlmAnalysis: vlmAnalysis,
        layoutRecommendations: draft.layoutRecommendations,
        colorPalette: draft.colorPalette
            .map((m) => ColorSwatchEntry(name: m['name']!, hex: m['hex']!))
            .toList(),
        decorationIdeas: draft.decorationIdeas,
        furniture: products,
      );

      stage = DesignFlowStage.done;
      notifyListeners();
    } catch (e) {
      error = e.toString();
      stage = DesignFlowStage.error;
      notifyListeners();
    }
  }

  Future<DesignReport?> saveCurrentReport() async {
    final r = report;
    if (r == null) return null;
    final saved = await storage.saveDesign(r);
    report = saved;
    notifyListeners();
    return saved;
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

  Future<void> deleteFromHistory(String id) async {
    await storage.deleteDesign(id);
    history = history.where((d) => d.id != id).toList();
    notifyListeners();
  }
}