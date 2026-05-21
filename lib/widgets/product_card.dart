import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/furniture_product.dart';
import '../utils/theme.dart';
import 'forge_card.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product});
  final FurnitureProduct product;

  Future<void> _openRetailer() async {
    final url = product.retailerLink;
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ForgeCard(
      padding: const EdgeInsets.all(12),
      onTap: _openRetailer,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 72, height: 72,
              child: product.imageUrl != null && product.imageUrl!.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: product.imageUrl!,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => _placeholder(),
                      placeholder: (_, __) => _placeholder(),
                    )
                  : _placeholder(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 15),
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Text(product.retailer,
                    style: const TextStyle(color: ForgeColors.forgeSlate, fontSize: 12)),
                const SizedBox(height: 4),
                if (product.price != null)
                  Text(product.price!,
                      style: const TextStyle(
                          color: ForgeColors.forgeAmber, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const Icon(Icons.open_in_new, size: 18, color: ForgeColors.forgeSlate),
        ],
      ),
    );
  }

  Widget _placeholder() => Container(
        color: const Color(0xFFEFEAE0),
        child: const Icon(Icons.chair_outlined, color: ForgeColors.forgeSlate),
      );
}