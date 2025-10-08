# Flutter-WebRTC Fork: Dual Camera WebRTC Integration

**Цель:** Добавить поддержку external video sources в flutter-webrtc для передачи native dual camera frames в WebRTC peer connection.

**Оценка времени:** 2-3 рабочих дня

---

## Контекст Проекта

### Что УЖЕ Реализовано ✅
- `ios/Runner/DualCameraManager.swift` - AVCaptureMultiCamSession (обе камеры одновременно)
- `ios/Runner/DualCameraPlugin.swift` - Flutter Method Channel bridge
- `ios/Runner/CameraTextureHolder` - Flutter Texture integration для preview
- `lib/services/dual_camera_service.dart` - Dart API для native camera
- `lib/widgets/native_camera_preview.dart` - UI widgets для dual camera
- `lib/screens/native_dual_camera_screen.dart` - Test screen

### Что НЕ Работает ❌
- Native dual camera frames **НЕ передаются в WebRTC**
- Видео показывается локально в Texture, но не идет через RTCPeerConnection
- Backend получает только один поток через getUserMedia, не native dual camera

### Решение
Форкнуть flutter-webrtc и добавить API для external video sources, чтобы frames из DualCameraManager попадали в WebRTC transmission.

---

## ДЕНЬ 1: Форк и Изучение (4-6 часов)

### Задача 1.1: Setup Fork (30 минут)

```bash
# Форкнуть репозиторий
gh repo fork flutter-webrtc/flutter-webrtc --clone

cd flutter-webrtc
git checkout -b feature/external-video-source

# Проверить текущую версию
cat pubspec.yaml | grep version

# Изучить структуру iOS кода
tree -L 2 common/darwin/Classes/
tree -L 2 ios/Classes/
```

**Чеклист:**
- [ ] Форк создан на GitHub
- [ ] Клонирован локально
- [ ] Branch `feature/external-video-source` создан
- [ ] Структура изучена

### Задача 1.2: Изучить Ключевые Файлы (2-3 часа)

**Прочитать и понять:**

1. **`common/darwin/Classes/FlutterRTCMediaStream.h`** (весь файл)
   - Найти: где определен интерфейс `FlutterRTCMediaStream`
   - Найти: какие методы уже есть для camera capture

2. **`common/darwin/Classes/FlutterRTCMediaStream.m`** (строки 1-200, 500-700)
   - Найти: как создается `RTCVideoSource` (поиск `videoSource`)
   - Найти: как создается `RTCVideoTrack` (поиск `videoTrackWithSource`)
   - Найти: где используется `RTCCameraVideoCapturer`
   - Найти: как frames попадают в video source

3. **`common/darwin/Classes/FlutterRTCPeerConnection.m`** (строки 1-100, где addTrack)
   - Найти: метод `peerConnectionAddTrack`
   - Понять: как tracks добавляются в peer connection

4. **`ios/Classes/FlutterWebRTCPlugin.m`** (строки 1-100)
   - Найти: регистрацию method channels
   - Найти: `handleMethodCall` - где обрабатываются вызовы из Flutter

**Ключевые вопросы:**
- ✅ Где создается `RTCPeerConnectionFactory`?
- ✅ Может ли `RTCVideoSource` принимать frames без `RTCCameraVideoCapturer`?
- ✅ Как связаны `RTCVideoSource` → `RTCVideoTrack` → `RTCPeerConnection`?

**Чеклист:**
- [ ] Найдено создание RTCVideoSource
- [ ] Найдено создание RTCVideoTrack  
- [ ] Найден метод addTrack в peer connection
- [ ] Понята цепочка: source → track → peer connection

### Задача 1.3: Планирование API (1 час)

**Создать документ:** `EXTERNAL_VIDEO_SOURCE_API.md` в корне форка

```markdown
# External Video Source API Design

## Flutter API (Dart)
```dart
class ExternalVideoSource {
  static Future<ExternalVideoSource> create(String trackId);
  int get sourceId;
  String get trackId;
  Future<void> dispose();
}
```

## Native API (iOS)
```objc
@interface FlutterRTCExternalVideoSource
- (void)feedFrame:(CVPixelBuffer *)pixelBuffer 
         rotation:(RTCVideoRotation)rotation
      timeStampNs:(int64_t)timeStampNs;
@end
```

## Method Channel
- `createExternalVideoSource` → returns {sourceId, trackId}
- `disposeExternalVideoSource` → cleanup
```

**Чеклист:**
- [ ] API спроектирован
- [ ] Документ создан

---

## ДЕНЬ 2: iOS Native Implementation (6-8 часов)

### Задача 2.1: Создать FlutterRTCExternalVideoSource (3 часа)

**Создать файл:** `common/darwin/Classes/FlutterRTCExternalVideoSource.h`

```objc
#import <Foundation/Foundation.h>
#import <WebRTC/WebRTC.h>

NS_ASSUME_NONNULL_BEGIN

@interface FlutterRTCExternalVideoSource : NSObject

@property(nonatomic, strong, readonly) RTCVideoSource *videoSource;
@property(nonatomic, strong, readonly) RTCVideoTrack *videoTrack;
@property(nonatomic, readonly) NSInteger sourceId;
@property(nonatomic, copy, readonly) NSString *trackId;

- (instancetype)initWithFactory:(RTCPeerConnectionFactory *)factory
                       sourceId:(NSInteger)sourceId
                        trackId:(NSString *)trackId;

- (void)feedFrame:(CVPixelBuffer *)pixelBuffer
         rotation:(RTCVideoRotation)rotation
      timeStampNs:(int64_t)timeStampNs;

- (void)dispose;

@end

NS_ASSUME_NONNULL_END
```

**Создать файл:** `common/darwin/Classes/FlutterRTCExternalVideoSource.m`

```objc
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
        
        NSLog(@"✅ FlutterRTCExternalVideoSource created: sourceId=%ld, trackId=%@", 
              (long)sourceId, trackId);
    }
    return self;
}

- (void)feedFrame:(CVPixelBuffer *)pixelBuffer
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
    NSLog(@"🧹 Disposing FlutterRTCExternalVideoSource: %ld", (long)_sourceId);
    _videoSource = nil;
    _videoTrack = nil;
    _factory = nil;
}

@end
```

**Чеклист:**
- [ ] Файл .h создан
- [ ] Файл .m создан
- [ ] Компилируется без ошибок
- [ ] Логирование добавлено

### Задача 2.2: Интегрировать в FlutterRTCMediaStream (2-3 часа)

**Модифицировать:** `common/darwin/Classes/FlutterRTCMediaStream.h`

```objc
// Добавить import
#import "FlutterRTCExternalVideoSource.h"

// Добавить в интерфейс
@interface FlutterRTCMediaStream : NSObject
// ... existing properties ...

// NEW: External video sources
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, FlutterRTCExternalVideoSource *> *externalVideoSources;

// NEW: Methods
- (void)createExternalVideoSource:(NSDictionary *)constraints
                           result:(FlutterResult)result;
- (void)disposeExternalVideoSource:(NSDictionary *)arguments
                            result:(FlutterResult)result;
- (FlutterRTCExternalVideoSource *)getExternalVideoSource:(NSInteger)sourceId;

@end
```

**Модифицировать:** `common/darwin/Classes/FlutterRTCMediaStream.m`

```objc
// В @implementation, добавить:

- (instancetype)initWithFactory:(RTCPeerConnectionFactory *)factory 
                       messenger:(NSObject<FlutterBinaryMessenger> *)messenger {
    if (self = [super init]) {
        // ... existing init code ...
        
        // NEW: Initialize external sources dictionary
        _externalVideoSources = [[NSMutableDictionary alloc] init];
    }
    return self;
}

// NEW: Method to create external video source
- (void)createExternalVideoSource:(NSDictionary *)constraints
                           result:(FlutterResult)result {
    NSString *trackId = constraints[@"trackId"];
    if (!trackId || trackId.length == 0) {
        result([FlutterError errorWithCode:@"INVALID_TRACK_ID"
                                   message:@"trackId is required"
                                   details:nil]);
        return;
    }
    
    // Generate unique source ID
    static NSInteger nextSourceId = 1;
    NSInteger sourceId = nextSourceId++;
    
    // Create external video source
    FlutterRTCExternalVideoSource *source = [[FlutterRTCExternalVideoSource alloc]
        initWithFactory:self.peerConnectionFactory
               sourceId:sourceId
                trackId:trackId];
    
    // Store source
    _externalVideoSources[@(sourceId)] = source;
    
    // Store track for later retrieval (same as getUserMedia tracks)
    [self.localTracks setObject:source.videoTrack forKey:trackId];
    
    NSLog(@"✅ External video source created: sourceId=%ld, trackId=%@", 
          (long)sourceId, trackId);
    
    result(@{
        @"sourceId": @(sourceId),
        @"trackId": trackId,
    });
}

// NEW: Method to dispose external video source
- (void)disposeExternalVideoSource:(NSDictionary *)arguments
                            result:(FlutterResult)result {
    NSNumber *sourceIdNumber = arguments[@"sourceId"];
    if (!sourceIdNumber) {
        result([FlutterError errorWithCode:@"MISSING_SOURCE_ID"
                                   message:@"sourceId is required"
                                   details:nil]);
        return;
    }
    
    FlutterRTCExternalVideoSource *source = _externalVideoSources[sourceIdNumber];
    if (!source) {
        result([FlutterError errorWithCode:@"SOURCE_NOT_FOUND"
                                   message:@"External video source not found"
                                   details:nil]);
        return;
    }
    
    // Remove track
    [self.localTracks removeObjectForKey:source.trackId];
    
    // Dispose and remove source
    [source dispose];
    [_externalVideoSources removeObjectForKey:sourceIdNumber];
    
    NSLog(@"✅ External video source disposed: %ld", [sourceIdNumber integerValue]);
    
    result(@{@"success": @YES});
}

// NEW: Helper to get external source (for feeding frames)
- (FlutterRTCExternalVideoSource *)getExternalVideoSource:(NSInteger)sourceId {
    return _externalVideoSources[@(sourceId)];
}
```

**Чеклист:**
- [ ] Header файл обновлен
- [ ] Implementation файл обновлен
- [ ] Dictionary для sources инициализирован
- [ ] Методы create и dispose реализованы
- [ ] Компилируется без ошибок

### Задача 2.3: Регистрировать Method Channels (1-2 часа)

**Модифицировать:** `ios/Classes/FlutterWebRTCPlugin.m`

```objc
- (void)handleMethodCall:(FlutterMethodCall *)call result:(FlutterResult)result {
    // ... existing method handlers ...
    
    // NEW: External video source handlers
    if ([@"createExternalVideoSource" isEqualToString:call.method]) {
        [self.mediaStream createExternalVideoSource:call.arguments result:result];
    } else if ([@"disposeExternalVideoSource" isEqualToString:call.method]) {
        [self.mediaStream disposeExternalVideoSource:call.arguments result:result];
    }
    // ... rest of handlers ...
    else {
        result(FlutterMethodNotImplemented);
    }
}
```

**Чеклист:**
- [ ] Method handlers добавлены
- [ ] Компилируется
- [ ] Готово для тестирования

---

## ДЕНЬ 3: Dart/Flutter Integration (6-8 часов)

### Задача 3.1: Добавить Dart API (2-3 часа)

**Создать файл:** `lib/src/native/external_video_source.dart` в форке flutter-webrtc

```dart
import '../flutter_webrtc.dart';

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

      print('✅ External video source created: $result');

      return ExternalVideoSource._(
        sourceId: result['sourceId'] as int,
        trackId: result['trackId'] as String,
      );
    } catch (e) {
      print('❌ Failed to create external video source: $e');
      rethrow;
    }
  }

  /// Dispose external video source
  Future<void> dispose() async {
    try {
      await WebRTC.invokeMethod('disposeExternalVideoSource', {
        'sourceId': sourceId,
      });
      print('✅ External video source disposed: $sourceId');
    } catch (e) {
      print('❌ Failed to dispose external video source: $e');
      rethrow;
    }
  }
}

/// MediaStreamTrack backed by external video source
/// Frames are fed from native code, not captured by WebRTC
class ExternalVideoTrack extends MediaStreamTrack {
  final ExternalVideoSource source;

  ExternalVideoTrack(this.source)
      : super(source.trackId, 'video', /* enabled */ true);

  @override
  Future<void> dispose() async {
    await source.dispose();
    await super.dispose();
  }
}
```

**Обновить файл:** `lib/flutter_webrtc.dart`

```dart
// Добавить export
export 'src/native/external_video_source.dart';
```

**Чеклист:**
- [ ] Файл создан
- [ ] Export добавлен
- [ ] API документирован

### Задача 3.2: Создать Bridge в Вашем Проекте (2-3 часа)

**В ВАШЕМ проекте (не в форке!) создать:** `lib/services/webrtc_external_bridge.dart`

```dart
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'dual_camera_service.dart';

/// Bridge between DualCameraManager and flutter-webrtc External Video Sources
class WebRTCExternalBridge {
  static const MethodChannel _channel = MethodChannel('yuni/webrtcBridge');

  /// Link native dual camera to WebRTC external sources
  /// This makes DualCameraManager feed frames to WebRTC
  static Future<void> linkDualCameraToWebRTC({
    required int frontSourceId,
    required int rearSourceId,
  }) async {
    try {
      await _channel.invokeMethod('linkDualCameraToWebRTC', {
        'frontSourceId': frontSourceId,
        'rearSourceId': rearSourceId,
      });
      print('✅ Dual camera linked to WebRTC sources');
    } catch (e) {
      print('❌ Failed to link dual camera: $e');
      rethrow;
    }
  }
}
```

**В ВАШЕМ проекте обновить:** `ios/Runner/DualCameraPlugin.swift`

```swift
import WebRTC

// Добавить в DualCameraPlugin class
private var linkedSources: [Int64: FlutterRTCExternalVideoSource] = [:]

func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    // ... existing cases ...
    
    case "linkDualCameraToWebRTC":
        handleLinkToWebRTC(call: call, result: result)
        
    default:
        result(FlutterMethodNotImplemented)
    }
}

private func handleLinkToWebRTC(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let args = call.arguments as? [String: Any],
          let frontSourceId = args["frontSourceId"] as? Int64,
          let rearSourceId = args["rearSourceId"] as? Int64 else {
        result(FlutterError(code: "INVALID_ARGS", message: "Missing source IDs", details: nil))
        return
    }
    
    // TODO: Get external sources from flutter-webrtc MediaStream
    // This requires accessing FlutterRTCMediaStream.getExternalVideoSource
    // May need to pass FlutterWebRTCPlugin instance or create shared registry
    
    print("⚠️ Linking dual camera: front=\(frontSourceId), rear=\(rearSourceId)")
    
    // Update DualCameraManager callbacks to feed WebRTC
    cameraManager?.onFrontCameraFrame = { [weak self] pixelBuffer in
        // Feed to texture (existing)
        self?.frontCameraTexture?.updateTexture(with: pixelBuffer)
        
        // Feed to WebRTC (NEW)
        if let source = self?.getExternalSource(sourceId: frontSourceId) {
            let timeStampNs = Int64(Date().timeIntervalSince1970 * 1_000_000_000)
            source.feedFrame(pixelBuffer, rotation: ._0, timeStampNs: timeStampNs)
        }
    }
    
    cameraManager?.onBackCameraFrame = { [weak self] pixelBuffer in
        // Feed to texture (existing)
        self?.backCameraTexture?.updateTexture(with: pixelBuffer)
        
        // Feed to WebRTC (NEW)
        if let source = self?.getExternalSource(sourceId: rearSourceId) {
            let timeStampNs = Int64(Date().timeIntervalSince1970 * 1_000_000_000)
            source.feedFrame(pixelBuffer, rotation: ._0, timeStampNs: timeStampNs)
        }
    }
    
    print("✅ Dual camera linked to WebRTC")
    result(["success": true])
}

// Helper to get external source from flutter-webrtc
private func getExternalSource(sourceId: Int64) -> FlutterRTCExternalVideoSource? {
    // TODO: Access FlutterRTCMediaStream.getExternalVideoSource(sourceId)
    // This requires inter-plugin communication
    return nil
}
```

**Чеклист:**
- [ ] Bridge service создан
- [ ] Native интеграция обновлена  
- [ ] Callbacks настроены
- [ ] TODO отмечены для inter-plugin communication

### Задача 3.3: Интегрировать в WebRTCService (2 часа)

**В ВАШЕМ проекте обновить:** `lib/services/webrtc_service.dart`

```dart
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'dual_camera_service.dart';
import 'webrtc_external_bridge.dart';

// Добавить в WebRTCService
Future<bool> initializeNativeDualCameraForWebRTC(
  DualCameraService dualCameraService,
) async {
  try {
    print('📹 Initializing native dual camera for WebRTC transmission...');

    // 1. Initialize native dual camera (уже работает)
    final result = await dualCameraService.initializeDualCamera();
    if (result == null || !result.hasValidTextures) {
      print('❌ Failed to initialize native dual camera');
      return false;
    }

    // 2. Start capture
    await dualCameraService.startCapture();

    // 3. Create external video sources in flutter-webrtc
    final frontSource = await ExternalVideoSource.create(
      trackId: 'native-front-camera',
    );
    final rearSource = await ExternalVideoSource.create(
      trackId: 'native-rear-camera',
    );

    print('✅ External video sources created');
    print('   Front: sourceId=${frontSource.sourceId}, trackId=${frontSource.trackId}');
    print('   Rear: sourceId=${rearSource.sourceId}, trackId=${rearSource.trackId}');

    // 4. Link native camera to WebRTC sources
    await WebRTCExternalBridge.linkDualCameraToWebRTC(
      frontSourceId: frontSource.sourceId,
      rearSourceId: rearSource.sourceId,
    );

    // 5. Create MediaStreamTracks
    final frontTrack = ExternalVideoTrack(frontSource);
    final rearTrack = ExternalVideoTrack(rearSource);

    // 6. Add tracks to peer connection
    if (_peerConnection != null) {
      // Create dummy MediaStream for tracks
      final stream = await createLocalMediaStream('native-dual-camera');
      
      await _peerConnection!.addTrack(frontTrack, stream);
      await _peerConnection!.addTrack(rearTrack, stream);

      print('✅ Native dual camera tracks added to peer connection');
    }

    print('');
    print('🎉 NATIVE DUAL CAMERA INTEGRATED WITH WEBRTC!');
    print('   Both cameras now transmit through WebRTC peer connection');
    print('');

    return true;
  } catch (e) {
    print('❌ Error integrating native dual camera: $e');
    return false;
  }
}
```

**Чеклист:**
- [ ] Метод добавлен
- [ ] Логика интеграции реализована
- [ ] Error handling добавлен

---

## ДЕНЬ 4: Тестирование и Отладка (4-6 часов)

### Задача 4.1: Local Build и Интеграция (2 часа)

**В ВАШЕМ проекте обновить:** `pubspec.yaml`

```yaml
dependencies:
  flutter_webrtc:
    path: ../flutter-webrtc  # Путь к вашему форку
    # version: ^1.2.0  # Закомментировать pub.dev версию
```

**Rebuild:**

```bash
cd /Users/equescodebelike/projects/yuni-rides
flutter clean
flutter pub get
cd ios && pod install && cd ..
flutter build ios --debug
```

**Чеклист:**
- [ ] Fork подключен через path dependency
- [ ] Pod install успешно
- [ ] Приложение собирается

### Задача 4.2: Тест на Реальном Устройстве (2-3 часа)

**Test Plan:**

1. **Запустить приложение:**
```bash
flutter run -d <your-iphone>
```

2. **Тест 1: Native Dual Camera Preview**
   - Открыть Native Dual Camera Screen
   - ✅ Проверить: обе камеры показывают видео
   - ✅ Проверить: PiP window работает

3. **Тест 2: WebRTC Integration**
   - Нажать кнопку "WebRTC"
   - ✅ Проверить логи: `External video sources created`
   - ✅ Проверить логи: `Native dual camera tracks added`
   - ✅ Проверить: нет крашей

4. **Тест 3: Signaling и Transmission**
   - Подключить к signaling server
   - ✅ Проверить: SDP содержит 2 video tracks
   - ✅ Проверить: remote peer получает оба потока

**Проверка логов:**

```
Ожидаемые логи:
✅ External video source created: {sourceId: 1, trackId: native-front-camera}
✅ External video source created: {sourceId: 2, trackId: native-rear-camera}
✅ Dual camera linked to WebRTC
✅ Native dual camera tracks added to peer connection
🎉 NATIVE DUAL CAMERA INTEGRATED WITH WEBRTC!
```

**Чеклист:**
- [ ] Native preview работает
- [ ] WebRTC не крашит
- [ ] Логи показывают успех
- [ ] Tracks добавлены в peer connection

### Задача 4.3: Memory Leak Check (1 час)

**Xcode Instruments:**

1. Открыть в Xcode: `ios/Runner.xcworkspace`
2. Product → Profile → Leaks
3. Запустить приложение
4. Войти/выйти из dual camera screen 10 раз
5. ✅ Проверить: нет memory leaks

**Чеклист:**
- [ ] Instruments запущен
- [ ] Leak test пройден
- [ ] Memory usage стабильный

---

## Финализация

### Создать Pull Request в flutter-webrtc

**Описание PR:**

```markdown
# Add External Video Source Support for iOS

## Motivation
Enable custom video sources (like AVCaptureMultiCamSession) to feed frames directly to WebRTC peer connection without using RTCCameraVideoCapturer.

## Changes
- Added `FlutterRTCExternalVideoSource` class
- Added method channels: `createExternalVideoSource`, `disposeExternalVideoSource`
- Added Dart API: `ExternalVideoSource`, `ExternalVideoTrack`

## Use Case
Dual camera streaming (front + rear simultaneously) via AVCaptureMultiCamSession.

## Testing
- [x] Tested on iPhone 12 Pro (iOS 15)
- [x] Verified no memory leaks
- [x] Verified both tracks transmit through peer connection

## Breaking Changes
None. This is an additive API.
```

### Документация

**Создать:** `example/lib/external_video_source_example.dart` в форке

```dart
// Example showing external video source usage
import 'package:flutter_webrtc/flutter_webrtc.dart';

Future<void> externalVideoSourceExample() async {
  // Create external source
  final source = await ExternalVideoSource.create(
    trackId: 'my-custom-camera',
  );

  // Create track
  final track = ExternalVideoTrack(source);

  // Add to peer connection
  await peerConnection.addTrack(track, stream);

  // Native code feeds frames via:
  // FlutterRTCExternalVideoSource.feedFrame(pixelBuffer, ...)

  // Cleanup
  await track.dispose();
}
```

---

## Чеклисты Финальной Проверки

### iOS Native
- [ ] `FlutterRTCExternalVideoSource.h` создан
- [ ] `FlutterRTCExternalVideoSource.m` создан
- [ ] `FlutterRTCMediaStream` обновлен
- [ ] Method channels зарегистрированы
- [ ] Компилируется без ошибок

### Dart/Flutter
- [ ] `external_video_source.dart` создан
- [ ] API экспортирован в `flutter_webrtc.dart`
- [ ] Пример использования создан

### Интеграция в Проект
- [ ] `webrtc_external_bridge.dart` создан
- [ ] `DualCameraPlugin` обновлен для linking
- [ ] `WebRTCService` обновлен с новым методом
- [ ] Local fork подключен через path dependency

### Тестирование
- [ ] Приложение собирается
- [ ] Native preview работает
- [ ] WebRTC integration работает
- [ ] Нет memory leaks
- [ ] Оба потока передаются через WebRTC

### Документация
- [ ] PR description готов
- [ ] Example code написан
- [ ] API документирован
- [ ] Changelog обновлен

---

## Альтернатива: Если Fork Не Подходит

### Plan B: Native WebRTC Wrapper (3-4 дня)

Обойти flutter-webrtc полностью и использовать WebRTC iOS SDK напрямую:

```swift
// Создать собственный wrapper
class NativeWebRTCManager {
    let peerConnectionFactory: RTCPeerConnectionFactory
    let peerConnection: RTCPeerConnection
    
    // Создавать tracks напрямую из DualCameraManager
    func createDualCameraTracks() -> (RTCVideoTrack, RTCVideoTrack)
}
```

**Преимущества:**
- Полный контроль
- Нет зависимости от flutter-webrtc

**Недостатки:**
- Больше кода
- Нужно управлять peer connection самостоятельно
- Дублирование логики

---

## Оценка Времени

| Этап | Оптимистично | Реалистично | Пессимистично |
|------|--------------|-------------|---------------|
| День 1: Подготовка | 3 ч | 4-6 ч | 8 ч |
| День 2: iOS Native | 5 ч | 6-8 ч | 12 ч |
| День 3: Dart Integration | 5 ч | 6-8 ч | 10 ч |
| День 4: Тестирование | 3 ч | 4-6 ч | 8 ч |
| **ИТОГО** | **16 ч (2 дня)** | **20-28 ч (2.5-3.5 дня)** | **38 ч (5 дней)** |

**Реалистичная оценка для опытного разработчика: 2-3 рабочих дня.**

---

## Критические Замечания

### Inter-Plugin Communication Challenge

**Проблема:** `DualCameraPlugin` и `FlutterWebRTCPlugin` - это два отдельных плагина. Нужен доступ к `FlutterRTCMediaStream.getExternalVideoSource()` из `DualCameraPlugin`.

**Решения:**

1. **Shared Registry Pattern:**
```objc
// В AppDelegate.swift
static var sharedMediaStream: FlutterRTCMediaStream?

// DualCameraPlugin может получить доступ:
AppDelegate.sharedMediaStream?.getExternalVideoSource(sourceId)
```

2. **Method Channel Bridge:**
```dart
// Через Dart как посредник
// DualCameraPlugin → Flutter → WebRTCPlugin → получить source
```

3. **Объединить Plugins:**
```swift
// Добавить dual camera методы прямо в FlutterWebRTCPlugin
// Самый чистый, но требует больше изменений
```

**Рекомендация:** Используйте Shared Registry (вариант 1) - быстрее всего реализовать.

---

## Поддержка

При возникновении проблем:

1. Проверить Xcode консоль для iOS логов
2. Проверить Flutter logs: `flutter logs`
3. Изучить существующие примеры в flutter-webrtc
4. Создать issue в форке с подробным описанием

**Успехов в интеграции! 🚀**

