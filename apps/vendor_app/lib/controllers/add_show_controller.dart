import 'package:arena_core/arena_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

class AddShowController extends ChangeNotifier {
  AddShowController({
    required ShowRepository showRepository,
    ImagePicker? imagePicker,
  })  : _showRepository = showRepository,
        _imagePicker = imagePicker ?? ImagePicker();

  final ShowRepository _showRepository;
  final ImagePicker _imagePicker;

  Uint8List? _imagePreviewBytes;
  String? _imageBase64;
  DateTime _showDate = DateTime.now();
  final List<TimeSlotInput> _slots = <TimeSlotInput>[];
  bool _isProcessingImage = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  Uint8List? get imagePreviewBytes => _imagePreviewBytes;
  String? get imageBase64 => _imageBase64;
  DateTime get showDate => _showDate;
  List<TimeSlotInput> get slots => List<TimeSlotInput>.unmodifiable(_slots);
  bool get isProcessingImage => _isProcessingImage;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  bool get canAddMoreSlots => _slots.length < ArenaConstants.maxTimeSlots;

  void setShowDate(DateTime date) {
    _showDate = DateTime(date.year, date.month, date.day);
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> pickImage(ImageSource source) async {
    _errorMessage = null;
    _isProcessingImage = true;
    notifyListeners();

    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (picked == null) {
        _isProcessingImage = false;
        notifyListeners();
        return;
      }

      final rawBytes = await picked.readAsBytes();
      final encoded = await ImageCodecService.compressAndEncode(rawBytes);
      final decodedPreview = ImageCodecService.decodeCached(encoded);

      _imageBase64 = encoded;
      _imagePreviewBytes = decodedPreview ?? rawBytes;
    } on PlatformException catch (e) {
      if (e.code == 'camera_access_denied') {
        _errorMessage = 'Camera permission denied. Enable it in phone settings.';
      } else if (e.code == 'photo_access_denied') {
        _errorMessage = 'Photo access denied. Enable it in phone settings.';
      } else {
        _errorMessage = e.message ?? 'Could not access image.';
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isProcessingImage = false;
      notifyListeners();
    }
  }

  String? addSlot(TimeSlotInput slot) {
    _errorMessage = null;
    if (_slots.length >= ArenaConstants.maxTimeSlots) {
      return 'Maximum ${ArenaConstants.maxTimeSlots} daily time slots allowed.';
    }
    if (_slots.any((s) => s.time24h == slot.time24h)) {
      return 'Time slot ${slot.time24h} is already added.';
    }
    _slots.add(slot);
    _slots.sort((a, b) => a.time24h.compareTo(b.time24h));
    notifyListeners();
    return null;
  }

  void removeSlotAt(int index) {
    if (index < 0 || index >= _slots.length) return;
    _slots.removeAt(index);
    notifyListeners();
  }

  Future<String?> submitShow({
    required String title,
    required String description,
  }) async {
    _errorMessage = null;

    if (_imageBase64 == null || _imageBase64!.isEmpty) {
      _errorMessage = 'Please pick an image from gallery or camera.';
      notifyListeners();
      return null;
    }
    if (_slots.isEmpty) {
      _errorMessage = 'Add at least 1 time slot (up to 5).';
      notifyListeners();
      return null;
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      return await _showRepository.createShow(
        title: title,
        description: description,
        imageBase64: _imageBase64!,
        showDate: _showDate,
        slots: _slots,
      );
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}
