/// Domain entity. Pure Dart, no Flutter/DB dependencies.
class Contact {
  final int? id; // local DB id (null before first insert)
  final int? remoteId; // dummyjson id, null for locally-created contacts
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String? imageUrl;
  final DateTime updatedAt;
  final bool deleted; // tombstone for offline delete sync

  const Contact({
    this.id, this.remoteId, required this.firstName, required this.lastName,
    required this.email, required this.phone, this.imageUrl,
    required this.updatedAt, this.deleted = false,
  });

  String get fullName => '$firstName $lastName'.trim();

  Contact copyWith({int? id, int? remoteId, String? firstName, String? lastName,
      String? email, String? phone, String? imageUrl, DateTime? updatedAt, bool? deleted}) =>
    Contact(id: id ?? this.id, remoteId: remoteId ?? this.remoteId,
      firstName: firstName ?? this.firstName, lastName: lastName ?? this.lastName,
      email: email ?? this.email, phone: phone ?? this.phone,
      imageUrl: imageUrl ?? this.imageUrl, updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted);

  @override bool operator ==(Object other) => other is Contact && other.id == id && other.updatedAt == updatedAt;
  @override int get hashCode => Object.hash(id, updatedAt);
}
