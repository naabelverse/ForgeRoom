import 'package:flutter/material.dart';

import '../../utils/theme.dart';
import '../../widgets/forge_mark.dart';

/// The ForgeRoom mark on its linen tile, "ForgeRoom" in Young Serif and
/// "ADMIN CONSOLE" under it. [stacked] puts a larger tile above a centred
/// wordmark, like the loading screen (used on sign-in).
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.stacked = false});

  final bool stacked;

  @override
  Widget build(BuildContext context) {
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ForgeMarkTile(size: 56),
          const SizedBox(height: 12),
          Text('ForgeRoom', style: ForgeType.display(fontSize: 22, color: ForgeColors.ink, height: 1.1)),
          const SizedBox(height: 4),
          Text(
            'ADMIN CONSOLE',
            style: ForgeType.ui(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.8,
              color: ForgeColors.inkSoft,
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ForgeMarkTile(size: 34),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ForgeRoom',
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: ForgeType.display(fontSize: 18, color: ForgeColors.ink, height: 1.1)),
              const SizedBox(height: 2),
              Text(
                'ADMIN CONSOLE',
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: ForgeType.ui(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.8, // 0.18em at 10 px
                  color: ForgeColors.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
