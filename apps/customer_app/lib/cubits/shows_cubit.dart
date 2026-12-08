import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ShowsState extends Equatable {
  const ShowsState({
    this.collection = const OrderedCollection<ShowModel>(),
    this.searchQuery = '',
    this.isLoading = true,
    this.errorMessage,
  });

  final OrderedCollection<ShowModel> collection;
  final String searchQuery;
  final bool isLoading;
  final String? errorMessage;

  bool get hasShows => collection.isNotEmpty;

  List<String> get filteredIds {
    final query = searchQuery.toLowerCase();
    if (query.isEmpty) return collection.orderedIds;
    return List<String>.unmodifiable([
      for (final id in collection.orderedIds)
        if ((collection[id]?.title.toLowerCase() ?? '').contains(query)) id,
    ]);
  }

  ShowsState copyWith({
    OrderedCollection<ShowModel>? collection,
    String? searchQuery,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ShowsState(
      collection: collection ?? this.collection,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [collection, searchQuery, isLoading, errorMessage];
}

class ShowsCubit extends Cubit<ShowsState> {
  ShowsCubit({required ShowRepository showRepository})
      : _showRepository = showRepository,
        super(const ShowsState()) {
    _showsSub = _showRepository
        .watchShows(onInitialEmpty: _handleInitialEmpty)
        .listen(
          _handleDeltas,
          onError: _handleError,
        );
  }

  final ShowRepository _showRepository;
  StreamSubscription<List<DocumentDelta<ShowModel>>>? _showsSub;

  void _handleInitialEmpty() {
    if (isClosed) return;
    emit(state.copyWith(isLoading: false, clearError: true));
  }

  void _handleDeltas(List<DocumentDelta<ShowModel>> deltas) {
    if (isClosed) return;
    final nextCollection = applyDocumentDeltas(state.collection, deltas);
    emit(
      state.copyWith(
        collection: nextCollection,
        isLoading: false,
        clearError: true,
      ),
    );
  }

  void _handleError(Object error) {
    if (isClosed) return;
    emit(
      state.copyWith(
        isLoading: false,
        errorMessage: error.toString(),
      ),
    );
  }

  void updateSearchQuery(String value) {
    final normalized = value.trim();
    if (normalized == state.searchQuery) return;
    emit(state.copyWith(searchQuery: normalized));
  }

  void clearSearch() {
    if (state.searchQuery.isEmpty) return;
    emit(state.copyWith(searchQuery: ''));
  }

  @override
  Future<void> close() async {
    await _showsSub?.cancel();
    return super.close();
  }
}
