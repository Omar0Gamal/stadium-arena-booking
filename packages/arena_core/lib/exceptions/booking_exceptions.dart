class SeatAlreadyBookedException implements Exception {
  const SeatAlreadyBookedException(this.conflictingSeats);

  final List<int> conflictingSeats;

  String get formattedSeats => conflictingSeats.map((s) => '#$s').join(', ');

  @override
  String toString() =>
      'Seat $formattedSeats was already booked by another user.';
}

class ShowOrSlotNotFoundException implements Exception {
  const ShowOrSlotNotFoundException();

  @override
  String toString() => 'This show or time slot is no longer available.';
}

class ImageTooLargeException implements Exception {
  const ImageTooLargeException({
    required this.actualBytes,
    required this.maxBytes,
  });

  final int actualBytes;
  final int maxBytes;

  @override
  String toString() =>
      'Image is too large (${(actualBytes / 1024).toStringAsFixed(0)} KB). '
      'Max allowed is ${(maxBytes / 1024).toStringAsFixed(0)} KB.';
}

class ArenaValidationException implements Exception {
  const ArenaValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}
