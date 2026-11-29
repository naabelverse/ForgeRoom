import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../utils/theme.dart';

/// House mark on an espresso tile, "ForgeRoom" in Young Serif and
/// "ADMIN CONSOLE" under it.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: ForgeColors.ink, borderRadius: BorderRadius.circular(9)),
          alignment: Alignment.center,
          child: SvgPicture.asset('assets/admin/forge_mark.svg', width: 22, height: 22),
        ),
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
