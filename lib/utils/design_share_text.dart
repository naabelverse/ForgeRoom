import '../models/design_report.dart';

/// The plain-text share of a design.
String designShareText(DesignReport r) {
  final buf = StringBuffer()
    ..writeln('ForgeRoom — ${r.title}')
    ..writeln('Room: ${r.roomType} · Style: ${r.style}')
    ..writeln('Dimensions: ${r.dimensions.metresLabel}')
    ..writeln('')
    ..writeln('LAYOUT')
    ..writeln(r.layoutRecommendations.map((s) => '• $s').join('\n'))
    ..writeln('')
    ..writeln('COLOR PALETTE')
    ..writeln(r.colorPalette.map((c) => '• ${c.name} (${c.hex})').join('\n'))
    ..writeln('')
    ..writeln('DECORATION')
    ..writeln(r.decorationIdeas.map((s) => '• $s').join('\n'))
    ..writeln('')
    ..writeln('FURNITURE SUGGESTIONS')
    ..writeln(
        r.furniture.map((p) => '• ${p.name} (${p.retailer})').join('\n'));
  return buf.toString();
}
