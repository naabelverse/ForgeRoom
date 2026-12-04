class FurnitureProduct {
  final String name;
  final String? imageUrl;
  final String? price;
  final String? retailerLink;
  final String retailer;
  final bool bought;
  final List<FurnitureProduct> alternatives;

  const FurnitureProduct({
    required this.name,
    this.imageUrl,
    this.price,
    this.retailerLink,
    required this.retailer,
    this.bought = false,
    this.alternatives = const [],
  });

  FurnitureProduct copyWith({bool? bought}) => FurnitureProduct(
        name: name,
        imageUrl: imageUrl,
        price: price,
        retailerLink: retailerLink,
        retailer: retailer,
        bought: bought ?? this.bought,
        alternatives: alternatives,
      );

  factory FurnitureProduct.fromJson(Map<String, dynamic> json) => FurnitureProduct(
        name: json['name']?.toString() ?? 'Unnamed product',
        imageUrl: json['imageUrl']?.toString(),
        price: json['price']?.toString(),
        retailerLink: json['retailerLink']?.toString(),
        retailer: json['retailer']?.toString() ?? 'unknown',
        bought: json['bought'] == true,
        alternatives: ((json['alternatives'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(FurnitureProduct.fromJson)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'imageUrl': imageUrl,
        'price': price,
        'retailerLink': retailerLink,
        'retailer': retailer,
        'bought': bought,
        'alternatives': alternatives.map((a) => a.toJson()).toList(),
      };
}