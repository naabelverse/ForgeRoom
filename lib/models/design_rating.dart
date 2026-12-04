/// Reason codes (in display order) a user can pick when giving a design a thumbs down.
const Map<String, String> ratingReasons = {
  'render_mismatch': "Render doesn't match my room",
  'furniture_fit': "Furniture doesn't fit",
  'wrong_style': 'Not the style I wanted',
  'over_budget': 'Over my budget',
  'other': 'Other',
};

class DesignRating {
  final bool liked;
  final List<String> reasons;
  final String comment;
  final DateTime? ratedAt;
  const DesignRating({
    required this.liked,
    this.reasons = const [],
    this.comment = '',
    this.ratedAt,
  });

  factory DesignRating.fromJson(Map<String, dynamic> json) => DesignRating(
        liked: json['value'] == 'up',
        reasons: List<String>.from((json['reasons'] ?? []).map((e) => e.toString())),
        comment: json['comment']?.toString() ?? '',
        ratedAt: json['ratedAt'] != null ? DateTime.tryParse(json['ratedAt'].toString()) : null,
      );

  /// reasons and comment are always sent (never null): the backend rejects null.
  Map<String, dynamic> toJson() => {
        'value': liked ? 'up' : 'down',
        'reasons': reasons,
        'comment': comment,
      };
}
