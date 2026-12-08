import 'package:arena_core/arena_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

class AddShowState extends Equatable {
  const AddShowState({
    required this.showDate,
    this.imagePreviewBytes,
    this.imageBase64,
    this.slots = const <TimeSlotInput>[],
    this.isProcessingImage = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.createdShowId,
  });

  final Uint8List? imagePreviewBytes;
  final String? imageBase64;
  final DateTime showDate;
  final List<TimeSlotInput> slots;
  final bool isProcessingImage;
  final bool isSubmitting;
  final String? errorMessage;
  final String? createdShowId;

  bool get canAddMoreSlots => slots.length < ArenaConstants.maxTimeSlots;

  AddShowState copyWith({
    Uint8List? imagePreviewBytes,
    String? imageBase64,
    DateTime? showDate,
    List<TimeSlotInput>? slots,
    bool? isProcessingImage,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? createdShowId,
    bool clearCreatedShowId = false,
  }) {
    return AddShowState(
      imagePreviewBytes: imagePreviewBytes ?? this.imagePreviewBytes,
      imageBase64: imageBase64 ?? this.imageBase64,
      showDate: showDate ?? this.showDate,
      slots: slots != null ? List<TimeSlotInput>.unmodifiable(slots) : this.slots,
      isProcessingImage: isProcessingImage ?? this.isProcessingImage,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      createdShowId:
          clearCreatedShowId ? null : (createdShowId ?? this.createdShowId),
    );
  }

  @override
  List<Object?> get props => [
        imagePreviewBytes,
        imageBase64,
        showDate,
        slots,
        isProcessingImage,
        isSubmitting,
        errorMessage,
        createdShowId,
      ];
}

class AddShowCubit extends Cubit<AddShowState> {
  AddShowCubit({
    required ShowRepository showRepository,
    ImagePicker? imagePicker,
    DateTime? initialDate,
  })  : _showRepository = showRepository,
        _imagePicker = imagePicker ?? ImagePicker(),
        super(
          AddShowState(
            showDate: _dateOnly(initialDate ?? DateTime.now()),
          ),
        );

  final ShowRepository _showRepository;
  final ImagePicker _imagePicker;

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  void setShowDate(DateTime date) {
    emit(state.copyWith(showDate: _dateOnly(date), clearError: true));
  }

  Future<void> pickImage(ImageSource source) async {
    emit(state.copyWith(isProcessingImage: true, clearError: true));

    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (picked == null) {
        if (!isClosed) {
          emit(state.copyWith(isProcessingImage: false));
        }
        return;
      }

      final rawBytes = await picked.readAsBytes();
      final encoded = await ImageCodecService.compressAndEncode(rawBytes);
      final decodedPreview = ImageCodecService.decodeCached(encoded);

      if (!isClosed) {
        emit(
          state.copyWith(
            imageBase64: encoded,
            imagePreviewBytes: decodedPreview ?? rawBytes,
            isProcessingImage: false,
            clearError: true,
          ),
        );
      }
    } on PlatformException catch (e) {
      final String message;
      if (e.code == 'camera_access_denied') {
        message = 'Camera permission denied. Enable it in phone settings.';
      } else if (e.code == 'photo_access_denied') {
        message = 'Photo access denied. Enable it in phone settings.';
      } else {
        message = e.message ?? 'Could not access image.';
      }
      if (!isClosed) {
        emit(state.copyWith(isProcessingImage: false, errorMessage: message));
      }
    } catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isProcessingImage: false,
            errorMessage: e.toString(),
          ),
        );
      }
    }
  }

  String? addSlot(TimeSlotInput slot) {
    if (state.slots.length >= ArenaConstants.maxTimeSlots) {
      return 'Maximum ${ArenaConstants.maxTimeSlots} daily time slots allowed.';
    }
    if (state.slots.any((s) => s.time24h == slot.time24h)) {
      return 'Time slot ${slot.time24h} is already added.';
    }
    final nextSlots = [...state.slots, slot]
      ..sort((a, b) => a.time24h.compareTo(b.time24h));
    emit(state.copyWith(slots: nextSlots, clearError: true));
    return null;
  }

  void removeSlotAt(int index) {
    if (index < 0 || index >= state.slots.length) return;
    final nextSlots = [...state.slots]..removeAt(index);
    emit(state.copyWith(slots: nextSlots));
  }

  Future<String?> submitShow({
    required String title,
    required String description,
  }) async {
    if (state.imageBase64 == null || state.imageBase64!.isEmpty) {
      emit(
        state.copyWith(
          errorMessage: 'Please pick an image from gallery or camera.',
        ),
      );
      return null;
    }
    if (state.slots.isEmpty) {
      emit(
        state.copyWith(
          errorMessage: 'Add at least 1 time slot (up to 5).',
        ),
      );
      return null;
    }

    emit(
      state.copyWith(
        isSubmitting: true,
        clearError: true,
        clearCreatedShowId: true,
      ),
    );

    try {
      final showId = await _showRepository.createShow(
        title: title,
        description: description,
        imageBase64: state.imageBase64!,
        showDate: state.showDate,
        slots: state.slots,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            isSubmitting: false,
            createdShowId: showId,
          ),
        );
      }
      return showId;
    } catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isSubmitting: false,
            errorMessage: e.toString(),
          ),
        );
      }
      return null;
    }
  }
}
