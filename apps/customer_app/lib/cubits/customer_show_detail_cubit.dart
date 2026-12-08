import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CustomerShowDetailState extends Equatable {
  const CustomerShowDetailState({
    this.show,
    this.isLoadingShow = true,
    this.slots = const OrderedCollection<TimeSlotModel>(),
    this.isLoadingSlots = true,
    this.errorMessage,
  });

  final ShowModel? show;
  final bool isLoadingShow;
  final OrderedCollection<TimeSlotModel> slots;
  final bool isLoadingSlots;
  final String? errorMessage;

  CustomerShowDetailState copyWith({
    ShowModel? show,
    bool clearShow = false,
    bool? isLoadingShow,
    OrderedCollection<TimeSlotModel>? slots,
    bool? isLoadingSlots,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CustomerShowDetailState(
      show: clearShow ? null : (show ?? this.show),
      isLoadingShow: isLoadingShow ?? this.isLoadingShow,
      slots: slots ?? this.slots,
      isLoadingSlots: isLoadingSlots ?? this.isLoadingSlots,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        show,
        isLoadingShow,
        slots,
        isLoadingSlots,
        errorMessage,
      ];
}

class CustomerShowDetailCubit extends Cubit<CustomerShowDetailState> {
  CustomerShowDetailCubit({
    required ShowRepository showRepository,
    required this.showId,
  })  : _showRepository = showRepository,
        super(const CustomerShowDetailState()) {
    _showSub = _showRepository.watchShow(showId).listen(
      (show) {
        if (isClosed) return;
        emit(
          state.copyWith(
            show: show,
            clearShow: show == null,
            isLoadingShow: false,
            clearError: true,
          ),
        );
      },
      onError: (Object error) {
        if (isClosed) return;
        emit(
          state.copyWith(
            isLoadingShow: false,
            errorMessage: error.toString(),
          ),
        );
      },
    );

    _slotsSub = _showRepository
        .watchSlots(
          showId,
          onInitialEmpty: () {
            if (isClosed) return;
            emit(state.copyWith(isLoadingSlots: false));
          },
        )
        .listen(
          (deltas) {
            if (isClosed) return;
            final nextSlots = applyDocumentDeltas(state.slots, deltas);
            emit(
              state.copyWith(
                slots: nextSlots,
                isLoadingSlots: false,
                clearError: true,
              ),
            );
          },
          onError: (Object error) {
            if (isClosed) return;
            emit(
              state.copyWith(
                isLoadingSlots: false,
                errorMessage: error.toString(),
              ),
            );
          },
        );
  }

  final ShowRepository _showRepository;
  final String showId;

  StreamSubscription<ShowModel?>? _showSub;
  StreamSubscription<List<DocumentDelta<TimeSlotModel>>>? _slotsSub;

  @override
  Future<void> close() async {
    await _showSub?.cancel();
    await _slotsSub?.cancel();
    return super.close();
  }
}
