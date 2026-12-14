/// Translates raw technical platform errors into clear, beginner-friendly messages
/// without altering underlying native logs or error diagnostics.
abstract final class UserFacingMessages {
  static String friendlyError(String raw) {
    final lower = raw.toLowerCase();

    if (lower.contains('permission') && lower.contains('camera')) {
      return 'CreatorLENS needs camera access to record videos. Please enable camera permission in your phone settings.';
    }
    if (lower.contains('permission') && lower.contains('mic')) {
      return 'CreatorLENS needs microphone access to record audio. Please enable microphone permission in your phone settings.';
    }
    if (lower.contains('storage') || lower.contains('space')) {
      return 'Your phone is running out of storage. Free up some space before recording.';
    }
    if (lower.contains('session configuration') ||
        lower.contains('failed to render frames') ||
        lower.contains('camera2') ||
        lower.contains('egl') ||
        lower.contains('disconnect')) {
      return 'Unable to start the camera. Please close other camera apps and try again.';
    }
    if (lower.contains('encoder') ||
        lower.contains('mediacodec') ||
        lower.contains('unsupported')) {
      return 'This video quality is not supported by your phone. Please select another option.';
    }
    if (lower.contains('thermal') || lower.contains('temperature')) {
      return 'Your phone is getting warm. Recording was protected to keep your video safe.';
    }
    if (lower.contains('post export') ||
        lower.contains('transformer') ||
        lower.contains('export cancelled')) {
      return 'Unable to finish saving your second video format. Your main video was saved.';
    }
    if (lower.contains('nosuchmethoderror') ||
        lower.contains('fragmentedmp4muxer') ||
        lower.contains('muxer') ||
        lower.contains('platformexception') ||
        lower.contains('illegalstateexception') ||
        lower.contains('recording already in progress') ||
        lower.contains('startrecording') ||
        lower.contains('java.lang.') ||
        raw.contains('\n')) {
      return 'Unable to start recording. Please try again.';
    }
    return raw;
  }
}
