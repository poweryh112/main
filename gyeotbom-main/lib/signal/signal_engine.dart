import 'dart:async';
import 'dart:math' show Point;
import 'dart:ui' show Size;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import 'blink_detector.dart';

/// Owns the front camera stream and converts detected gestures into app signals.
class SignalEngine extends ChangeNotifier {
  CameraController? controller;
  String? error;
  bool starting = false;

  FaceDetector? _detector;
  final BlinkDetector _blink = BlinkDetector();
  Timer? _singleBlinkTimer;
  DateTime? _tiltStartedAt;
  DateTime? _mouthOpenStartedAt;
  DateTime? _smileStartedAt;
  bool _mouthOpenFired = false;
  bool _smileFired = false;
  bool _busy = false;
  bool _paused = false;
  bool _disposed = false;
  int _generation = 0;

  Future<void> start() async {
    if (_disposed || starting || controller?.value.isInitialized == true) {
      return;
    }
    _paused = false;
    starting = true;
    error = null;
    final generation = ++_generation;
    _notify();

    CameraController? newController;
    FaceDetector? newDetector;
    try {
      final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
      if (!isIOS && defaultTargetPlatform != TargetPlatform.android) {
        throw UnsupportedError('얼굴 인식은 Android와 iOS에서만 사용할 수 있어요.');
      }

      final cameras = await availableCameras();
      if (!_isCurrent(generation)) return;
      if (cameras.isEmpty) throw StateError('사용할 수 있는 카메라가 없어요.');

      final camera = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      newController = CameraController(
        camera,
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.nv21,
      );
      await newController.initialize();
      if (!_isCurrent(generation)) return;

      newDetector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true,
          enableContours: true,
          performanceMode: FaceDetectorMode.fast,
        ),
      );
      _detector = newDetector;
      controller = newController;
      await newController.startImageStream(_processFrame);
      if (_isCurrent(generation)) _notify();
    } on CameraException catch (exception) {
      error = switch (exception.code) {
        'CameraAccessDenied' => '카메라 권한이 거부됐어요. 앱 설정에서 카메라를 허용해 주세요.',
        _ => '카메라를 시작하지 못했어요 (${exception.code}).',
      };
    } catch (exception) {
      error = '얼굴 인식을 시작하지 못했어요: $exception';
    } finally {
      if (!_isCurrent(generation)) {
        if (identical(controller, newController)) controller = null;
        if (identical(_detector, newDetector)) _detector = null;
        await _disposeCamera(newController);
        await newDetector?.close();
      } else if (error != null || !identical(controller, newController)) {
        if (identical(controller, newController)) controller = null;
        if (identical(_detector, newDetector)) _detector = null;
        await _disposeCamera(newController);
        await newDetector?.close();
        appState.setFace(false);
      }

      if (generation == _generation) {
        starting = false;
        _notify();
      }
    }
  }

  Future<void> stop({bool pause = false}) async {
    _paused = pause;
    ++_generation;
    starting = false;
    _singleBlinkTimer?.cancel();
    _singleBlinkTimer = null;
    _blink.reset();
    _tiltStartedAt = null;
    _mouthOpenStartedAt = null;
    _smileStartedAt = null;
    _mouthOpenFired = false;
    _smileFired = false;

    final oldController = controller;
    final oldDetector = _detector;
    controller = null;
    _detector = null;
    appState.setFace(false);
    _notify();

    if (oldController != null) await _disposeCamera(oldController);
    await oldDetector?.close();
  }

  /// Captures one still image while temporarily pausing ML Kit's image stream.
  Future<String?> captureEmergencySnapshot() async {
    final activeController = controller;
    if (_disposed ||
        _paused ||
        activeController == null ||
        !activeController.value.isInitialized) {
      return null;
    }
    final wasStreaming = activeController.value.isStreamingImages;
    _paused = true;
    try {
      if (wasStreaming) await activeController.stopImageStream();
      if (_disposed || !identical(controller, activeController)) return null;
      final image = await activeController.takePicture();
      return image.path;
    } catch (exception) {
      debugPrint('응급 사진 촬영 실패: $exception');
      return null;
    } finally {
      if (!_disposed && identical(controller, activeController)) {
        if (wasStreaming && !activeController.value.isStreamingImages) {
          try {
            await activeController.startImageStream(_processFrame);
          } catch (exception) {
            debugPrint('얼굴 인식 스트림 재시작 실패: $exception');
          }
        }
        _paused = false;
      }
    }
  }

  Future<void> _processFrame(CameraImage image) async {
    if (_busy || _paused || _disposed) return;
    _busy = true;
    try {
      final input = _toInputImage(image);
      final detector = _detector;
      if (input == null || detector == null) return;

      final faces = await detector.processImage(input);
      if (_paused || _disposed) return;
      final now = DateTime.now();
      if (faces.isEmpty) {
        if (appState.faceDetected) appState.setFace(false);
        _blink.reset();
        _singleBlinkTimer?.cancel();
        _singleBlinkTimer = null;
        _tiltStartedAt = null;
        _mouthOpenStartedAt = null;
        _smileStartedAt = null;
        _mouthOpenFired = false;
        _smileFired = false;
        return;
      }

      if (!appState.faceDetected) appState.setFace(true);
      final face = faces.first;
      _detectBlink(face, now);
      _detectTilt(face, now);
      _detectMouthOpen(face, now);
      _detectSmile(face, now);
    } catch (exception) {
      debugPrint('카메라 프레임 분석 실패: $exception');
    } finally {
      _busy = false;
    }
  }

  void _detectBlink(Face face, DateTime now) {
    final left = face.leftEyeOpenProbability;
    final right = face.rightEyeOpenProbability;
    if (left == null || right == null) return;

    if (!_blink.addSample((left + right) / 2, now)) return;
    if (appState.phase != Phase.idle) return;

    if (_singleBlinkTimer != null &&
        appState.emergencySignal == SignalType.doubleLongBlink) {
      _singleBlinkTimer!.cancel();
      _singleBlinkTimer = null;
      appState.onEmergencySignal();
      return;
    }

    if (appState.selectSignal != SignalType.longBlink) return;

    if (appState.emergencySignal != SignalType.doubleLongBlink) {
      appState.onSelectSignal(index: appState.highlighted);
      return;
    }

    // Wait briefly to distinguish a single selection blink from an emergency pair.
    final selectedIndex = appState.highlighted;
    _singleBlinkTimer?.cancel();
    _singleBlinkTimer = Timer(const Duration(milliseconds: 1500), () {
      _singleBlinkTimer = null;
      if (!_paused && appState.faceDetected && appState.phase == Phase.idle) {
        appState.onSelectSignal(index: selectedIndex);
      }
    });
  }

  void _detectTilt(Face face, DateTime now) {
    if (appState.cancelSignal != SignalType.headTiltHold) return;
    final angle = face.headEulerAngleZ;
    if (angle != null && angle.abs() >= 20) {
      _tiltStartedAt ??= now;
      if (now.difference(_tiltStartedAt!).inMilliseconds >= 1000) {
        _tiltStartedAt = null;
        appState.onCancelSignal();
      }
    } else {
      _tiltStartedAt = null;
    }
  }

  void _detectMouthOpen(Face face, DateTime now) {
    final isConfigured =
        appState.selectSignal == SignalType.mouthOpenHold ||
        appState.emergencySignal == SignalType.mouthOpenHold ||
        appState.cancelSignal == SignalType.mouthOpenHold;
    if (!isConfigured) {
      _mouthOpenStartedAt = null;
      return;
    }

    final upperInner = face.contours[FaceContourType.upperLipBottom]?.points;
    final lowerInner = face.contours[FaceContourType.lowerLipTop]?.points;
    if (upperInner == null ||
        lowerInner == null ||
        upperInner.isEmpty ||
        lowerInner.isEmpty ||
        face.boundingBox.height <= 0) {
      _mouthOpenStartedAt = null;
      return;
    }

    final upperY = _centerY(upperInner);
    final lowerY = _centerY(lowerInner);
    final opening = (lowerY - upperY) / face.boundingBox.height;
    if (opening < 0.03) {
      _mouthOpenStartedAt = null;
      _mouthOpenFired = false;
      return;
    }
    if (opening < 0.045 || _mouthOpenFired) return;

    _mouthOpenStartedAt ??= now;
    if (now.difference(_mouthOpenStartedAt!).inMilliseconds >= 900) {
      _mouthOpenStartedAt = null;
      _mouthOpenFired = true;
      _fireConfiguredSignal(SignalType.mouthOpenHold);
    }
  }

  void _detectSmile(Face face, DateTime now) {
    final isConfigured =
        appState.selectSignal == SignalType.smileHold ||
        appState.emergencySignal == SignalType.smileHold ||
        appState.cancelSignal == SignalType.smileHold;
    if (!isConfigured) {
      _smileStartedAt = null;
      return;
    }

    final smile = face.smilingProbability;
    if (smile == null || smile < 0.6) {
      _smileStartedAt = null;
      _smileFired = false;
      return;
    }
    if (smile < 0.75 || _smileFired) return;

    _smileStartedAt ??= now;
    if (now.difference(_smileStartedAt!).inMilliseconds >= 700) {
      _smileStartedAt = null;
      _smileFired = true;
      _fireConfiguredSignal(SignalType.smileHold);
    }
  }

  double _centerY(List<Point<int>> points) {
    final center = points.length ~/ 2;
    final start = center == 0 ? 0 : center - 1;
    final end = center + 2 > points.length ? points.length : center + 2;
    final centerPoints = points.sublist(start, end);
    return centerPoints.fold<double>(0, (sum, point) => sum + point.y) /
        centerPoints.length;
  }

  void _fireConfiguredSignal(SignalType signal) {
    if (appState.phase != Phase.idle) return;
    if (appState.selectSignal == signal) {
      appState.onSelectSignal();
    } else if (appState.emergencySignal == signal) {
      appState.onEmergencySignal();
    } else if (appState.cancelSignal == signal) {
      appState.onCancelSignal();
    }
  }

  InputImage? _toInputImage(CameraImage image) {
    final activeController = controller;
    if (activeController == null || image.planes.length != 1) return null;
    final rotation = InputImageRotationValue.fromRawValue(
      activeController.description.sensorOrientation,
    );
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    final expectedFormat = defaultTargetPlatform == TargetPlatform.iOS
        ? InputImageFormat.bgra8888
        : InputImageFormat.nv21;
    if (rotation == null || format != expectedFormat) {
      return null;
    }

    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: expectedFormat,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> _disposeCamera(CameraController? camera) async {
    if (camera == null) return;
    try {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
    } catch (_) {
      // The camera may already be closing after an app lifecycle change.
    }
    await camera.dispose();
  }

  bool _isCurrent(int generation) =>
      !_disposed && !_paused && generation == _generation;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop());
    super.dispose();
  }
}
