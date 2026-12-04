/// Typed failures used across layers instead of leaking raw exceptions.
abstract class Failure implements Exception {
  const Failure(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

class InvalidCoordinatesFailure extends Failure {
  const InvalidCoordinatesFailure(super.message);
}

class PermissionFailure extends Failure {
  const PermissionFailure(super.message);
}

class DataUnavailableFailure extends Failure {
  const DataUnavailableFailure(super.message);
}

class CalculationFailure extends Failure {
  const CalculationFailure(super.message);
}

class UnsupportedFormatFailure extends Failure {
  const UnsupportedFormatFailure(super.message);
}
