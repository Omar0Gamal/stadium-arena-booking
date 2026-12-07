import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SeatBookingController extends ChangeNotifier {
  SeatBookingController({
    required ShowRepository showRepository,
    required BookingRepository bookingRepository,
    required this.showId,
    required String initialSlotId,
  })  : _showRepository = showRepository,
        _bookingRepository = bookingRepository,
        _slotId = initialSlotId {
    _subscribeToSlot(_slotId);
  }

  final ShowRepository _showRepository;
  final BookingRepository _bookingRepository;
  final String showId;

  String _slotId;
  StreamSubscription<TimeSlotModel?>? _slotSub;

  TimeSlotModel? _slot;
  bool _loadingSlot = true;
  bool _slotDeleted = false;
  String? _streamError;

  final Set<int> _selectedSeats = <int>{};
  bool _isSubmitting = false;
  String? _conflictNotice;

  String get slotId => _slotId;
  TimeSlotModel? get slot => _slot;
  bool get loadingSlot => _loadingSlot;
  bool get slotDeleted => _slotDeleted;
  String? get streamError => _streamError;
  Set<int> get selectedSeats => Set<int>.unmodifiable(_selectedSeats);
  List<int> get sortedSelectedSeats => _selectedSeats.toList()..sort();
  bool get isSubmitting => _isSubmitting;
  String? get conflictNotice => _conflictNotice;

  void switchSlot(String newSlotId) {
    if (newSlotId == _slotId) return;
    _slotId = newSlotId;
    _selectedSeats.clear();
    _conflictNotice = null;
    _slotDeleted = false;
    _streamError = null;
    _loadingSlot = true;
    notifyListeners();
    _subscribeToSlot(newSlotId);
  }

  void _subscribeToSlot(String slotId) {
    _slotSub?.cancel();
    _slotSub = _showRepository.watchSlot(showId, slotId).listen(
      (updatedSlot) {
        _loadingSlot = false;
        _streamError = null;

        if (updatedSlot == null) {
          _slot = null;
          _slotDeleted = true;
          _selectedSeats.clear();
          notifyListeners();
          return;
        }

        _slot = updatedSlot;
        _slotDeleted = false;

        final taken = _selectedSeats
            .where((seat) => updatedSlot.isSeatBooked(seat))
            .toList()
          ..sort();

        if (taken.isNotEmpty) {
          _selectedSeats.removeAll(taken);
          final formatted = taken.map((s) => '#$s').join(', ');
          _conflictNotice =
              'Seat $formatted was just booked by someone else.';
          HapticFeedback.heavyImpact();
        }

        notifyListeners();
      },
      onError: (Object err) {
        _loadingSlot = false;
        _streamError = err.toString();
        notifyListeners();
      },
    );
  }

  void dismissConflictNotice() {
    if (_conflictNotice != null) {
      _conflictNotice = null;
      notifyListeners();
    }
  }

  void toggleSeat(int seatNumber) {
    final currentSlot = _slot;
    if (currentSlot == null || currentSlot.isSeatBooked(seatNumber)) {
      return;
    }
    _conflictNotice = null;
    if (_selectedSeats.contains(seatNumber)) {
      _selectedSeats.remove(seatNumber);
    } else {
      _selectedSeats.add(seatNumber);
    }
    notifyListeners();
  }

  Future<BookingEvent?> submitBooking(AppUser customer) async {
    if (_selectedSeats.isEmpty || _isSubmitting) return null;

    _isSubmitting = true;
    _conflictNotice = null;
    notifyListeners();

    try {
      final seatsToBook = sortedSelectedSeats;
      final event = await _bookingRepository.bookSeats(
        showId: showId,
        slotId: _slotId,
        seatNumbers: seatsToBook,
        customer: customer,
      );
      _selectedSeats.clear();
      HapticFeedback.mediumImpact();
      return event;
    } on SeatAlreadyBookedException catch (e) {
      _selectedSeats.removeAll(e.conflictingSeats);
      _conflictNotice = e.toString();
      HapticFeedback.heavyImpact();
      return null;
    } on ShowOrSlotNotFoundException catch (e) {
      _slotDeleted = true;
      _selectedSeats.clear();
      _conflictNotice = e.toString();
      return null;
    } catch (e) {
      _conflictNotice = 'Could not complete booking: $e';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _slotSub?.cancel();
    super.dispose();
  }
}
