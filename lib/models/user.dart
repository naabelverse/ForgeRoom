class AppUser {
  final String id;
  final String name;
  final String email;
  final String? avatarUrl;

  /// Google account id, set when the user signed in with Google. Used to decide
  /// whether the profile photo is synced from Google (read-only) or whether the
  /// user manages it themselves (initials avatar / custom upload).
  final String? googleId;

  /// Whether this account has a password set (false for Google-only accounts).
  /// Drives whether "Change password" is offered in the profile.
  final bool hasPassword;

  /// When the account was created (the server's `createdAt`). Null for a
  /// session stored before this field existed, until the next sign-in.
  final DateTime? createdAt;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
    this.googleId,
    this.hasPassword = true,
    this.createdAt,
  });

  /// True when this account is linked to Google, meaning its photo comes from
  /// the Google profile rather than a user-uploaded image.
  bool get isGoogleUser => googleId != null && googleId!.isNotEmpty;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final avatar = json['avatarUrl']?.toString();
    final google = json['googleId']?.toString();
    return AppUser(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      avatarUrl: (avatar == null || avatar.isEmpty) ? null : avatar,
      googleId: (google == null || google.isEmpty) ? null : google,
      hasPassword:
          json['hasPassword'] as bool? ?? (google == null || google.isEmpty),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
        '_id': id,
        'name': name,
        'email': email,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
        if (googleId != null) 'googleId': googleId,
        'hasPassword': hasPassword,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      };
}
