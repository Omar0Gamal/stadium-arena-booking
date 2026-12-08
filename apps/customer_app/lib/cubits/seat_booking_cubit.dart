import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SeatBookingState extends Equatable {
  const SeatBookingState({
    required this.activeSlotId,
    this.slots = const OrderedCollection<TimeSlotModel>(),
    this.isLoading = true,
    this.slotDeleted = false,
    this.streamError,
    this.selectedSeats = const <int>{},
    this.isSubmitting = false,
    this.conflictNotice,
    this.conflictHapticSeq = 0,
    this.confirmedBooking,
  });

  final String activeSlotId;
  final OrderedCollection<TimeSlotModel> slots;
  final bool isLoading;
  final bool slotDeleted;
  final String? streamError;
  final Set<int> selectedSeats;
  final bool isSubmitting;
  final String? conflictNotice;
  final int conflictHapticSeq;
  final BookingEvent? confirmedBooking;

  TimeSlotModel? get activeSlot => slots[activeSlotId];

  List<int> get sortedSelectedSeats => selectedSeats.toList()..sort();

  SeatBookingState copyWith({
    String? activeSlotId,
    OrderedCollection<TimeSlotModel>? slots,
    bool? isLoading,
    bool? slotDeleted,
    String? streamError,
    bool clearStreamError = false,
    Set<int>? selectedSeats,
    bool? isSubmitting,
    String? conflictNotice,
    bool clearConflictNotice = false,
    int? conflictHapticSeq,
    BookingEvent? confirmedBooking,
    bool clearConfirmedBooking = false,
  }) {
    return SeatBookingState(
      activeSlotId: activeSlotId ?? this.activeSlotId,
      slots: slots ?? this.slots,
      isLoading: isLoading ?? this.isLoading,
      slotDeleted: slotDeleted ?? this.slotDeleted,
      streamError:
          clearStreamError ? null : (streamError ?? this.streamError),
      selectedSeats: selectedSeats != null
          ? Set<int>.unmodifiable(selectedSeats)
          : this.selectedSeats,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      conflictNotice:
          clearConflictNotice ? null : (conflictNotice ?? this.conflictNotice),
      conflictHapticSeq: conflictHapticSeq ?? this.conflictHapticSeq,
      confirmedBooking: clearConfirmedBooking
          ? null
          : (confirmedBooking ?? this.confirmedBooking),
    );
  }

  @override
  List<Object?> get props => [
        activeSlotId,
        slots,
        isLoading,
        slotDeleted,
        streamError,
        selectedSeats,
        isSubmitting,
        conflictNotice,
        conflictHapticSeq,
        confirmedBooking,
      ];
}

class SeatBookingCubit extends Cubit<SeatBookingState> {
  SeatBookingCubit({
    required ShowRepository showRepository,
    required BookingRepository bookingRepository,
    required this.showId,
    required String initialSlotId,
  })  : _showRepository = showRepository,
        _bookingRepository = bookingRepository,
        super(SeatBookingState(activeSlotId: initialSlotId)) {
    _slotsSub = _showRepository
        .watchSlots(showId, onInitialEmpty: _handleInitialEmpty)
        .listen(
          _handleSlotDeltas,
          onError: _handleStreamError,
        );
  }

  final ShowRepository _showRepository;
  final BookingRepository _bookingRepository;
  final String showId;

  StreamSubscription<List<DocumentDelta<TimeSlotModel>>>? _slotsSub;

  void _handleInitialEmpty() {
    if (isClosed) return;
    emit(
      state.copyWith(
        isLoading: false,
        slotDeleted: true,
        selectedSeats: const <int>{},
        clearStreamError: true,
      ),
    );
  }

  void _handleSlotDeltas(List<DocumentDelta<TimeSlotModel>> deltas) {
    if (isClosed) return;
    final nextSlots = applyDocumentDeltas(state.slots, deltas);
    final updatedSlot = nextSlots[state.activeSlotId];

    if (updatedSlot == null) {
      emit(
        state.copyWith(
          slots: nextSlots,
          isLoading: false,
          slotDeleted: true,
          selectedSeats: const <int>{},
          clearStreamError: true,
        ),
      );
      return;
    }

    final taken = state.selectedSeats
        .where(updatedSlot.isSeatBooked)
        .toList()
      ..sort();

    if (taken.isNotEmpty) {
      final remaining = Set<int>.from(state.selectedSeats)..removeAll(taken);
      final formatted = taken.map((s) => '#$s').join(', ');
      emit(
        state.copyWith(
          slots: nextSlots,
          isLoading: false,
          slotDeleted: false,
          clearStreamError: true,
          selectedSeats: remaining,
          conflictNotice: 'Seat $formatted was just booked by someone else.',
          conflictHapticSeq: state.conflictHapticSeq + 1,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        slots: nextSlots,
        isLoading: false,
        slotDeleted: false,
        clearStreamError: true,
      ),
    );
  }

  void _handleStreamError(Object err) {
    if (isClosed) return;
    emit(
      state.copyWith(
        isLoading: false,
        streamError: err.toString(),
      ),
    );
  }

  void switchSlot(String newSlotId) {
    if (newSlotId == state.activeSlotId) return;
    final exists = state.slots.containsId(newSlotId);
    emit(
      state.copyWith(
        activeSlotId: newSlotId,
        selectedSeats: const <int>{},
        clearConflictNotice: true,
        slotDeleted: !state.isLoading && !exists,
        clearStreamError: true,
      ),
    );
  }

  void dismissConflictNotice() {
    if (state.conflictNotice != null) {
      emit(state.copyWith(clearConflictNotice: true));
    }
  }

  void clearConfirmedBooking() {
    if (state.confirmedBooking != null) {
      emit(state.copyWith(clearConfirmedBooking: true));
    }
  }

  void toggleSeat(int seatNumber) {
    final currentSlot = state.activeSlot;
    if (currentSlot == null || currentSlot.isSeatBooked(seatNumber)) {
      return;
    }
    final nextSelected = Set<int>.from(state.selectedSeats);
    if (!nextSelected.remove(seatNumber)) {
      nextSelected.add(seatNumber);
    }
    emit(
      state.copyWith(
        selectedSeats: nextSelected,
        clearConflictNotice: true,
      ),
    );
  }

  Future<BookingEvent?> submitBooking(AppUser customer) async {
    if (state.selectedSeats.isEmpty || state.isSubmitting) return null;

    emit(
      state.copyWith(
        isSubmitting: true,
        clearConflictNotice: true,
        clearConfirmedBooking: true,
      ),
    );

    try {
      final seatsToBook = state.sortedSelectedSeats;
      final event = await _bookingRepository.bookSeats(
        showId: showId,
        slotId: state.activeSlotId,
        seatNumbers: seatsToBook,
        customer: customer,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            selectedSeats: const <int>{},
            isSubmitting: false,
            confirmedBooking: event,
          ),
        );
      }
      return event;
    } on SeatAlreadyBookedException catch (e) {
      if (!isClosed) {
        final remaining = Set<int>.from(state.selectedSeats)
          ..removeAll(e.conflictingSeats);
        emit(
          state.copyWith(
            selectedSeats: remaining,
            isSubmitting: false,
            conflictNotice: e.toString(),
            conflictHapticSeq: state.conflictHapticSeq + 1,
          ),
        );
      }
      return null;
    } on ShowOrSlotNotFoundException catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(
            slotDeleted: true,
            selectedSeats: const <int>{},
            isSubmitting: false,
            conflictNotice: e.toString(),
          ),
        );
      }
      return null;
    } catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isSubmitting: false,
            conflictNotice: 'Could not complete booking: $e',
          ),
        );
      }
      return null;
    }
  }

  @override
  Future<void> close() async {
    await _slotsSub?.cancel();
    return super.close();
  }
}
