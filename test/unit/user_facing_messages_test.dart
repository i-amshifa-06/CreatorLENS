import 'package:flutter_test/flutter_test.dart';
import 'package:creatorlens/core/utils/user_facing_messages.dart';

void main() {
  group('UserFacingMessages.friendlyError', () {
    test('hides NoSuchMethodError and FragmentedMp4Muxer stacktraces behind friendly message', () {
      const raw =
          'PlatformException(error, java.lang.NoSuchMethodError: '
          'No direct method <init>(Ljava/io/FileOutputStream;)V in class '
          'Landroidx/media3/muxer/FragmentedMp4Muxer\$Builder;, null, '
          'java.lang.NoSuchMethodError\n\tat MuxerSink.kt:25)';
      expect(
        UserFacingMessages.friendlyError(raw),
        equals('Unable to start recording. Please try again.'),
      );
    });

    test('preserves specific guidance for storage, permissions, encoders, and thermal', () {
      expect(
        UserFacingMessages.friendlyError('Insufficient storage space'),
        contains('running out of storage'),
      );
      expect(
        UserFacingMessages.friendlyError('Camera permission denied'),
        contains('camera access'),
      );
      expect(
        UserFacingMessages.friendlyError('Unsupported MediaCodec profile'),
        contains('video quality is not supported'),
      );
      expect(
        UserFacingMessages.friendlyError('Thermal serious warning'),
        contains('getting warm'),
      );
    });
  });
}
