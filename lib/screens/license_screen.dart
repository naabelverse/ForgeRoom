import 'package:flutter/foundation.dart'
    show LicenseEntry, LicenseParagraph, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/theme.dart';

/// Opens the branded ForgeRoom license page.
///
/// The data comes entirely from Flutter's automatic license registry
/// ([LicenseRegistry.licenses]), which is generated at build time from the
/// dependency graph. Adding or removing a package in `pubspec.yaml` updates
/// this list automatically — no package names or license text are hardcoded
/// or hand-maintained here. This is the same registry Flutter's stock
/// `showLicensePage` reads; only the presentation is custom.
void showForgeLicensePage(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const ForgeLicensePage()),
  );
}

/// Premium, ForgeRoom-themed replacement for Flutter's default [LicensePage].
class ForgeLicensePage extends StatefulWidget {
  const ForgeLicensePage({super.key});

  @override
  State<ForgeLicensePage> createState() => _ForgeLicensePageState();
}

class _ForgeLicensePageState extends State<ForgeLicensePage> {
  // Fold the auto-generated registry into a package → license map exactly once.
  // The registry is built from the resolved dependencies, so this reflects
  // pubspec changes with no manual upkeep.
  late final Future<_LicenseData> _licenses = LicenseRegistry.licenses
      .fold<_LicenseData>(_LicenseData(), (data, entry) => data..add(entry))
      .then((data) => data..sort());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ForgeColors.forgeSurface,
      appBar: AppBar(
        // Back button is provided automatically and stays accessible.
        title: Text(
          'Licenses',
          style: GoogleFonts.playfairDisplay(
            color: ForgeColors.forgeBlack,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Center(
        // Cap the width so the page stays readable on tablets and the web.
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: FutureBuilder<_LicenseData>(
            future: _licenses,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: ForgeColors.forgeAmber,
                  ),
                );
              }
              if (snapshot.hasError || snapshot.data == null) {
                return _message('Could not load licenses.');
              }
              return _PackageList(data: snapshot.data!);
            },
          ),
        ),
      ),
    );
  }

  Widget _message(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: ForgeColors.forgeSlate,
              fontSize: 14,
            ),
          ),
        ),
      );
}

/// Scrollable, card-based package list with the branded header pinned as the
/// first item so it scrolls naturally with the content.
class _PackageList extends StatelessWidget {
  const _PackageList({required this.data});

  final _LicenseData data;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset),
      itemCount: data.packages.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) return const _LicenseHeader();
        final package = data.packages[index - 1];
        final entries = [
          for (final i in data.bindings[package]!) data.entries[i],
        ];
        return _PackageCard(
          name: package,
          count: entries.length,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => _ForgeLicenseDetailPage(
                package: package,
                entries: entries,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Centred branded header: gradient app-mark, wordmark, version badge, an
/// acknowledgements line, and a soft divider.
class _LicenseHeader extends StatelessWidget {
  const _LicenseHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 6),
      child: Column(
        children: [
          // Branded app-mark — the sparkle is ForgeRoom's mark, matching the
          // About dialog and profile footer.
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [ForgeColors.forgeAmber, ForgeColors.forgeRust],
              ),
              boxShadow: [
                BoxShadow(
                  color: ForgeColors.forgeRust.withValues(alpha: 0.30),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.auto_awesome,
              color: ForgeColors.forgeCream,
              size: 32,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'ForgeRoom',
            style: GoogleFonts.playfairDisplay(
              color: ForgeColors.forgeBlack,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 9),
          // Version badge — small rounded amber pill.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: ForgeColors.forgeAmber.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: ForgeColors.forgeAmber.withValues(alpha: 0.32),
              ),
            ),
            child: Text(
              'Version 1.0.0',
              style: GoogleFonts.inter(
                color: ForgeColors.forgeRust,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Open-source licenses and acknowledgements used by ForgeRoom.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: ForgeColors.forgeBlack.withValues(alpha: 0.7),
              fontSize: 13.5,
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 22),
          const _FadeDivider(),
          const SizedBox(height: 14),
        ],
      ),
    );
  }
}

/// Rounded card-style list item: a subtle icon chip, the package name, and its
/// license count, with a chevron affordance.
class _PackageCard extends StatelessWidget {
  const _PackageCard({
    required this.name,
    required this.count,
    required this.onTap,
  });

  final String name;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final countLabel = '$count ${count == 1 ? 'license' : 'licenses'}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label: '$name, $countLabel',
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeColors.forgeBorder),
            boxShadow: [
              BoxShadow(
                color: ForgeColors.forgeAmber.withValues(alpha: 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: ForgeColors.forgeAmber.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.inventory_2_outlined,
                        color: ForgeColors.forgeRust,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: ForgeColors.forgeBlack,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            countLabel,
                            style: GoogleFonts.inter(
                              color: ForgeColors.forgeSlate,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: ForgeColors.forgeSlate.withValues(alpha: 0.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Branded detail page showing the full license text for one package. Reads
/// the paragraphs straight from the registry's [LicenseEntry] objects.
class _ForgeLicenseDetailPage extends StatelessWidget {
  const _ForgeLicenseDetailPage({
    required this.package,
    required this.entries,
  });

  final String package;
  final List<LicenseEntry> entries;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final countLabel =
        '${entries.length} ${entries.length == 1 ? 'license' : 'licenses'}';

    final body = <Widget>[
      Text(
        countLabel.toUpperCase(),
        style: GoogleFonts.inter(
          color: ForgeColors.forgeRust,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
        ),
      ),
      const SizedBox(height: 14),
      const _FadeDivider(),
      const SizedBox(height: 8),
    ];

    for (var e = 0; e < entries.length; e++) {
      if (e > 0) {
        body
          ..add(const SizedBox(height: 22))
          ..add(const _FadeDivider())
          ..add(const SizedBox(height: 18));
      }
      for (final paragraph in entries[e].paragraphs) {
        final centered = paragraph.indent == LicenseParagraph.centeredIndent;
        body.add(
          Padding(
            padding: EdgeInsets.only(
              top: 10,
              left: centered ? 0 : 12.0 * paragraph.indent,
            ),
            child: Text(
              paragraph.text,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: GoogleFonts.inter(
                color: ForgeColors.forgeBlack.withValues(alpha: 0.85),
                fontSize: 13,
                height: 1.55,
              ),
            ),
          ),
        );
      }
    }

    return Scaffold(
      backgroundColor: ForgeColors.forgeSurface,
      appBar: AppBar(
        title: Text(
          package,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.playfairDisplay(
            color: ForgeColors.forgeBlack,
            fontSize: 19,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Scrollbar(
            child: ListView(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + bottomInset),
              children: body,
            ),
          ),
        ),
      ),
    );
  }
}

/// Centre-fading hairline divider, matching the About dialog.
class _FadeDivider extends StatelessWidget {
  const _FadeDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            ForgeColors.forgeBorder.withValues(alpha: 0),
            ForgeColors.forgeBorder,
            ForgeColors.forgeBorder.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

/// Aggregated view of the auto-generated license registry: the flat list of
/// entries, a package → entry-index map, and packages in display order. Mirrors
/// how Flutter's own license page groups the registry.
class _LicenseData {
  final List<LicenseEntry> entries = [];
  final Map<String, List<int>> bindings = {};
  final List<String> packages = [];

  void add(LicenseEntry entry) {
    for (final package in entry.packages) {
      final list = bindings.putIfAbsent(package, () {
        packages.add(package);
        return <int>[];
      });
      list.add(entries.length);
    }
    entries.add(entry);
  }

  void sort() {
    packages.sort(
      (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
    );
  }
}
