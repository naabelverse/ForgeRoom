import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/furniture_product.dart';
import '../services/event_log.dart';
import '../utils/price_format.dart';
import '../utils/theme.dart';
import 'forge_card.dart';

/// One line of the shopping list: product photo, name, retailer, price.
/// Tapping opens the retailer's page.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, this.onSwap});
  final FurnitureProduct product;
  final VoidCallback? onSwap;

  Future<void> _openRetailer() async {
    final url = product.retailerLink;
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    EventLog.add('ikea_tap', label: product.name);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasLink = product.retailerLink?.isNotEmpty ?? false;
    return Semantics(
      label:
          '${product.name}, ${product.retailer}${product.price != null ? ', ${product.price}' : ''}',
      hint: hasLink ? 'Opens the retailer page' : null,
      child: ForgeCard(
        padding: const EdgeInsets.all(ForgeSpace.sm),
        onTap: hasLink ? _openRetailer : null,
        child: Row(
          children: [
            ExcludeSemantics(
                child: ClipRRect(
              borderRadius: BorderRadius.circular(ForgeRadius.control - 2),
              child: SizedBox(
                width: 84,
                height: 84,
                child: product.imageUrl != null && product.imageUrl!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: product.imageUrl!,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _placeholder(),
                        placeholder: (_, __) => _placeholder(),
                      )
                    : _placeholder(),
              ),
            )),
            const SizedBox(width: ForgeSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The card's label already says these; Swap stays its own button.
                  ExcludeSemantics(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(product.name,
                            style: ForgeType.ui(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                height: 1.3,
                                color: ForgeColors.ink)),
                        const SizedBox(height: 2),
                        Text(product.retailer,
                            style: ForgeType.ui(
                                fontSize: 13, color: ForgeColors.inkSoft)),
                        if (product.price != null) ...[
                          const SizedBox(height: 6),
                          Text(showPrice(product.price!),
                              style: ForgeType.ui(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: ForgeColors.green,
                                  fontFeatures: ForgeType.tabular)),
                        ],
                      ])),
                  if (onSwap != null)
                    TextButton(
                      onPressed: onSwap,
                      style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(48, 36),
                          alignment: Alignment.centerLeft),
                      child: const Text('Swap'),
                    ),
                ],
              ),
            ),
            if (hasLink)
              const Padding(
                padding: EdgeInsets.only(right: ForgeSpace.sm),
                child: Icon(Icons.north_east,
                    size: 18, color: ForgeColors.inkSoft),
              ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => const ColoredBox(
        color: ForgeColors.chalk,
        child: Center(
            child: Icon(Icons.chair_outlined, color: ForgeColors.inkSoft)),
      );
}
