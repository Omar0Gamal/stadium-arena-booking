import 'dart:collection';

import 'package:equatable/equatable.dart';

enum CollectionChangeType { added, modified, removed }

class DocumentDelta<T> extends Equatable {
  const DocumentDelta({
    required this.id,
    required this.type,
    required this.oldIndex,
    required this.newIndex,
    this.data,
  });

  final String id;
  final CollectionChangeType type;
  final int oldIndex;
  final int newIndex;
  final T? data;

  @override
  List<Object?> get props => [id, type, oldIndex, newIndex, data];
}

class OrderedCollection<T> extends Equatable {
  const OrderedCollection({
    this.byId = const {},
    this.orderedIds = const [],
  });

  final Map<String, T> byId;
  final List<String> orderedIds;

  bool get isEmpty => orderedIds.isEmpty;
  bool get isNotEmpty => orderedIds.isNotEmpty;
  int get length => orderedIds.length;

  T? operator [](String id) => byId[id];

  bool containsId(String id) => byId.containsKey(id);

  List<T> get items => List<T>.unmodifiable([
        for (final id in orderedIds)
          if (byId.containsKey(id)) byId[id]!,
      ]);

  @override
  List<Object?> get props => [byId, orderedIds];
}

OrderedCollection<T> applyDocumentDeltas<T>(
  OrderedCollection<T> current,
  List<DocumentDelta<T>> deltas,
) {
  if (deltas.isEmpty) return current;

  final nextMap = Map<String, T>.from(current.byId);
  final nextIds = List<String>.from(current.orderedIds);

  for (final delta in deltas) {
    switch (delta.type) {
      case CollectionChangeType.removed:
        nextMap.remove(delta.id);
        final existingIndex = nextIds.indexOf(delta.id);
        if (existingIndex != -1) {
          nextIds.removeAt(existingIndex);
        } else if (delta.oldIndex >= 0 && delta.oldIndex < nextIds.length) {
          nextIds.removeAt(delta.oldIndex);
        }

      case CollectionChangeType.added:
        final data = delta.data;
        if (data == null) continue;
        nextMap[delta.id] = data;
        nextIds.remove(delta.id);
        if (delta.newIndex >= 0 && delta.newIndex <= nextIds.length) {
          nextIds.insert(delta.newIndex, delta.id);
        } else {
          nextIds.add(delta.id);
        }

      case CollectionChangeType.modified:
        final data = delta.data;
        if (data == null) continue;
        nextMap[delta.id] = data;
        final existingIndex = nextIds.indexOf(delta.id);
        if (existingIndex != -1) {
          if (delta.newIndex >= 0 && delta.newIndex != existingIndex) {
            nextIds.removeAt(existingIndex);
            final targetIndex = delta.newIndex.clamp(0, nextIds.length);
            nextIds.insert(targetIndex, delta.id);
          }
        } else {
          if (delta.newIndex >= 0 && delta.newIndex <= nextIds.length) {
            nextIds.insert(delta.newIndex, delta.id);
          } else {
            nextIds.add(delta.id);
          }
        }
    }
  }

  return OrderedCollection<T>(
    byId: Map<String, T>.unmodifiable(nextMap),
    orderedIds: List<String>.unmodifiable(nextIds),
  );
}

/// Fixed-capacity FIFO set for bounding seen-document ID deduplication.
class BoundedIdCache {
  BoundedIdCache({this.maxEntries = 500}) : assert(maxEntries > 0);

  final int maxEntries;
  final Queue<String> _order = Queue<String>();
  final Set<String> _seen = <String>{};

  int get length => _seen.length;

  bool contains(String id) => _seen.contains(id);

  /// Adds [id] to the cache and returns `true` if it was not previously seen.
  bool add(String id) {
    if (!_seen.add(id)) {
      return false;
    }
    _order.addLast(id);
    while (_order.length > maxEntries) {
      final oldest = _order.removeFirst();
      _seen.remove(oldest);
    }
    return true;
  }

  void clear() {
    _order.clear();
    _seen.clear();
  }
}
