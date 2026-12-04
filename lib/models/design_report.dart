import 'package:flutter/material.dart';
import 'design_rating.dart';
import 'furniture_product.dart';

class ColorSwatchEntry {
  final String name;
  final String hex;
  const ColorSwatchEntry({required this.name, required this.hex});

  factory ColorSwatchEntry.fromJson(Map<String, dynamic> json) => ColorSwatchEntry(
        name: json['name']?.toString() ?? '',
        hex: json['hex']?.toString() ?? '#000000',
      );

  Map<String, dynamic> toJson() => {'name': name, 'hex': hex};

  Color get color {
    final s = hex.replaceAll('#', '');
    final value = int.tryParse(s, radix: 16) ?? 0;
    return Color(0xFF000000 | value);
  }
}

class RoomDimensions {
  final double lengthM;
  final double widthM;
  final double heightM;
  const RoomDimensions({required this.lengthM, required this.widthM, required this.heightM});

  factory RoomDimensions.fromJson(Map<String, dynamic> json) => RoomDimensions(
        lengthM: (json['lengthM'] as num?)?.toDouble() ?? 0,
        widthM: (json['widthM'] as num?)?.toDouble() ?? 0,
        heightM: (json['heightM'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'lengthM': lengthM,
        'widthM': widthM,
        'heightM': heightM,
      };

  /// Canonical "L x W x H" label in metres, rounded to 2 decimals. The report
  /// and any share/export text always use this, so dimensions read in metres
  /// regardless of the unit the user entered on the input screen.
  String get metresLabel =>
      '${lengthM.toStringAsFixed(2)}m x ${widthM.toStringAsFixed(2)}m x '
      '${heightM.toStringAsFixed(2)}m';
}

class DesignReport {
  final String? id;
  final String title;
  final String roomType;
  final String style;
  final String description;
  final RoomDimensions dimensions;
  final String? roomPhotoUrl;
  final String? generatedImageUrl;
  final String vlmAnalysis;
  final List<String> layoutRecommendations;
  final List<ColorSwatchEntry> colorPalette;
  final List<String> decorationIdeas;
  final List<FurnitureProduct> furniture;
  final DateTime? createdAt;
  final bool isFavourite;
  final int? budgetRm;
  final DesignRating? rating;

  /// Client-only correlation id minted when a design is generated. It is *not*
  /// serialized (the backend assigns its own [id] on save), and exists solely so
  /// the notifications feed can match a saved design back to the exact unsaved
  /// completion row it came from — even when two unsaved designs share a title.
  final String? localId;

  /// Client-only: true when the plan is canned demo data because the backend
  /// has no AI key. Not serialized; the report screen shows a banner for it.
  final bool isDemo;

  const DesignReport({
    this.id,
    required this.title,
    required this.roomType,
    required this.style,
    required this.description,
    required this.dimensions,
    this.roomPhotoUrl,
    this.generatedImageUrl,
    required this.vlmAnalysis,
    required this.layoutRecommendations,
    required this.colorPalette,
    required this.decorationIdeas,
    required this.furniture,
    this.createdAt,
    this.isFavourite = false,
    this.budgetRm,
    this.rating,
    this.localId,
    this.isDemo = false,
  });

  DesignReport copyWith({
    bool? isFavourite,
    String? generatedImageUrl,
    String? localId,
    String? roomPhotoUrl,
    DesignRating? rating,
    List<FurnitureProduct>? furniture,
  }) =>
      DesignReport(
        id: id,
        title: title,
        roomType: roomType,
        style: style,
        description: description,
        dimensions: dimensions,
        roomPhotoUrl: roomPhotoUrl ?? this.roomPhotoUrl,
        generatedImageUrl: generatedImageUrl ?? this.generatedImageUrl,
        vlmAnalysis: vlmAnalysis,
        layoutRecommendations: layoutRecommendations,
        colorPalette: colorPalette,
        decorationIdeas: decorationIdeas,
        furniture: furniture ?? this.furniture,
        createdAt: createdAt,
        isFavourite: isFavourite ?? this.isFavourite,
        budgetRm: budgetRm,
        rating: rating ?? this.rating,
        localId: localId ?? this.localId,
        isDemo: isDemo,
      );

  factory DesignReport.fromJson(Map<String, dynamic> json) => DesignReport(
        id: (json['_id'] ?? json['id'])?.toString(),
        title: json['title']?.toString() ?? 'Untitled Design',
        roomType: json['roomType']?.toString() ?? '',
        style: json['style']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        dimensions: RoomDimensions.fromJson(
            Map<String, dynamic>.from(json['dimensions'] ?? {})),
        roomPhotoUrl: json['roomPhotoUrl']?.toString(),
        generatedImageUrl: json['generatedImageUrl']?.toString(),
        vlmAnalysis: json['vlmAnalysis']?.toString() ?? '',
        layoutRecommendations: List<String>.from(
            (json['layoutRecommendations'] ?? []).map((e) => e.toString())),
        colorPalette: List<Map<String, dynamic>>.from(
                (json['colorPalette'] ?? []).map((e) => Map<String, dynamic>.from(e)))
            .map(ColorSwatchEntry.fromJson)
            .toList(),
        decorationIdeas: List<String>.from(
            (json['decorationIdeas'] ?? []).map((e) => e.toString())),
        furniture: List<Map<String, dynamic>>.from(
                (json['furniture'] ?? []).map((e) => Map<String, dynamic>.from(e)))
            .map(FurnitureProduct.fromJson)
            .toList(),
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'].toString())
            : null,
        isFavourite: json['isFavourite'] == true,
        budgetRm: (json['budgetRm'] as num?)?.toInt(),
        rating: json['rating'] is Map
            ? DesignRating.fromJson(Map<String, dynamic>.from(json['rating']))
            : null,
      );

  Map<String, dynamic> toJson() => {
        if (id != null) '_id': id,
        'title': title,
        'roomType': roomType,
        'style': style,
        'description': description,
        'dimensions': dimensions.toJson(),
        'roomPhotoUrl': roomPhotoUrl,
        'generatedImageUrl': generatedImageUrl,
        'vlmAnalysis': vlmAnalysis,
        'layoutRecommendations': layoutRecommendations,
        'colorPalette': colorPalette.map((e) => e.toJson()).toList(),
        'decorationIdeas': decorationIdeas,
        'furniture': furniture.map((e) => e.toJson()).toList(),
        'isFavourite': isFavourite,
        'budgetRm': budgetRm,
        if (rating != null) 'rating': rating!.toJson(),
      };
}