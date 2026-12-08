import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class MyTicketsState extends Equatable {
  const MyTicketsState({
    this.collection = const OrderedCollection<BookingEvent>(),
    this.isLoading = true,
    this.errorMessage,
  });

  final OrderedCollection<BookingEvent> collection;
  final bool isLoading;
  final String? errorMessage;

  MyTicketsState copyWith({
    OrderedCollection<BookingEvent>? collection,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MyTicketsState(
      collection: collection ?? this.collection,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [collection, isLoading, errorMessage];
}

class MyTicketsCubit extends Cubit<MyTicketsState> {
  MyTicketsCubit({
    required BookingRepository bookingRepository,
    required this.userId,
  })  : _bookingRepository = bookingRepository,
        super(const MyTicketsState()) {
    _ticketsSub = _bookingRepository
        .watchUserBookings(userId, onInitialEmpty: _handleInitialEmpty)
        .listen(
          _handleDeltas,
          onError: _handleError,
        );
  }

  final BookingRepository _bookingRepository;
  final String userId;
  StreamSubscription<List<DocumentDelta<BookingEvent>>>? _ticketsSub;

  void _handleInitialEmpty() {
    if (isClosed) return;
    emit(state.copyWith(isLoading: false, clearError: true));
  }

  void _handleDeltas(List<DocumentDelta<BookingEvent>> deltas) {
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

  @override
  Future<void> close() async {
    await _ticketsSub?.cancel();
    return super.close();
  }
}
