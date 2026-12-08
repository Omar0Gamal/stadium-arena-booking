import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class VendorShowDetailState extends Equatable {
  const VendorShowDetailState({
    this.show,
    this.isLoadingShow = true,
    this.slots = const OrderedCollection<TimeSlotModel>(),
    this.isLoadingSlots = true,
    this.selectedSlotId,
    this.errorMessage,
  });

  final ShowModel? show;
  final bool isLoadingShow;
  final OrderedCollection<TimeSlotModel> slots;
  final bool isLoadingSlots;
  final String? selectedSlotId;
  final String? errorMessage;

  String? get effectiveSlotId {
    if (selectedSlotId != null && slots.containsId(selectedSlotId!)) {
      return selectedSlotId;
    }
    if (slots.isNotEmpty) {
      return slots.orderedIds.first;
    }
    return null;
  }

  TimeSlotModel? get activeSlot {
    final id = effectiveSlotId;
    if (id == null) return null;
    return slots[id];
  }

  VendorShowDetailState copyWith({
    ShowModel? show,
    bool clearShow = false,
    bool? isLoadingShow,
    OrderedCollection<TimeSlotModel>? slots,
    bool? isLoadingSlots,
    String? selectedSlotId,
    String? errorMessage,
    bool clearError = false,
  }) {
    return VendorShowDetailState(
      show: clearShow ? null : (show ?? this.show),
      isLoadingShow: isLoadingShow ?? this.isLoadingShow,
      slots: slots ?? this.slots,
      isLoadingSlots: isLoadingSlots ?? this.isLoadingSlots,
      selectedSlotId: selectedSlotId ?? this.selectedSlotId,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        show,
        isLoadingShow,
        slots,
        isLoadingSlots,
        selectedSlotId,
        errorMessage,
      ];
}

class VendorShowDetailCubit extends Cubit<VendorShowDetailState> {
  VendorShowDetailCubit({
    required ShowRepository showRepository,
    required this.showId,
    String? initialSlotId,
  })  : _showRepository = showRepository,
        super(VendorShowDetailState(selectedSlotId: initialSlotId)) {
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

  void selectSlot(String slotId) {
    if (slotId == state.effectiveSlotId) return;
    emit(state.copyWith(selectedSlotId: slotId));
  }

  @override
  Future<void> close() async {
    await _showSub?.cancel();
    await _slotsSub?.cancel();
    return super.close();
  }
}
