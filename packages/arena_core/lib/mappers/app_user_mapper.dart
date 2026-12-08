import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import 'firestore_timestamp_utils.dart';

class AppUserMapper {
  const AppUserMapper._();

  static AppUser fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return AppUser(
      uid: (data['uid'] as String?) ?? doc.id,
      name: (data['name'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      createdAt: parseFirestoreTimestamp(data['createdAt']),
    );
  }

  static Map<String, dynamic> toFirestore(AppUser user) {
    return {
      'uid': user.uid,
      'name': user.name,
      'email': user.email,
      'createdAt': Timestamp.fromDate(user.createdAt),
    };
  }
}
