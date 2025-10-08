import 'media_stream_track_impl.dart';
import 'utils.dart';

/// External video source for feeding custom video frames to WebRTC
/// Useful for AVCaptureMultiCamSession or custom camera implementations
class ExternalVideoSource {
  final int sourceId;
  final String trackId;

  ExternalVideoSource._({
    required this.sourceId,
    required this.trackId,
  });

  /// Create external video source
  /// Returns source that can accept frames from native code
  static Future<ExternalVideoSource> create({
    required String trackId,
  }) async {
    try {
      final result = await WebRTC.invokeMethod('createExternalVideoSource', {
        'trackId': trackId,
      });

      if (result == null) {
        throw Exception('createExternalVideoSource returned null');
      }

      return ExternalVideoSource._(
        sourceId: result['sourceId'] as int,
        trackId: result['trackId'] as String,
      );
    } catch (e) {
      throw Exception('Failed to create external video source: $e');
    }
  }

  /// Dispose external video source
  Future<void> dispose() async {
    try {
      await WebRTC.invokeMethod('disposeExternalVideoSource', {
        'sourceId': sourceId,
      });
    } catch (e) {
      throw Exception('Failed to dispose external video source: $e');
    }
  }
}

/// MediaStreamTrack backed by external video source
/// Frames are fed from native code, not captured by WebRTC
class ExternalVideoTrack extends MediaStreamTrackNative {
  final ExternalVideoSource source;

  ExternalVideoTrack(this.source)
      : super(source.trackId, source.trackId, 'video', true, '');

  @override
  Future<void> dispose() async {
    await source.dispose();
    await super.dispose();
  }
}

