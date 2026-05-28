import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/design_flow_provider.dart';
import '../utils/constants.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_button.dart';
import '../widgets/forge_card.dart';
import '../widgets/forge_text_field.dart';
import '../widgets/section_header.dart';
import '../widgets/style_card.dart';
import 'loading_screen.dart';

class InputScreen extends StatefulWidget {
  const InputScreen({super.key});
  @override
  State<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends State<InputScreen> {
  final _description = TextEditingController();
  final _length = TextEditingController(text: '4.0');
  final _width = TextEditingController(text: '3.0');
  final _height = TextEditingController(text: '2.8');
  final _picker = ImagePicker();

  @override
  void dispose() {
    _description.dispose();
    _length.dispose();
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final x = await _picker.pickImage(source: source, maxWidth: 1600);
    if (x == null) return;
    if (!mounted) return;
    context.read<DesignFlowProvider>().setPhoto(File(x.path));
  }

  void _submit() {
    final p = context.read<DesignFlowProvider>();
    p.setDescription(_description.text.trim());
    p.setDimensions(
      l: double.tryParse(_length.text) ?? p.lengthM,
      w: double.tryParse(_width.text) ?? p.widthM,
      h: double.tryParse(_height.text) ?? p.heightM,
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
    return Scaffold(
      appBar: AppBar(title: const Text('New design')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ForgeAnimations.fadeInUp(const SectionHeader(
            title: 'Tell us about your room',
            subtitle: 'Photo, description, dimensions, style.',
          )),
          _PhotoPicker(file: flow.roomPhoto, onCamera: () => _pickImage(ImageSource.camera), onGallery: () => _pickImage(ImageSource.gallery)),
          const SizedBox(height: 20),
          ForgeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Room type', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8, runSpacing: 8,
                  children: AppConstants.roomTypes
                      .map((r) => StyleCard(
                            label: r,
                            selected: flow.roomType == r,
                            onTap: () => context.read<DesignFlowProvider>().setRoomType(r),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ForgeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Preferred style', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8, runSpacing: 8,
                  children: AppConstants.designStyles
                      .map((s) => StyleCard(
                            label: s,
                            selected: flow.style == s,
                            onTap: () => context.read<DesignFlowProvider>().setStyle(s),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ForgeTextField(
            controller: _description, label: 'Describe your room',
            hint: 'e.g. a bright corner bedroom with a small window facing west',
            maxLines: 4,
          ),
          const SizedBox(height: 16),
          ForgeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dimensions (meters)', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: ForgeTextField(
                    controller: _length, label: 'Length',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  )),
                  const SizedBox(width: 12),
                  Expanded(child: ForgeTextField(
                    controller: _width, label: 'Width',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  )),
                  const SizedBox(width: 12),
                  Expanded(child: ForgeTextField(
                    controller: _height, label: 'Height',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  )),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ForgeButton(
            label: 'Generate design',
            icon: Icons.auto_awesome,
            onPressed: _submit,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({required this.file, required this.onCamera, required this.onGallery});
  final File? file;
  final VoidCallback onCamera;
  final VoidCallback onGallery;

  @override
  Widget build(BuildContext context) {
    return ForgeCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (file != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Image.file(file!, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 12),
          ] else ...[
            Container(
              height: 160,
              decoration: BoxDecoration(
                color: const Color(0xFFEFEAE0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Icon(Icons.image_outlined, size: 40, color: ForgeColors.forgeSlate),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: ForgeButton(
                  label: 'Camera', icon: Icons.camera_alt_outlined,
                  onPressed: onCamera, style: ForgeButtonStyle.outline,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ForgeButton(
                  label: 'Gallery', icon: Icons.photo_library_outlined,
                  onPressed: onGallery, style: ForgeButtonStyle.outline,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}