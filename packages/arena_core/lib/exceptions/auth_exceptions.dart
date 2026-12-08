class AuthFailureException implements Exception {
  const AuthFailureException({
    required this.code,
    required this.message,
  });

  final String code;
  final String message;

  @override
  String toString() => message;
}
