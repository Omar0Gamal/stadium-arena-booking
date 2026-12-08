import 'package:cloud_firestore/cloud_firestore.dart';

/// Deterministic fallback timestamp used when Firestore documents have a null
/// or pending server timestamp so value equality and `.distinct()` remain stable.
final DateTime kFirestoreEpochFallback = DateTime.fromMillisecondsSinceEpoch(0);

DateTime parseFirestoreTimestamp(Object? value) {
  if (value is Timestamp) {
    return value.toDate();
  }
  return kFirestoreEpochFallback;
}
