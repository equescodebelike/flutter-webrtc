#import "FlutterRTCExternalVideoSource.h"

@implementation FlutterRTCExternalVideoSource {
    RTCPeerConnectionFactory *_factory;
    RTCVideoSource *_videoSource;
    RTCVideoTrack *_videoTrack;
}

@synthesize sourceId = _sourceId;
@synthesize trackId = _trackId;
@synthesize videoSource = _videoSource;
@synthesize videoTrack = _videoTrack;

- (instancetype)initWithFactory:(RTCPeerConnectionFactory *)factory
                       sourceId:(NSInteger)sourceId
                        trackId:(NSString *)trackId {
    if (self = [super init]) {
        _factory = factory;
        _sourceId = sourceId;
        _trackId = trackId;
        
        // Create video source (no capturer needed for external source)
        _videoSource = [factory videoSource];
        
        // Create video track from source
        _videoTrack = [factory videoTrackWithSource:_videoSource trackId:trackId];
        
        NSLog(@"FlutterRTCExternalVideoSource created: sourceId=%ld, trackId=%@", 
              (long)sourceId, trackId);
    }
    return self;
}

- (void)feedFrame:(CVPixelBufferRef)pixelBuffer
         rotation:(RTCVideoRotation)rotation
      timeStampNs:(int64_t)timeStampNs {
    @autoreleasepool {
        RTCCVPixelBuffer *rtcPixelBuffer = [[RTCCVPixelBuffer alloc] 
            initWithPixelBuffer:pixelBuffer];
        
        RTCVideoFrame *videoFrame = [[RTCVideoFrame alloc] 
            initWithBuffer:rtcPixelBuffer
                  rotation:rotation
               timeStampNs:timeStampNs];
        
        // Feed frame to video source
        // capturer can be nil for external sources
        [_videoSource capturer:nil didCaptureVideoFrame:videoFrame];
    }
}

- (void)dispose {
    NSLog(@"Disposing FlutterRTCExternalVideoSource: %ld", (long)_sourceId);
    _videoSource = nil;
    _videoTrack = nil;
    _factory = nil;
}

@end

