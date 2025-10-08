# External Video Source Implementation Summary

## Overview

This implementation adds support for external video sources to flutter-webrtc, enabling custom video frames from sources like AVCaptureMultiCamSession to be fed directly into WebRTC peer connections without using RTCCameraVideoCapturer.

## Implementation Date

October 8, 2025

## Branch

`feature/external-video-source`

## Files Created

### iOS Native (Objective-C)

1. **`common/darwin/Classes/FlutterRTCExternalVideoSource.h`**
   - Interface definition for external video source
   - Properties: `videoSource`, `videoTrack`, `sourceId`, `trackId`
   - Methods: `initWithFactory:sourceId:trackId:`, `feedFrame:rotation:timeStampNs:`, `dispose`

2. **`common/darwin/Classes/FlutterRTCExternalVideoSource.m`**
   - Creates `RTCVideoSource` without a capturer
   - Creates `RTCVideoTrack` from the video source
   - `feedFrame` method converts CVPixelBuffer to RTCVideoFrame and feeds to source
   - Uses pattern: `[videoSource capturer:nil didCaptureVideoFrame:videoFrame]`

### Dart API

3. **`lib/src/native/external_video_source.dart`**
   - `ExternalVideoSource` class for creating and managing external sources
   - `ExternalVideoTrack` class extending `MediaStreamTrackNative`
   - Provides clean Dart API for native integration

## Files Modified

### iOS Native

1. **`common/darwin/Classes/FlutterRTCMediaStream.h`**
   - Added import for `FlutterRTCExternalVideoSource.h`
   - Added method declarations for create, dispose, and get external video sources

2. **`common/darwin/Classes/FlutterRTCMediaStream.m`**
   - Implemented `createExternalVideoSource:result:`
   - Implemented `disposeExternalVideoSource:result:`
   - Implemented `getExternalVideoSource:`
   - Stores external sources in plugin's `externalVideoSources` dictionary
   - Stores tracks in `localTracks` for peer connection integration

3. **`ios/Classes/FlutterWebRTCPlugin.h`**
   - Added import for `FlutterRTCExternalVideoSource.h`
   - Added property: `externalVideoSources` dictionary

4. **`ios/Classes/FlutterWebRTCPlugin.m`**
   - Initialized `externalVideoSources` dictionary in constructor
   - Registered method channel handlers for `createExternalVideoSource`
   - Registered method channel handlers for `disposeExternalVideoSource`

### Dart

5. **`lib/flutter_webrtc.dart`**
   - Added export for `external_video_source.dart`

## API Usage

### Dart Usage

```dart
import 'package:flutter_webrtc/flutter_webrtc.dart';

// Create external video source
final source = await ExternalVideoSource.create(
  trackId: 'my-custom-camera-track',
);

// Create track
final track = ExternalVideoTrack(source);

// Add to peer connection
await peerConnection.addTrack(track, stream);

// Later: cleanup
await track.dispose();
```

### Native iOS Bridge (in your app)

```swift
import FlutterWebRTC

// Get the external source from flutter-webrtc plugin
let plugin = FlutterWebRTCPlugin.sharedSingleton()
guard let source = plugin.getExternalVideoSource(sourceId) else { return }

// Feed frames to WebRTC
func captureOutput(_ pixelBuffer: CVPixelBuffer) {
    let timeStampNs = Int64(Date().timeIntervalSince1970 * 1_000_000_000)
    source.feedFrame(pixelBuffer, rotation: ._0, timeStampNs: timeStampNs)
}
```

## Integration with Dual Camera

This implementation enables the integration pattern described in `FLUTTER_WEBRTC_FORK_PLAN.md`:

1. **DualCameraManager** captures frames from both cameras
2. **External Video Sources** are created via Flutter API
3. **Native Bridge** links camera frame callbacks to feed frames to WebRTC
4. **Peer Connection** transmits both video streams

## Key Design Decisions

### 1. No Capturer Pattern

The implementation follows the pattern seen in `FlutterRPScreenRecorder.m` where frames are fed to an `RTCVideoSource` without an associated capturer:

```objc
[videoSource capturer:nil didCaptureVideoFrame:videoFrame];
```

### 2. LocalTracks Storage

External video tracks are stored in the plugin's `localTracks` dictionary (same as getUserMedia tracks), enabling them to be:
- Retrieved by track ID
- Added to peer connections
- Managed consistently with other tracks

### 3. Static Source ID Generation

Source IDs are generated using a static counter in the native implementation, ensuring uniqueness without coordination with the Dart layer.

### 4. Separate Source and Track Objects

The Dart API separates `ExternalVideoSource` (manages native resource) from `ExternalVideoTrack` (extends MediaStreamTrack), following the existing pattern in flutter-webrtc.

## Memory Management

- External sources are stored in a dictionary with numeric keys
- Dispose removes sources from both `externalVideoSources` and `localTracks`
- Native objects are properly released in the `dispose` method

## Testing Recommendations

1. **Basic Creation/Disposal**
   - Create external video source
   - Verify source ID and track ID are returned
   - Dispose and verify cleanup

2. **Frame Feeding**
   - Feed frames from native code
   - Verify frames appear in WebRTC transmission
   - Check frame rate and quality

3. **Peer Connection Integration**
   - Add external tracks to peer connection
   - Verify SDP includes the tracks
   - Verify remote peer receives video

4. **Memory Leaks**
   - Create and dispose multiple times
   - Use Xcode Instruments to check for leaks
   - Verify reference counts

5. **Dual Camera Use Case**
   - Create two external sources
   - Feed frames from both cameras simultaneously
   - Verify both streams transmit correctly

## Next Steps for Yuni Rides Integration

1. Update `pubspec.yaml` to use this fork via path dependency
2. Implement native bridge in `DualCameraPlugin.swift`
3. Link camera frame callbacks to `feedFrame` method
4. Update `WebRTCService` to use `ExternalVideoSource.create()`
5. Test end-to-end dual camera transmission

## Compatibility

- iOS: Fully implemented
- macOS: Should work (uses common/darwin code)
- Android/Windows/Linux: Not implemented (native-only feature)
- Web: Not applicable

## Breaking Changes

None. This is an additive API that doesn't modify existing functionality.

## Version

Implemented on flutter-webrtc v1.2.0 base

