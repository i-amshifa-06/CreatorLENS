/// Typed error hierarchy shared across Dart UI and native Pigeon bridges.
sealed class AppError implements Exception {
  const AppError(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

final class PermissionAppError extends AppError {
  const PermissionAppError(super.message, {this.permanentlyDenied = false, super.cause});
  final bool permanentlyDenied;
}

final class CameraUnavailableError extends AppError {
  const CameraUnavailableError(super.message, {super.cause});
}

final class UnsupportedCapabilityError extends AppError {
  const UnsupportedCapabilityError(super.message, {super.cause});
}

final class StorageAppError extends AppError {
  const StorageAppError(super.message, {super.cause});
}
