import 'package:creatorlens/core/utils/bitrate_estimator.dart';
import 'package:creatorlens/core/utils/timecode_formatter.dart';
import 'package:creatorlens/data/db/app_database.dart';
import 'package:creatorlens/data/repositories/session_repository.dart';
import 'package:creatorlens/platform/camera_api.g.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BitrateEstimator & TimecodeFormatter', () {
    test('HEVC recommends lower bitrate than H264 for same resolution', () {
      final h264 = BitrateEstimator.recommendedVideoBitrateBps(
        width: 1920,
        height: 1080,
        fps: 30,
        codec: VideoCodecType.h264,
      );
      final hevc = BitrateEstimator.recommendedVideoBitrateBps(
        width: 1920,
        height: 1080,
        fps: 30,
        codec: VideoCodecType.hevc,
      );
      expect(hevc, lessThan(h264));
      expect(h264, equals(12000000));
    });

    test('estimates remaining recording seconds honoring safety reserve', () {
      // 150 MB reserve + 15 MB usable at 12 Mbps (1.5 MB/s) => 10 seconds
      const available = (150 * 1024 * 1024) + (15 * 1000 * 1000);
      final sec = BitrateEstimator.estimateRemainingSeconds(
        availableBytes: available,
        totalBitrateBps: 12000000,
      );
      expect(sec, equals(10));

      expect(
        BitrateEstimator.estimateRemainingSeconds(
          availableBytes: 100 * 1024 * 1024,
          totalBitrateBps: 12000000,
        ),
        equals(0),
      );
    });

    test('formats durations and remaining minutes cleanly', () {
      expect(
        TimecodeFormatter.formatDuration(const Duration(seconds: 3661)),
        equals('01:01:01'),
      );
      expect(TimecodeFormatter.formatRemainingMinutes(3900), equals('1h 5m'));
      expect(TimecodeFormatter.formatRemainingMinutes(120), equals('2 min'));
    });
  });

  group('SessionRepository', () {
    test('transitions session from recording to finalized with parsed outputs', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = SessionRepository(db);

      final config = RecordingConfig(
        sessionId: 'sess-1',
        cameraId: '0',
        outputMode: RecordingOutputMode.landscapeOnly,
        dualTier: DualRecordingTier.tierA,
        width: 1920,
        height: 1080,
        secondaryWidth: 0,
        secondaryHeight: 0,
        fps: 30,
        codec: VideoCodecType.h264,
        videoBitrateBps: 12000000,
        secondaryVideoBitrateBps: 0,
        audioSampleRate: 48000,
        audioBitrateBps: 192000,
        enableAudio: true,
        saveToGallery: true,
        initialCrop: CropWindowConfig(
          centerX: 0.5,
          centerY: 0.5,
          zoom: 1.0,
          targetAspectRatio: 16 / 9,
        ),
      );

      await repo.markSessionRecording(
        sessionId: 'sess-1',
        deviceModel: 'TestPhone',
        osVersion: 'Android 15',
        config: config,
      );

      var rows = await repo.listSessions();
      expect(rows.length, equals(1));
      expect(rows.first.status, equals('recording'));

      await repo.markSessionFinalized(
        sessionId: 'sess-1',
        outputs: const [
          RecordedOutputItem(
            role: 'single',
            filePath: '/tmp/test.mp4',
            galleryUri: 'content://media/external/video/media/1',
            width: 1920,
            height: 1080,
            durationMs: 5000,
            fileSizeBytes: 7500000,
            codec: 'h264',
          ),
        ],
      );

      rows = await repo.listSessions();
      expect(rows.first.status, equals('finalized'));
      final parsed = SessionRepository.parseOutputs(rows.first.outputsJson);
      expect(parsed.length, equals(1));
      expect(parsed.first.galleryUri, isNotNull);
    });
  });
}
