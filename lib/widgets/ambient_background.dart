import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Real footage behind the player. While the video is off or still loading, its
/// first frame is shown as a photo, so the video starts without a jump.
class AmbientBackground extends StatefulWidget {
  /// Backsound id to the video and photo in assets/videos. Others use [defaultScene].
  static const scenes = {
    'rain': 'lake_rain_video',
    'ocean': 'beach_video',
    'birds': 'forest_stream_video',
    'wind': 'misty_forest_video',
    'night': 'full_moon_video',
    'fireplace': 'bonfire_video',
    'river': 'river_video',
    'waterfall': 'waterfall_video',
    'tent': 'forest_rain_video',
    'pond': 'night_lake_video',
    'noise': 'mist_video',
  };
  static const defaultScene = 'sea_of_clouds_video';

  final String? backsoundId;
  final bool isPlaying;
  final bool showVideo;

  const AmbientBackground({super.key, required this.backsoundId, required this.isPlaying, required this.showVideo});

  @override
  State<AmbientBackground> createState() => _AmbientBackgroundState();
}

class _AmbientBackgroundState extends State<AmbientBackground> {
  VideoPlayerController? _video;
  String? _wantedVideo;

  String get _sceneName => AmbientBackground.scenes[widget.backsoundId] ?? AmbientBackground.defaultScene;

  @override
  void initState() {
    super.initState();
    _update();
  }

  @override
  void didUpdateWidget(covariant AmbientBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update();
  }

  void _update() {
    final wanted = widget.showVideo ? _sceneName : null;
    if (wanted != _wantedVideo) {
      _wantedVideo = wanted;
      _video?.dispose();
      _video = null;
      if (wanted != null) _load(wanted);
    }
    final video = _video;
    if (video != null && video.value.isPlaying != widget.isPlaying) {
      widget.isPlaying ? video.play() : video.pause();
    }
  }

  Future<void> _load(String name) async {
    final controller = VideoPlayerController.asset(
      'assets/videos/$name.mp4',
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
    } catch (e) {
      debugPrint('Background video unavailable: $e');
      await controller.dispose();
      return;
    }
    if (!mounted || _wantedVideo != name) {
      await controller.dispose();
      return;
    }
    // Some phones only fail once playback starts: go back to the photo then.
    controller.addListener(() {
      if (!controller.value.hasError || _video != controller) return;
      debugPrint('Background video failed: ${controller.value.errorDescription}');
      setState(() => _video = null);
      controller.dispose();
    });
    setState(() {
      _video = controller;
      _update();
    });
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (video != null)
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox.fromSize(size: video.value.size, child: VideoPlayer(video)),
              )
            else
              Image.asset('assets/videos/$_sceneName.jpg', fit: BoxFit.cover, gaplessPlayback: true),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x73000000), Color(0x1A000000), Color(0x4D000000), Color(0xB3000000)],
                  stops: [0, 0.25, 0.7, 1],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
