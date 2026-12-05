import 'package:flutter/material.dart';

import '../models/design_rating.dart';
import '../utils/theme.dart';

/// "How's this design?" card: both answers submit at once; Not quite then
/// asks why, and Send updates the rating with the reasons.
class DesignRatingCard extends StatefulWidget {
  const DesignRatingCard({super.key, required this.rating, required this.onSubmit, this.note});
  final DesignRating? rating;
  /// Small line under the title, e.g. that rating also saves the design.
  final String? note;
  final Future<void> Function(DesignRating) onSubmit;

  @override
  State<DesignRatingCard> createState() => _DesignRatingCardState();
}

class _DesignRatingCardState extends State<DesignRatingCard> {
  late bool? _liked = widget.rating?.liked;
  late final Set<String> _reasons = {...?widget.rating?.reasons};
  late final TextEditingController _note =
      TextEditingController(text: widget.rating?.comment ?? '');
  bool _busy = false;
  bool _thanks = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit(DesignRating r, {bool? revertTo}) async {
    setState(() {
      _busy = true;
      _thanks = false;
    });
    try {
      await widget.onSubmit(r);
      if (mounted) setState(() => _thanks = true);
    } catch (_) {
      if (mounted) {
        if (revertTo != null || r.liked) setState(() => _liked = revertTo);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Couldn't save your rating. Try again.")));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _love() {
    final prev = _liked;
    setState(() => _liked = true);
    _submit(const DesignRating(liked: true), revertTo: prev);
  }

  /// Run 13 (farid): saves the rating at once, like Love it, so "Rating saves
  /// it to History." holds for both. Send then adds the reasons.
  void _notQuite() {
    if (_liked == false) return;
    final prev = _liked;
    setState(() => _liked = false);
    _submit(const DesignRating(liked: false), revertTo: prev);
  }

  void _send() => _submit(DesignRating(
        liked: false,
        // Keep display order, not tap order.
        reasons: [for (final k in ratingReasons.keys) if (_reasons.contains(k)) k],
        comment: _note.text.trim(),
      ));

  Widget _pill(String label, bool selected, VoidCallback onTap) => Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          enabled: !_busy,
          excludeSemantics: true,
          label: label,
          onTap: _busy ? null : onTap,
          child: Material(
            color: selected ? ForgeColors.clayTint : ForgeColors.paper,
            shape: StadiumBorder(
                side: BorderSide(
                    color: selected ? ForgeColors.clay : ForgeColors.line,
                    width: selected ? 1.5 : 1)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: _busy ? null : onTap,
              child: SizedBox(
                height: 48,
                child: Center(
                  child: Text(label,
                      style: ForgeType.ui(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: ForgeColors.ink)),
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(ForgeSpace.md),
      decoration: BoxDecoration(
        color: ForgeColors.paper,
        border: Border.all(color: ForgeColors.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("How's this design?", style: text.titleMedium),
          if (widget.note != null) ...[
            const SizedBox(height: 2),
            Text(widget.note!, style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
          ],
          const SizedBox(height: ForgeSpace.md),
          Row(children: [
            _pill('Love it', _liked == true, _love),
            const SizedBox(width: ForgeSpace.sm),
            _pill('Not quite', _liked == false, _notQuite),
          ]),
          if (_liked == false) ...[
            const SizedBox(height: ForgeSpace.md),
            Row(children: [
              Text('What was off?',
                  style: ForgeType.ui(fontSize: 14.5, fontWeight: FontWeight.w600)),
              const SizedBox(width: ForgeSpace.sm),
              Text('Pick any',
                  style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
            ]),
            const SizedBox(height: ForgeSpace.sm),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final e in ratingReasons.entries)
                FilterChip(
                  label: Text(e.value),
                  selected: _reasons.contains(e.key),
                  selectedColor: ForgeColors.clayTint,
                  checkmarkColor: ForgeColors.clay,
                  side: BorderSide(
                      color: _reasons.contains(e.key)
                          ? ForgeColors.clay
                          : ForgeColors.line),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: _busy
                      ? null
                      : (v) => setState(
                          () => v ? _reasons.add(e.key) : _reasons.remove(e.key)),
                ),
            ]),
            const SizedBox(height: ForgeSpace.sm),
            TextField(
              controller: _note,
              enabled: !_busy,
              maxLength: 500,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(hintText: 'Anything else? (optional)'),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                style: FilledButton.styleFrom(
                    minimumSize: const Size(88, 48),
                    backgroundColor: ForgeColors.clay,
                    foregroundColor: ForgeColors.forgeCream),
                onPressed: _busy ? null : _send,
                child: const Text('Send'),
              ),
            ),
          ],
          if (_thanks) ...[
            const SizedBox(height: ForgeSpace.sm),
            Text('Thanks for your rating.',
                style: ForgeType.ui(fontSize: 13.5, color: ForgeColors.olive)),
          ],
        ],
      ),
    );
  }
}
