import '../../domain/entities/contact.dart';

/// Data model: JSON (dummyjson) + SQLite row mapping.
class ContactModel extends Contact {
  const ContactModel({super.id, super.remoteId, required super.firstName,
    required super.lastName, required super.email, required super.phone,
    super.imageUrl, required super.updatedAt, super.deleted});

  factory ContactModel.fromRemoteJson(Map<String, dynamic> j) => ContactModel(
        remoteId: j['id'] as int?,
        firstName: j['firstName'] as String? ?? '',
        lastName: j['lastName'] as String? ?? '',
        email: j['email'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        imageUrl: j['image'] as String?,
        updatedAt: DateTime.now().toUtc(),
      );

  factory ContactModel.fromDb(Map<String, Object?> r) => ContactModel(
        id: r['id'] as int?, remoteId: r['remote_id'] as int?,
        firstName: r['first_name'] as String, lastName: r['last_name'] as String,
        email: r['email'] as String, phone: r['phone'] as String,
        imageUrl: r['image_url'] as String?,
        updatedAt: DateTime.parse(r['updated_at'] as String),
        deleted: (r['deleted'] as int) == 1,
      );

  Map<String, Object?> toDb() => {
        if (id != null) 'id': id,
        'remote_id': remoteId, 'first_name': firstName, 'last_name': lastName,
        'email': email, 'phone': phone, 'image_url': imageUrl,
        'updated_at': updatedAt.toIso8601String(), 'deleted': deleted ? 1 : 0,
      };

  Map<String, dynamic> toRemoteJson() => {
        'firstName': firstName, 'lastName': lastName, 'email': email, 'phone': phone,
      };

  factory ContactModel.fromEntity(Contact c) => ContactModel(
        id: c.id, remoteId: c.remoteId, firstName: c.firstName, lastName: c.lastName,
        email: c.email, phone: c.phone, imageUrl: c.imageUrl,
        updatedAt: c.updatedAt, deleted: c.deleted);
}
