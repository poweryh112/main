import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../signal/signal_engine.dart';

class CameraBox extends StatelessWidget {
  const CameraBox({
    super.key,
    required this.engine,
    required this.faceDetected,
    required this.showPreview,
    required this.onTogglePreview,
  });

  final SignalEngine engine;
  final bool faceDetected;
  final bool showPreview;
  final VoidCallback onTogglePreview;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final controller = engine.controller;
        final ready = controller?.value.isInitialized == true;
        final rawAspectRatio = controller?.value.aspectRatio ?? 1.0;
        final isPortrait = MediaQuery.orientationOf(context) == Orientation.portrait;
        final previewAspectRatio = isPortrait
            ? 1 / rawAspectRatio
            : rawAspectRatio;

        if (!showPreview) {
          return _HiddenCameraStatus(
            detected: faceDetected,
            cameraReady: ready,
            error: engine.error,
            onShowPreview: onTogglePreview,
          );
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 240,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: Colors.black,
                  child: ready
                      ? LayoutBuilder(
                          builder: (context, constraints) {
                            final boxWidth = constraints.maxWidth;
                            final boxHeight = constraints.maxHeight;
                            final boxRatio = boxWidth / boxHeight;
                            final sourceWidth = boxRatio > previewAspectRatio
                                ? boxWidth
                                : boxHeight * previewAspectRatio;
                            final sourceHeight = sourceWidth / previewAspectRatio;
                            return ClipRect(
                              child: FittedBox(
                                fit: BoxFit.cover,
                                clipBehavior: Clip.hardEdge,
                                child: SizedBox(
                                  width: sourceWidth,
                                  height: sourceHeight,
                                  child: CameraPreview(controller!),
                                ),
                              ),
                            );
                          },
                        )
                      : Center(
                          child: engine.error == null
                              ? const CircularProgressIndicator()
                              : Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.camera_alt,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        engine.error!,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: engine.start,
                                        child: const Text('다시 시도'),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: IconButton.filledTonal(
                    tooltip: '얼굴 미리보기 숨기기',
                    onPressed: onTogglePreview,
                    icon: const Icon(Icons.visibility_off),
                  ),
                ),
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: _FaceStatus(
                    detected: faceDetected,
                    cameraReady: ready,
                    hasError: engine.error != null,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HiddenCameraStatus extends StatelessWidget {
  const _HiddenCameraStatus({
    required this.detected,
    required this.cameraReady,
    required this.error,
    required this.onShowPreview,
  });

  final bool detected;
  final bool cameraReady;
  final String? error;
  final VoidCallback onShowPreview;

  @override
  Widget build(BuildContext context) {
    final status = error != null
        ? '카메라 확인 필요'
        : detected
            ? '얼굴 감지 중'
            : cameraReady
                ? '얼굴을 찾는 중'
                : '카메라 연결 중';
    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: error == null ? kMint : kRedSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            error == null ? Icons.face_retouching_natural : Icons.warning_amber,
            color: error == null ? kGreen : kRed,
            size: 30,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status,
                  style: const TextStyle(
                    color: kInk,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  error ?? '미리보기 숨김 · 감지는 계속됩니다',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: kMuted, fontSize: 13),
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            tooltip: '얼굴 미리보기 보기',
            onPressed: onShowPreview,
            icon: const Icon(Icons.visibility),
          ),
        ],
      ),
    );
  }
}

class _FaceStatus extends StatelessWidget {
  const _FaceStatus({
    required this.detected,
    required this.cameraReady,
    required this.hasError,
  });

  final bool detected;
  final bool cameraReady;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: detected ? kGreen : (hasError ? kRed : kMuted),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        detected
            ? '얼굴 인식 중'
            : hasError
                ? '카메라 오류'
                : cameraReady
                    ? '얼굴을 찾는 중'
                    : '카메라 연결 중',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
