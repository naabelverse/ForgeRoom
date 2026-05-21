class FurnitureProduct {
  final String name;
  final String? imageUrl;
  final String? price;
  final String? retailerLink;
  final String retailer;

  const FurnitureProduct({
    required this.name,
    this.imageUrl,
    this.price,
    this.retailerLink,
    required this.retailer,
  });

  factory FurnitureProduct.fromJson(Map<String, dynamic> json) => FurnitureProduct(
        name: json['name']?.toString() ?? 'Unnamed product',
        imageUrl: json['imageUrl']?.toString(),
        price: json['price']?.toString(),
        retailerLink: json['retailerLink']?.toString(),
        retailer: json['retailer']?.toString() ?? 'unknown',
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'imageUrl': imageUrl,
        'price': price,
        'retailerLink': retailerLink,
        'retailer': retailer,
      };
}