import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/hidden_styles.dart';
import '../utils/style_catalog.dart';
import '../utils/style_icons.dart';
import '../utils/style_images.dart';
import '../utils/theme.dart';

/// Opens the "Browse all styles" modal: a searchable, scrollable list of the
/// full style catalogue ([StyleCatalog.all]). Resolves to the chosen style
/// name, or null when dismissed (X / Esc / tap outside / drag) without picking.
Future<String?> showStylePickerSheet(
  BuildContext context, {
  required String? selected,
}) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
    ),
    builder: (_) => _StylePickerSheet(selected: selected),
  );
}

class _StylePickerSheet extends StatefulWidget {
  const _StylePickerSheet({required this.selected});

  final String? selected;

  @override
  State<_StylePickerSheet> createState() => _StylePickerSheetState();
}

class _StylePickerSheetState extends State<_StylePickerSheet> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<String> get _filtered {
    final q = _query.trim().toLowerCase();
    final all = HiddenStyles.instance.visible(StyleCatalog.all);
    if (q.isEmpty) return all;
    return all.where((s) => s.toLowerCase().contains(q)).toList(growable: false);
  }

  /// Opens the image preview for [name]. Selecting closes the sheet returning
  /// the chosen name (the existing selection contract); cancelling or
  /// dismissing the popup leaves the list — and the current selection —
  /// untouched.
  Future<void> _onStyleTapped(String name) async {
    final confirmed = await showStylePreviewDialog(context, name: name);
    if (confirmed == true && mounted) {
      Navigator.of(context).pop(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final media = MediaQuery.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: SafeArea(
        top: false,
        // Pad for the keyboard so the search field stays visible while typing.
        child: Padding(
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: SizedBox(
            height: media.size.height * 0.82,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ForgeColors.forgeBorder,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Browse all styles',
                          style: ForgeType.display(
                            color: ForgeColors.forgeBlack,
                            fontSize: 22,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        color: ForgeColors.forgeSlate,
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _search,
                    autofocus: true,
                    onChanged: (v) => setState(() => _query = v),
                    style: ForgeType.ui(
                      color: ForgeColors.forgeBlack,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search styles…',
                      hintStyle: ForgeType.ui(
                        color: ForgeColors.forgeSlate,
                        fontSize: 14,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: ForgeColors.forgeSlate,
                        size: 20,
                      ),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              color: ForgeColors.forgeSlate,
                              tooltip: 'Clear search',
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                      filled: true,
                      fillColor: ForgeColors.forgeSurface,
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: ForgeColors.forgeBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: ForgeColors.forgeBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                            color: ForgeColors.forgeRust, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              'No styles match “${_query.trim()}”.',
                              style: ForgeType.display(
                                color: ForgeColors.forgeSlate,
                                fontSize: 13,

                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 8),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final name = filtered[i];
                              return _StyleRow(
                                name: name,
                                selected: name == widget.selected,
                                onTap: () => _onStyleTapped(name),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One selectable style row: the name and a trailing selection indicator.
/// Name-only — tapping opens an image preview before the style is chosen.
class _StyleRow extends StatelessWidget {
  const _StyleRow({
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      label: name,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(ForgeRadius.card),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected
                  ? ForgeColors.forgeAmber.withValues(alpha: 0.08)
                  : ForgeColors.forgeSurface,
              borderRadius: BorderRadius.circular(ForgeRadius.card),
              border: Border.all(
                color:
                    selected ? ForgeColors.forgeRust : ForgeColors.forgeBorder,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                // Same clay star as the Input screen's Modern chip: the one
                // all-round style with no Explore page.
                if (name == 'Modern') ...[
                  const Icon(Icons.star_rounded,
                      color: ForgeColors.clay, size: 18),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: ForgeType.ui(
                          color: ForgeColors.forgeBlack,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (name == 'Modern')
                        Text(
                          'All-round look, not in Explore',
                          style: ForgeType.ui(
                              color: ForgeColors.inkSoft, fontSize: 12.5),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? ForgeColors.ink : null,
                    border: selected
                        ? null
                        : Border.all(
                            color: ForgeColors.forgeBorder, width: 1.5),
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check_rounded,
                          color: ForgeColors.forgeCream,
                          size: 14,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Image-preview popup for a single style, shown before it is chosen. Displays
/// the same photo the Explore screen uses (via [styleImageUrl]) with the style
/// name and Select / Cancel. Resolves to true when the user taps Select; false
/// or null on Cancel / X / tap-outside / Esc (no selection).
Future<bool?> showStylePreviewDialog(
  BuildContext context, {
  required String name,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(ctx).pop(),
      },
      child: Dialog(
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ForgeRadius.card),
        ),
        child: _StylePreview(name: name),
      ),
    ),
  );
}

/// The popup body: large photo (with a close affordance), the style name, and
/// the Cancel / Select actions.
class _StylePreview extends StatelessWidget {
  const _StylePreview({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            _PreviewImage(name: name),
            Positioned(
              top: 8,
              right: 8,
              child: Material(
                color: Colors.black.withValues(alpha: 0.35),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).pop(false),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.close_rounded,
                        color: Colors.white, size: 20),
                  ),
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                name,
                textAlign: TextAlign.center,
                style: ForgeType.display(
                  color: ForgeColors.forgeBlack,
                  fontSize: 24,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _PreviewButton(
                      label: 'Cancel',
                      filled: false,
                      onTap: () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PreviewButton(
                      label: 'Select',
                      filled: true,
                      onTap: () => Navigator.of(context).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The large preview photo: the Explore image for [name] via [styleImageUrl],
/// with a neutral placeholder while loading, on failure, or when the style has
/// no image — so the popup never blanks or crashes.
class _PreviewImage extends StatelessWidget {
  const _PreviewImage({required this.name});

  final String name;

  static const _height = 200.0;

  @override
  Widget build(BuildContext context) {
    final url = styleImageUrl(name);
    final placeholder = _PreviewPlaceholder(name: name);
    if (url == null) return placeholder;
    return CachedNetworkImage(
      imageUrl: url,
      height: _height,
      width: double.infinity,
      fit: BoxFit.cover,
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}

/// Neutral fallback tile — a soft brand gradient with the style's glyph. Mirrors
/// the Explore screen's image placeholder so a missing photo reads as intentional.
class _PreviewPlaceholder extends StatelessWidget {
  const _PreviewPlaceholder({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _PreviewImage._height,
      width: double.infinity,
      decoration: const BoxDecoration(
        color: ForgeColors.greenTint,
      ),
      alignment: Alignment.center,
      child: Icon(
        styleIcon(name),
        size: 40,
        color: ForgeColors.forgeRust.withValues(alpha: 0.45),
      ),
    );
  }
}

/// Popup action button: filled terracotta for Select, hairline outline for Cancel.
class _PreviewButton extends StatelessWidget {
  const _PreviewButton({
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? ForgeColors.forgeRust : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: filled
                ? null
                : Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Text(
            label,
            style: ForgeType.ui(
              color: filled ? ForgeColors.forgeCream : ForgeColors.forgeBlack,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
