#import <Foundation/Foundation.h>
#import "FlutterWebRTCPlugin.h"
#import "FlutterRTCExternalVideoSource.h"

@interface RTCMediaStreamTrack (Flutter)
@property(nonatomic, strong, nonnull) id settings;
@end

@interface FlutterWebRTCPlugin (RTCMediaStream)

- (void)getUserMedia:(nonnull NSDictionary*)constraints result:(nonnull FlutterResult)result;

- (void)createLocalMediaStream:(nonnull FlutterResult)result;

- (void)getSources:(nonnull FlutterResult)result;

- (void)mediaStreamTrackCaptureFrame:(nonnull RTCMediaStreamTrack*)track
                              toPath:(nonnull NSString*)path
                              result:(nonnull FlutterResult)result;

- (void)selectAudioInput:(nonnull NSString*)deviceId result:(nullable FlutterResult)result;

- (void)selectAudioOutput:(nonnull NSString*)deviceId result:(nullable FlutterResult)result;

// External video source methods
- (void)createExternalVideoSource:(nonnull NSDictionary*)constraints
                           result:(nonnull FlutterResult)result;

- (void)disposeExternalVideoSource:(nonnull NSDictionary*)arguments
                            result:(nonnull FlutterResult)result;

- (nullable FlutterRTCExternalVideoSource*)getExternalVideoSource:(NSInteger)sourceId;

@end
