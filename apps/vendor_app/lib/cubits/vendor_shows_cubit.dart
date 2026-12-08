import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class VendorShowsState extends Equatable {
  const VendorShowsState({
    this.collection = const OrderedCollection<ShowModel>(),
    this.isLoading = true,
    this.errorMessage,
    this.deletingShowId,
    this.feedbackMessage,
    this.feedbackSeq = 0,
  });

  final OrderedCollection<ShowModel> collection;
  final bool isLoading;
  final String? errorMessage;
  final String? deletingShowId;
  final String? feedbackMessage;
  final int feedbackSeq;

  VendorShowsState copyWith({
    OrderedCollection<ShowModel>? collection,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    String? deletingShowId,
    bool clearDeletingShowId = false,
    String? feedbackMessage,
    bool clearFeedback = false,
    int? feedbackSeq,
  }) {
    return VendorShowsState(
      collection: collection ?? this.collection,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      deletingShowId: clearDeletingShowId
          ? null
          : (deletingShowId ?? this.deletingShowId),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      feedbackSeq: feedbackSeq ?? this.feedbackSeq,
    );
  }

  @override
  List<Object?> get props => [
        collection,
        isLoading,
        errorMessage,
        deletingShowId,
        feedbackMessage,
        feedbackSeq,
      ];
}

class VendorShowsCubit extends Cubit<VendorShowsState> {
  VendorShowsCubit({required ShowRepository showRepository})
      : _showRepository = showRepository,
        super(const VendorShowsState()) {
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

  Future<void> deleteShow(ShowModel show) async {
    if (state.deletingShowId == show.id) return;
    emit(state.copyWith(deletingShowId: show.id, clearFeedback: true));

    try {
      await _showRepository.deleteShow(show.id);
      if (!isClosed) {
        emit(
          state.copyWith(
            clearDeletingShowId: true,
            feedbackMessage: 'Deleted "${show.title}"',
            feedbackSeq: state.feedbackSeq + 1,
          ),
        );
      }
    } catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(
            clearDeletingShowId: true,
            feedbackMessage: 'Could not delete show: $e',
            feedbackSeq: state.feedbackSeq + 1,
          ),
        );
      }
    }
  }

  void clearFeedback() {
    if (state.feedbackMessage != null) {
      emit(state.copyWith(clearFeedback: true));
    }
  }

  @override
  Future<void> close() async {
    await _showsSub?.cancel();
    return super.close();
  }
}
