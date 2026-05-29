import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Initials for the generated avatar: the first letter of each word, up to two.
///
/// "Muhammad Nabil" -> "MN", "Ali" -> "A", "Siti Nur Aisyah" -> "SN".
String initialsFromName(String? name) {
  final trimmed = name?.trim() ?? '';
  if (trimmed.isEmpty) return 'U';
  final letters = trimmed
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w.characters.first.toUpperCase())
      .join();
  return letters.isEmpty ? 'U' : letters;
}

/// The profile picture shown across the app. When [avatarUrl] is present
/// (a Google photo or a custom upload) it is displayed; otherwise a generated
/// initials avatar is shown — a warm-beige circle with terracotta initials —
/// for email/password users who have no real photo.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.size,
    required this.name,
    this.avatarUrl,
    this.border,
  });

  final double size;
  final String name;
  final String? avatarUrl;
  final BoxBorder? border;

  /// Warm beige avatar background for the initials fallback.
  static const Color initialsBackground = Color(0xFFF0D9CC);

  /// Terracotta initials drawn on [initialsBackground].
  static const Color initialsForeground = Color(0xFFC17A5A);

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: initialsBackground,
        border: border,
      ),
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      child: (url == null || url.isEmpty)
          ? _initials()
          : Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _initials(),
            ),
    );
  }

  Widget _initials() {
    return Text(
      initialsFromName(name),
      style: GoogleFonts.fraunces(
        color: initialsForeground,
        fontSize: size * 0.4,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
    );
  }
}
