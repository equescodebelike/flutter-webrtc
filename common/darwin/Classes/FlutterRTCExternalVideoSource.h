#import <Foundation/Foundation.h>
#import <WebRTC/WebRTC.h>

NS_ASSUME_NONNULL_BEGIN

/**
 * External video source for feeding custom video frames to WebRTC
 * Useful for AVCaptureMultiCamSession or custom camera implementations
 */
@interface FlutterRTCExternalVideoSource : NSObject

@property(nonatomic, strong, readonly) RTCVideoSource *videoSource;
@property(nonatomic, strong, readonly) RTCVideoTrack *videoTrack;
@property(nonatomic, readonly) NSInteger sourceId;
@property(nonatomic, copy, readonly) NSString *trackId;

- (instancetype)initWithFactory:(RTCPeerConnectionFactory *)factory
                       sourceId:(NSInteger)sourceId
                        trackId:(NSString *)trackId;

/**
 * Feed a video frame to the video source
 * @param pixelBuffer The CVPixelBuffer containing the frame data
 * @param rotation The rotation of the frame
 * @param timeStampNs The timestamp of the frame in nanoseconds
 */
- (void)feedFrame:(CVPixelBufferRef)pixelBuffer
         rotation:(RTCVideoRotation)rotation
      timeStampNs:(int64_t)timeStampNs;

/**
 * Dispose the external video source and cleanup resources
 */
- (void)dispose;

@end

NS_ASSUME_NONNULL_END

