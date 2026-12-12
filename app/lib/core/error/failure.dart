class Failure {
  const Failure({
    required this.message,
    this.code,
    this.fieldErrors = const {},
  });

  final String message;
  final String? code;
  final Map<String, String> fieldErrors;
}
