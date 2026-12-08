import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/billing.dart';
import '../providers/design_flow_provider.dart';
import '../services/hidden_styles.dart';
import '../utils/constants.dart';
import '../utils/forge_animations.dart';
import '../utils/measurement_unit.dart';
import '../utils/price_format.dart';
import '../utils/style_catalog.dart';
import '../utils/theme.dart';
import '../widgets/editorial_header.dart';
import '../widgets/forge_bottom_nav.dart';
import '../widgets/forge_button.dart';
import '../widgets/measurement_unit_sheet.dart';
import '../widgets/paywall_sheet.dart';
import '../widgets/style_picker_sheet.dart';
import 'loading_screen.dart';

class InputScreen extends StatefulWidget {
  const InputScreen({super.key, this.onClose, this.onResultLeft, this.onWaitAtHome, this.keyboardOpen = false});

  /// Closes the form; shown as the ✕ in the bottom pill.
  final VoidCallback? onClose;

  /// The keyboard is up: the bottom pill steps aside so the form keeps the
  /// room (run 29 aminah 24, mockup AM-A). Passed from above the Scaffold,
  /// whose body never sees the keyboard's inset.
  final bool keyboardOpen;

  /// Called when the result of a design started here is closed.
  final VoidCallback? onResultLeft;

  /// Passed to the loading screen's Wait at Home (AO).
  final VoidCallback? onWaitAtHome;

  @override
  State<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends State<InputScreen> {
  final _description = TextEditingController();
  final _length = TextEditingController();
  final _width = TextEditingController();
  final _height = TextEditingController();
  final _picker = ImagePicker();
  // Required sections, so "N more to add" can scroll to the first one left.
  final _photoKey = GlobalKey();
  final _roomKey = GlobalKey();
  final _styleKey = GlobalKey();
  final _sizeKey = GlobalKey();

  // The unit the dimension fields are displayed and entered in. Loaded from the
  // saved preference; stays the default until that load resolves.
  MeasurementUnit _unit = MeasurementUnitPreference.defaultUnit;

  @override
  void initState() {
    super.initState();
    // Size is required and starts empty; rebuild as it's typed so the
    // Generate button enables the moment all three are valid.
    for (final c in [_length, _width, _height]) {
      c.addListener(() => setState(() {}));
    }
    HiddenStyles.instance.addListener(_onHiddenChanged);
    _loadUnit();
    // Seed the style picker from the saved "Default style" preference. No-op
    // once the user (or an Explore deep-link) has already chosen a style for
    // this design, so a per-design choice always wins over the default.
    context.read<DesignFlowProvider>().loadDefaultStyle();
    context.read<DesignFlowProvider>().refreshBilling();
    // Reflect a description seeded from Explore (moods pre-fill it). Fresh
    // designs have an empty description, so this is a no-op for them.
    _description.text = context.read<DesignFlowProvider>().description;
  }

  /// Loads the saved measurement unit and converts the current field values
  /// from the previous unit into it, so the physical room size stays constant.
  Future<void> _loadUnit() async => _applyUnit(await MeasurementUnitPreference.load());

  /// Switches the fields to [unit], converting any entered values.
  void _applyUnit(MeasurementUnit unit) {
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

  /// Parses a field value (in the current unit) into metres, or null if blank
  /// or not a positive number.
  double? _metresFrom(String text) {
    final value = double.tryParse(text.trim());
    return value == null || value <= 0 ? null : _unit.toMetres(value);
  }

  void _onHiddenChanged() {
    if (!mounted) return;
    context.read<DesignFlowProvider>().dropSeededStyleIf((s) => !HiddenStyles.instance.isShown(s));
    setState(() {});
  }

  @override
  void dispose() {
    HiddenStyles.instance.removeListener(_onHiddenChanged);
    _description.dispose();
    _length.dispose();
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  /// "Other" room type: asks for a name and sets it. A name matching a preset
  /// (any case) picks that preset instead.
  Future<void> _askOtherRoom(String? current) async {
    final controller = TextEditingController(text: current ?? '');
    final typed = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ForgeColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ForgeRadius.card)),
        title: Text('Other room', style: ForgeType.display(color: ForgeColors.ink, fontSize: 22)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 30,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'e.g. Bathroom, Kids Room, Balcony'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Done')),
        ],
      ),
    );
    final room = typed?.trim() ?? '';
    if (!mounted || room.isEmpty) return;
    final preset = AppConstants.roomTypes.where((r) => r.toLowerCase() == room.toLowerCase());
    context.read<DesignFlowProvider>().setRoomType(preset.isEmpty ? room : preset.first);
  }

  /// "Other" budget: a whole number of RM, 100 to 100,000. A preset amount
  /// picks that preset; blank or out-of-range input keeps the previous choice.
  Future<void> _askOtherBudget(int? current) async {
    final controller = TextEditingController(text: current?.toString() ?? '');
    final typed = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ForgeColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ForgeRadius.card)),
        title: Text('Other budget', style: ForgeType.display(color: ForgeColors.ink, fontSize: 22)),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'e.g. 3500', prefixText: 'RM '),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Done')),
        ],
      ),
    );
    final rm = int.tryParse((typed ?? '').replaceAll(RegExp(r'[,\s]'), ''));
    if (!mounted || rm == null || rm < 100 || rm > 100000) return;
    context.read<DesignFlowProvider>().setBudget(rm);
  }

  Future<void> _pickImage(ImageSource source) async {
    final x = await _picker.pickImage(source: source, maxWidth: 1600, imageQuality: 85);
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
    // canSubmit guarantees all three parse.
    p.setDimensions(l: _metresFrom(_length.text), w: _metresFrom(_width.text), h: _metresFrom(_height.text));
    Navigator.push(
        context,
        ForgeAnimations.fadeThrough(
            LoadingScreen(onResultLeft: widget.onResultLeft, onWaitAtHome: widget.onWaitAtHome)));
    p.runDesignPipeline();
  }

  void _goTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: ForgeMotion.page, curve: ForgeMotion.easeOut, alignment: 0.1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final flow = context.watch<DesignFlowProvider>();
    // Photo, room type, style and size are all required so the output fits the
    // real room. [missing] names what's left, in on-screen order.
    final missing = <(String, GlobalKey)>[
      if (flow.roomPhoto == null) ('a photo', _photoKey),
      if (flow.roomType.isEmpty) ('a room type', _roomKey),
      if (flow.style.isEmpty) ('a style', _styleKey),
      if ([_length, _width, _height].any((c) => _metresFrom(c.text) == null)) ('the room size', _sizeKey),
    ];
    final canSubmit = missing.isEmpty;
    final quota = flow.billingState == null ? '' : quotaLine(flow.billingState!);

    // "Style" is mood-aware: a mood (the single source of truth in the flow)
    // drives a "Suggested for this mood" featured set; otherwise the "Popular"
    // presets show. A chosen style outside the featured set (from Browse all /
    // Explore) is surfaced first so it stays visible.
    final moodSuggestions = flow.mood.isEmpty ? null : StyleCatalog.moodSuggestions[flow.mood];
    final customRoom =
        flow.roomType.isNotEmpty && !AppConstants.roomTypes.contains(flow.roomType) ? flow.roomType : null;
    final otherRoom = customRoom ?? 'Other';
    final budget = flow.budgetRm;
    final customBudget = budget != null && !_budgetPresets.contains(budget) ? budget : null;
    final otherBudget = customBudget == null ? 'Other' : _rm(customBudget);
    final hidden = HiddenStyles.instance;
    final moodShown = moodSuggestions == null ? const <String>[] : hidden.visible(moodSuggestions.take(6));
    // A mood whose styles are all hidden falls back to the shown Popular ones.
    final useMoodSuggestions = moodShown.isNotEmpty;
    final featuredStyles = moodShown.isNotEmpty ? moodShown : hidden.visible(StyleCatalog.popular);
    final styleOptions = flow.style.isNotEmpty && hidden.isShown(flow.style) && !featuredStyles.contains(flow.style)
        ? <String>[flow.style, ...featuredStyles]
        : featuredStyles;

    return Column(
      children: [
        Expanded(
          // Not a lazy ListView: "N more to add" scrolls to sections that may
          // be off screen, so every section must be built.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(ForgeSpace.gutter, ForgeSpace.md, ForgeSpace.gutter, ForgeSpace.xxl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                EditorialPageHeader(
                  title: 'Redesign your room',
                  eyebrow: 'Fill in the required sections so the design fits your room.',
                  trailing: flow.billingState != null
                      ? QuotaPill(flow.billingState!)
                      : flow.billingFailed
                          ? QuotaRetryPill(onRetry: flow.refreshBilling)
                          // While billing loads, hold the free plan's pill space so the title
                          // does not rewrap when it arrives (run 20). ponytail: Pro counts and
                          // the retry pill are other widths; they may rewrap once.
                          : Visibility(
                              visible: false,
                              maintainSize: true,
                              maintainAnimation: true,
                              maintainState: true,
                              child: QuotaPill(Billing(
                                  plan: 'free',
                                  quota: 2,
                                  used: 0,
                                  remaining: 2,
                                  price: '',
                                  paymentsEnabled: false,
                                  canBuy: false)),
                            ),
                ),
                // Always one line tall, even while billing loads or when empty:
                // the line appearing late moved the form under a tap (run 20).
                // ponytail: a 2-line quota (Pro out, or wrapped at large text) still moves it once.
                Padding(
                  padding: const EdgeInsets.only(top: ForgeSpace.sm),
                  child: ExcludeSemantics(
                    excluding: quota.isEmpty,
                    child: Text(quota.isEmpty ? ' ' : quota,
                        style: ForgeType.ui(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: (flow.billingState?.isOut ?? false) ? ForgeColors.clayDeep : ForgeColors.inkSoft)),
                  ),
                ),
                const SizedBox(height: ForgeSpace.lg),
                KeyedSubtree(
                  key: _photoKey,
                  child: _PhotoPicker(
                    bytes: flow.roomPhoto,
                    onCamera: () => _pickImage(ImageSource.camera),
                    onGallery: () => _pickImage(ImageSource.gallery),
                    onClear: flow.roomPhoto == null ? null : () => context.read<DesignFlowProvider>().setPhoto(null),
                  ),
                ),
                KeyedSubtree(
                    key: _roomKey,
                    child: const _Section(title: 'Room type', hint: 'Required. Pick the room in your photo.')),
                _ChoiceWrap(
                  // A typed room replaces "Other" on the last chip; tapping it edits.
                  options: [...AppConstants.roomTypes, otherRoom],
                  selected: flow.roomType,
                  iconFor: (r) => r == otherRoom ? Icons.edit_outlined : _roomIcon(r),
                  onSelect: (r) =>
                      r == otherRoom ? _askOtherRoom(customRoom) : context.read<DesignFlowProvider>().setRoomType(r),
                ),
                _Section(
                  key: _styleKey,
                  title: 'Style',
                  hint: useMoodSuggestions
                      ? 'Required. Suggested for this mood.'
                      : 'Required. Pick one below or browse the full list.',
                  action: flow.style.isEmpty ? null : 'Clear',
                  onAction: () => context.read<DesignFlowProvider>().setStyle(''),
                ),
                _ChoiceWrap(
                  options: styleOptions,
                  selected: flow.style,
                  // Only Modern gets an icon: a clay star marks it as the one
                  // all-round style with no Explore page.
                  iconFor: (s) => s == 'Modern' ? Icons.star_rounded : null,
                  iconColor: ForgeColors.clay,
                  onSelect: (s) => context.read<DesignFlowProvider>().setStyle(s),
                ),
                // Plain Modern has no vibe, so it has no Explore page.
                if (flow.style == 'Modern') ...[
                  const SizedBox(height: ForgeSpace.sm),
                  Text(
                    'Modern is a broad, everyday look, so it has no page in Explore.',
                    key: const Key('modern-input-note'),
                    style: ForgeType.ui(fontSize: 13, height: 1.4, color: ForgeColors.inkSoft),
                  ),
                ],
                const SizedBox(height: ForgeSpace.md),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ForgeButton(
                    label: 'Browse all styles',
                    icon: Icons.grid_view_rounded,
                    style: ForgeButtonStyle.outline,
                    expand: false,
                    onPressed: () async {
                      final picked =
                          await showStylePickerSheet(context, selected: flow.style.isEmpty ? null : flow.style);
                      if (!context.mounted || picked == null) return;
                      context.read<DesignFlowProvider>().setStyle(picked);
                    },
                  ),
                ),
                const _Section(
                    title: 'About the room',
                    hint:
                        'Light, windows, and which furniture to keep if your photo shows a lot. Optional. You can write in Malay; your design comes back in English.'),
                // Run 25: screen readers named this box by its example text only.
                MergeSemantics(
                  child: Semantics(
                    label: 'About the room',
                    child: TextField(
                      controller: _description,
                      maxLines: 4,
                      minLines: 3,
                      style: ForgeType.ui(fontSize: 16, height: 1.45, color: ForgeColors.ink),
                      decoration: const InputDecoration(
                          hintText:
                              'e.g. Bright corner bedroom, window facing west. Keep the wardrobe and bed, replace the rest…'),
                    ),
                  ),
                ),
                _Section(
                  key: _sizeKey,
                  title: 'Size',
                  hint: 'Required. In ${_unit.label.toLowerCase()}, a rough guess is fine.',
                  action: 'Change unit',
                  onAction: () => showMeasurementUnitSheet(context, onChanged: _applyUnit),
                ),
                Row(
                  children: [
                    Expanded(child: _DimField(controller: _length, label: 'Length', suffix: _unit.code)),
                    const SizedBox(width: ForgeSpace.sm),
                    Expanded(child: _DimField(controller: _width, label: 'Width', suffix: _unit.code)),
                    const SizedBox(width: ForgeSpace.sm),
                    Expanded(child: _DimField(controller: _height, label: 'Height', suffix: _unit.code)),
                  ],
                ),
                const _Section(title: 'Budget', hint: 'Optional. We\'ll pick IKEA pieces that fit.'),
                _ChoiceWrap(
                  options: ['No limit', ..._budgetPresets.map(_rm), otherBudget],
                  selected: budget == null ? 'No limit' : _rm(budget),
                  iconFor: (b) => b == otherBudget ? Icons.edit_outlined : null,
                  onSelect: (b) {
                    final flow = context.read<DesignFlowProvider>();
                    if (b == otherBudget) {
                      _askOtherBudget(customBudget);
                    } else {
                      flow.setBudget(b == 'No limit' ? null : _budgetPresets.firstWhere((p) => _rm(p) == b));
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        // The nav's place: close, then Generate. Until the form is complete the
        // button counts what's left and jumps to the first one. Out of designs,
        // it leads to the plans instead (run 18 farid 43; run 22: a separate
        // See plans row arrived with billing and moved the form).
        if (!widget.keyboardOpen)
          ForgeActionNav(
            onClose: widget.onClose,
            child: (flow.billingState?.isOut ?? false)
                ? ForgeButton(
                    label: 'See plans',
                    icon: Icons.workspace_premium_outlined,
                    onPressed: () => showPaywall(context, flow.billingState!))
                : canSubmit
                    ? ForgeButton(label: 'Generate design', icon: Icons.auto_awesome, onPressed: _submit)
                    : Semantics(
                        hint: 'Still needed: ${missing.map((m) => m.$1).join(', ')}. Tap to go to the first.',
                        child: ForgeButton(
                          // Run 29 (farid): name what's left, not just count it.
                          label: 'Add ${missing.first.$1}${missing.length > 1 ? ' (+${missing.length - 1})' : ''}',
                          icon: Icons.checklist_rounded,
                          style: ForgeButtonStyle.outline,
                          onPressed: () => _goTo(missing.first.$2),
                        ),
                      ),
          ),
      ],
    );
  }
}

IconData _roomIcon(String room) {
  switch (room) {
    case 'Bedroom':
      return Icons.bed_outlined;
    case 'Living Room':
      return Icons.weekend_outlined;
    case 'Studio Apartment':
      return Icons.apartment_outlined;
    case 'Home Office':
      return Icons.computer_outlined;
    case 'Dining Room':
      return Icons.restaurant_outlined;
    case 'Kitchen':
      return Icons.kitchen_outlined;
    default:
      return Icons.chair_alt_outlined;
  }
}

const _budgetPresets = [500, 1000, 2000, 5000];
String _rm(int n) => formatRm(n);

/// Section title with a one-line hint and an optional text action.
class _Section extends StatelessWidget {
  const _Section({super.key, required this.title, required this.hint, this.action, this.onAction});
  final String title;
  final String hint;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    // Run 27 (mockup A): the action floats in the heading row instead of
    // taking width from the hint, so 'Clear' appearing never rewraps the hint
    // and moves the form. The Stack spans the top padding, so the whole 48 dp
    // button stays tappable.
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: ForgeSpace.xxl, bottom: ForgeSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(right: action == null ? 0 : 96),
                child: Text(title, style: Theme.of(context).textTheme.titleLarge),
              ),
              const SizedBox(height: 2),
              Text(hint, style: ForgeType.ui(fontSize: 13.5, color: ForgeColors.inkSoft)),
            ],
          ),
        ),
        if (action != null)
          Positioned(
            top: ForgeSpace.xxl - 12,
            right: 0,
            child: TextButton(onPressed: onAction, child: Text(action!)),
          ),
      ],
    );
  }
}

/// Single-select chips: paper with a hairline, ink when chosen.
class _ChoiceWrap extends StatelessWidget {
  const _ChoiceWrap(
      {required this.options, required this.selected, this.iconFor, this.iconColor, required this.onSelect});
  final List<String> options;
  final String selected;
  final IconData? Function(String)? iconFor;
  final Color? iconColor;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: ForgeSpace.sm,
      runSpacing: ForgeSpace.sm,
      children: [
        for (final o in options)
          _Choice(
              icon: iconFor?.call(o),
              iconColor: iconColor,
              label: o,
              selected: selected == o,
              onTap: () => onSelect(o)),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({this.icon, this.iconColor, required this.label, required this.selected, required this.onTap});
  final IconData? icon;
  final Color? iconColor; // unselected only; selected icons follow the text
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? ForgeColors.forgeCream : ForgeColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: ForgeMotion.fast,
          curve: ForgeMotion.easeOut,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? ForgeColors.ink : ForgeColors.paper,
            borderRadius: BorderRadius.circular(ForgeRadius.control),
            border: Border.all(color: selected ? ForgeColors.ink : ForgeColors.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: selected ? fg : (iconColor ?? fg)),
                const SizedBox(width: ForgeSpace.sm),
              ],
              Text(label, style: ForgeType.ui(fontSize: 14.5, fontWeight: FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DimField extends StatelessWidget {
  const _DimField({required this.controller, required this.label, required this.suffix});
  final TextEditingController controller;
  final String label;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    // Merged so screen readers announce the field as "Length", not unnamed.
    return MergeSemantics(
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: ForgeType.ui(
              fontSize: 17, fontWeight: FontWeight.w600, color: ForgeColors.ink, fontFeatures: ForgeType.tabular),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            suffixText: suffix,
            suffixStyle: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft),
          ),
        ),
      ],
    ));
  }
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({required this.bytes, required this.onCamera, required this.onGallery, required this.onClear});
  final Uint8List? bytes;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final actions = Row(
      children: [
        Expanded(
            child: ForgeButton(
                label: 'Camera',
                icon: Icons.photo_camera_outlined,
                style: ForgeButtonStyle.outline,
                onPressed: onCamera)),
        const SizedBox(width: ForgeSpace.sm),
        Expanded(
            child: ForgeButton(
                label: 'Gallery',
                icon: Icons.photo_library_outlined,
                style: ForgeButtonStyle.outline,
                onPressed: onGallery)),
      ],
    );

    if (bytes != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(ForgeRadius.card),
                child: AspectRatio(aspectRatio: 16 / 9, child: Image.memory(bytes!, fit: BoxFit.cover)),
              ),
              if (onClear != null)
                Positioned(
                  top: ForgeSpace.sm,
                  right: ForgeSpace.sm,
                  child: IconButton.filled(
                    tooltip: 'Remove photo',
                    onPressed: onClear,
                    style: IconButton.styleFrom(
                        backgroundColor: ForgeColors.ink.withValues(alpha: 0.7), foregroundColor: Colors.white),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ),
            ],
          ),
          const SizedBox(height: ForgeSpace.sm),
          actions,
        ],
      );
    }

    // Same 16:9 box as the picked photo, so adding one does not push the
    // room types down under a tap (run 20, farid 36, 37).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Material(
            color: ForgeColors.chalk,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ForgeRadius.card), side: const BorderSide(color: ForgeColors.line)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onGallery, // the card looks tappable; Gallery is the common pick
              child: Padding(
                padding: const EdgeInsets.all(ForgeSpace.md),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_a_photo_outlined, size: 28, color: ForgeColors.ink),
                    const SizedBox(height: ForgeSpace.sm),
                    Text('Add a photo of the room',
                        textAlign: TextAlign.center,
                        style: ForgeType.ui(fontSize: 16, fontWeight: FontWeight.w700, color: ForgeColors.ink)),
                    const SizedBox(height: 2),
                    Text('Required, so the result fits your space.',
                        textAlign: TextAlign.center, style: ForgeType.ui(fontSize: 13.5, color: ForgeColors.inkSoft)),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: ForgeSpace.sm),
        actions,
      ],
    );
  }
}
