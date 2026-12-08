import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/document_delta.dart';

CollectionChangeType _mapDocumentChangeType(DocumentChangeType type) {
  switch (type) {
    case DocumentChangeType.added:
      return CollectionChangeType.added;
    case DocumentChangeType.modified:
      return CollectionChangeType.modified;
    case DocumentChangeType.removed:
      return CollectionChangeType.removed;
  }
}

/// Watches a Firestore [query] using `snapshot.docChanges` and emits only
/// changed documents via [DocumentDelta]. Never emits empty delta lists.
///
/// If the very first snapshot arrives with zero documents, [onInitialEmpty] is
/// invoked once so consumers can exit loading state without emitting `[]`.
Stream<List<DocumentDelta<T>>> watchFirestoreQueryDeltas<T>(
  Query<Map<String, dynamic>> query,
  T Function(DocumentSnapshot<Map<String, dynamic>> doc) fromSnapshot, {
  void Function()? onInitialEmpty,
}) {
  late final StreamController<List<DocumentDelta<T>>> controller;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub;
  var hasSeenFirstSnapshot = false;

  controller = StreamController<List<DocumentDelta<T>>>(
    onListen: () {
      sub = query.snapshots().listen(
        (snapshot) {
          final changes = snapshot.docChanges;
          if (changes.isEmpty) {
            if (!hasSeenFirstSnapshot) {
              hasSeenFirstSnapshot = true;
              onInitialEmpty?.call();
            }
            return;
          }
          hasSeenFirstSnapshot = true;

          final deltas = <DocumentDelta<T>>[];
          for (final change in changes) {
            final type = _mapDocumentChangeType(change.type);
            deltas.add(
              DocumentDelta<T>(
                id: change.doc.id,
                type: type,
                oldIndex: change.oldIndex,
                newIndex: change.newIndex,
                data: type == CollectionChangeType.removed
                    ? null
                    : fromSnapshot(change.doc),
              ),
            );
          }

          if (deltas.isNotEmpty && !controller.isClosed) {
            controller.add(List<DocumentDelta<T>>.unmodifiable(deltas));
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!controller.isClosed) {
            controller.addError(error, stackTrace);
          }
        },
      );
    },
    onCancel: () async {
      await sub?.cancel();
      sub = null;
      if (!controller.isClosed) {
        await controller.close();
      }
    },
  );

  return controller.stream;
}
