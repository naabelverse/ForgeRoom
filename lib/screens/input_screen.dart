import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/design_flow_provider.dart';
import '../utils/constants.dart';
import '../utils/forge_animations.dart';
import '../utils/measurement_unit.dart';
import '../utils/style_catalog.dart';
import '../utils/style_icons.dart';
import '../utils/theme.dart';
import '../widgets/editorial_header.dart';
import '../widgets/forge_button.dart';
import '../widgets/forge_text_field.dart';
import '../widgets/style_picker_sheet.dart';
import 'loading_screen.dart';

class InputScreen extends StatefulWidget {
  const InputScreen({super.key});
  @override
  State<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends State<InputScreen> {
  final _description = TextEditingController();
  final _length = TextEditingController();
  final _width = TextEditingController();
  final _height = TextEditingController();
  final _picker = ImagePicker();

  // Room dimensions live in the design flow in metres; these are the canonical
  // defaults a fresh form starts from, shown converted into whatever unit the
  // user picked in Profile → Measurement unit.
  static const _defaultLengthM = 4.0;
  static const _defaultWidthM = 3.0;
  static const _defaultHeightM = 2.8;

  // The unit the dimension fields are displayed and entered in. Loaded from the
  // saved preference; stays the default until that load resolves.
  MeasurementUnit _unit = MeasurementUnitPreference.defaultUnit;

  @override
  void initState() {
    super.initState();
    // Seed with the defaults in the assumed default unit, then reconcile with
    // the actually-saved unit once it loads.
    _length.text = _format(_unit.fromMetres(_defaultLengthM));
    _width.text = _format(_unit.fromMetres(_defaultWidthM));
    _height.text = _format(_unit.fromMetres(_defaultHeightM));
    _loadUnit();
    // Seed the style picker from the saved "Default style" preference. No-op
    // once the user (or an Explore deep-link) has already chosen a style for
    // this design, so a per-design choice always wins over the default.
    context.read<DesignFlowProvider>().loadDefaultStyle();
    // Reflect a description seeded from Explore (moods pre-fill it). Fresh
    // designs have an empty description, so this is a no-op for them.
    _description.text = context.read<DesignFlowProvider>().description;
  }

  /// Loads the saved measurement unit and converts the current field values
  /// from the previous unit into it, so the physical room size stays constant.
  Future<void> _loadUnit() async {
    final unit = await MeasurementUnitPreference.load();
    if (!mounted || unit == _unit) return;
    setState(() {
      _length.text = _reconvert(_length.text, _unit, unit);
      _width.text = _reconvert(_width.text, _unit, unit);
      _height.text = _reconvert(_height.text, _unit, unit);
      _unit = unit;
    });
  }

  /// Re-expresses [text] (a number in [from]) as the equivalent in [to],
  /// leaving non-numeric input untouched.
  String _reconvert(String text, MeasurementUnit from, MeasurementUnit to) {
    final value = double.tryParse(text.trim());
    if (value == null) return text;
    return _format(to.fromMetres(from.toMetres(value)));
  }

  /// Trims a converted value to at most two decimals without trailing zeros
  /// (e.g. 400.00 → "400", 13.12 → "13.12").
  String _format(double value) {
    var s = value.toStringAsFixed(2);
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return s;
  }

  /// Parses a field value (in the current unit) into metres, or null if blank.
  double? _metresFrom(String text) {
    final value = double.tryParse(text.trim());
    return value == null ? null : _unit.toMetres(value);
  }

  @override
  void dispose() {
    _description.dispose();
    _length.dispose();
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final x = await _picker.pickImage(
        source: source, maxWidth: 1600, imageQuality: 85);
    if (x == null) return;
    // Read bytes via XFile so the flow works on web too, where dart:io File
    // and Image.file are unsupported (the picked path is a transient blob URL).
    final bytes = await x.readAsBytes();
    if (!mounted) return;
    context.read<DesignFlowProvider>().setPhoto(bytes);
  }

  void _submit() {
    final p = context.read<DesignFlowProvider>();
    p.setDescription(_description.text.trim());
    // Fields are entered in the user's chosen unit; convert back to the metres
    // the design flow and AI prompt work in.
    p.setDimensions(
      l: _metresFrom(_length.text) ?? p.lengthM,
      w: _metresFrom(_width.text) ?? p.widthM,
      h: _metresFrom(_height.text) ?? p.heightM,
    );
    Navigator.push(
      context,
      ForgeAnimations.fadeThrough(const LoadingScreen()),
    );
    p.runDesignPipeline();
  }

  @override
  Widget build(BuildContext context) {
    final flow = context.watch<DesignFlowProvider>();
    // Style is optional — a mood-started design carries its vibe in the
    // description instead, so only room type is required to submit.
    final canSubmit = flow.roomType.isNotEmpty;

    // "Preferred style" is mood-aware: a mood (the single source of truth in
    // the flow) drives a "Suggested for this mood" featured set; otherwise the
    // "Popular" presets show. A chosen style outside the featured set (from
    // Browse all / Explore) is surfaced at the top so it stays visible.
    final moodSuggestions =
        flow.mood.isEmpty ? null : StyleCatalog.moodSuggestions[flow.mood];
    final useMoodSuggestions =
        moodSuggestions != null && moodSuggestions.isNotEmpty;
    final featuredStyles = useMoodSuggestions
        ? moodSuggestions.take(6).toList()
        : StyleCatalog.popular;
    final styleLabel =
        useMoodSuggestions ? 'Suggested for this mood' : 'Popular styles';
    final styleOptions =
        flow.style.isNotEmpty && !featuredStyles.contains(flow.style)
            ? <String>[flow.style, ...featuredStyles]
            : featuredStyles;

    return Scaffold(
      backgroundColor: ForgeColors.forgeSurface,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            ForgeAnimations.fadeInUp(const EditorialPageHeader(
              title: 'Tell us about\nyour room.',
            )),
            const SizedBox(height: 20),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 80),
              _PhotoPicker(
                bytes: flow.roomPhoto,
                onCamera: () => _pickImage(ImageSource.camera),
                onGallery: () => _pickImage(ImageSource.gallery),
                onClear: flow.roomPhoto == null
                    ? null
                    : () => context.read<DesignFlowProvider>().setPhoto(null),
              ),
            ),
            const SizedBox(height: 18),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 140),
              _ChoiceCard(
                step: 1,
                title: 'Room type',
                subtitle: 'What space are we styling?',
                child: _OptionList(
                  options: AppConstants.roomTypes,
                  selected: flow.roomType,
                  iconFor: _roomIcon,
                  onSelect: (r) =>
                      context.read<DesignFlowProvider>().setRoomType(r),
                ),
              ),
            ),
            const SizedBox(height: 14),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 200),
              _ChoiceCard(
                step: 2,
                title: 'Preferred style',
                subtitle: 'Pick a vibe — we will design around it.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            styleLabel,
                            style: GoogleFonts.inter(
                              color: ForgeColors.forgeSlate,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        if (flow.style.isNotEmpty)
                          InkWell(
                            onTap: () =>
                                context.read<DesignFlowProvider>().setStyle(''),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.close_rounded,
                                      size: 14, color: ForgeColors.forgeRust),
                                  const SizedBox(width: 3),
                                  Text(
                                    'Clear',
                                    style: GoogleFonts.inter(
                                      color: ForgeColors.forgeRust,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (flow.style.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          'No style selected — the AI will follow your '
                          'description.',
                          style: GoogleFonts.fraunces(
                            color: ForgeColors.forgeSlate,
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    _OptionList(
                      options: styleOptions,
                      selected: flow.style,
                      iconFor: styleIcon,
                      onSelect: (s) =>
                          context.read<DesignFlowProvider>().setStyle(s),
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          final picked = await showStylePickerSheet(
                            context,
                            selected: flow.style.isEmpty ? null : flow.style,
                          );
                          if (!context.mounted || picked == null) return;
                          context.read<DesignFlowProvider>().setStyle(picked);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border:
                                Border.all(color: ForgeColors.forgeBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.grid_view_rounded,
                                  size: 16, color: ForgeColors.forgeRust),
                              const SizedBox(width: 8),
                              Text(
                                'Browse all styles',
                                style: GoogleFonts.inter(
                                  color: ForgeColors.forgeBlack,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 260),
              _ChoiceCard(
                step: 3,
                title: 'Describe your room',
                subtitle: 'Lighting, windows, things you want to keep.',
                child: ForgeTextField(
                  controller: _description,
                  label: '',
                  hint: 'e.g. bright corner bedroom with a window facing west…',
                  maxLines: 4,
                ),
              ),
            ),
            const SizedBox(height: 14),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 320),
              _ChoiceCard(
                step: 4,
                title: 'Dimensions',
                subtitle:
                    'In ${_unit.label.toLowerCase()} — rough estimates work too.',
                child: Row(
                  children: [
                    Expanded(
                      child: _DimField(
                        controller: _length,
                        label: 'Length',
                        suffix: _unit.code,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DimField(
                        controller: _width,
                        label: 'Width',
                        suffix: _unit.code,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DimField(
                        controller: _height,
                        label: 'Height',
                        suffix: _unit.code,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 380),
              Opacity(
                opacity: canSubmit ? 1 : 0.55,
                child: ForgeButton(
                  label: 'Generate design',
                  icon: Icons.auto_awesome,
                  onPressed: canSubmit ? _submit : null,
                ),
              ),
            ),
            if (!canSubmit) ...[
              const SizedBox(height: 10),
              Center(
                child: Text(
                  'Pick a room type to continue.',
                  style: GoogleFonts.fraunces(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

IconData _roomIcon(String room) {
  switch (room) {
    case 'Bedroom':
      return Icons.bed_rounded;
    case 'Living Room':
      return Icons.weekend_rounded;
    case 'Studio Apartment':
      return Icons.apartment_rounded;
    case 'Home Office':
      return Icons.computer_rounded;
    case 'Dining Room':
      return Icons.restaurant_rounded;
    case 'Kitchen':
      return Icons.kitchen_rounded;
    default:
      return Icons.chair_alt_rounded;
  }
}

/// Full-width single-select list. Larger, clearer tap targets than wrapped
/// chips, and each row carries an icon + check so choices read at a glance.
class _OptionList extends StatelessWidget {
  const _OptionList({
    required this.options,
    required this.selected,
    required this.iconFor,
    required this.onSelect,
  });
  final List<String> options;
  final String selected;
  final IconData Function(String) iconFor;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _OptionTile(
            icon: iconFor(options[i]),
            label: options[i],
            selected: selected == options[i],
            onTap: () => onSelect(options[i]),
          ),
        ],
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? ForgeColors.forgeAmber.withValues(alpha: 0.12)
                : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? ForgeColors.forgeRust : ForgeColors.forgeBorder,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected
                      ? ForgeColors.forgeRust
                      : ForgeColors.forgeAmber.withValues(alpha: 0.14),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 18,
                  color:
                      selected ? ForgeColors.forgeCream : ForgeColors.forgeRust,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeBlack,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? ForgeColors.forgeRust : Colors.transparent,
                  border: Border.all(
                    color: selected
                        ? ForgeColors.forgeRust
                        : ForgeColors.forgeBorder,
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: ForgeColors.forgeCream,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.child,
  });
  final int step;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ForgeColors.forgeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.35),
                  ),
                ),
                child: Center(
                  child: Text(
                    '$step',
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeRust,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.playfairDisplay(
                    color: ForgeColors.forgeBlack,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.only(left: 34),
            child: Text(
              subtitle,
              style: GoogleFonts.fraunces(
                color: ForgeColors.forgeSlate,
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _DimField extends StatelessWidget {
  const _DimField({
    required this.controller,
    required this.label,
    required this.suffix,
  });
  final TextEditingController controller;
  final String label;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            color: ForgeColors.forgeSlate,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textAlign: TextAlign.center,
          style: GoogleFonts.playfairDisplay(
            color: ForgeColors.forgeBlack,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            filled: true,
            fillColor: ForgeColors.forgeSurface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: ForgeColors.forgeBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: ForgeColors.forgeBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: ForgeColors.forgeAmber,
                width: 1.5,
              ),
            ),
            suffixText: suffix,
            suffixStyle: GoogleFonts.inter(
              color: ForgeColors.forgeSlate,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

/// Soft, borderless pill button used for the Camera / Gallery photo actions.
class _PickerButton extends StatelessWidget {
  const _PickerButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ForgeColors.forgeSurface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: ForgeColors.forgeBlack),
              const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeBlack,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({
    required this.bytes,
    required this.onCamera,
    required this.onGallery,
    required this.onClear,
  });
  final Uint8List? bytes;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ForgeColors.forgeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (bytes != null) ...[
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Image.memory(bytes!, fit: BoxFit.cover),
                  ),
                ),
                if (onClear != null)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onClear,
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ] else ...[
            SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 24, 8, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.add_a_photo_outlined,
                        color: ForgeColors.forgeRust,
                        size: 25,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Add a room photo',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.playfairDisplay(
                        color: ForgeColors.forgeBlack,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Optional, but a photo gives you a sharper result.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.fraunces(
                        color: ForgeColors.forgeSlate,
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
          Row(
            children: [
              Expanded(
                child: _PickerButton(
                  icon: Icons.camera_alt,
                  label: 'Camera',
                  onTap: onCamera,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _PickerButton(
                  icon: Icons.image,
                  label: 'Gallery',
                  onTap: onGallery,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
