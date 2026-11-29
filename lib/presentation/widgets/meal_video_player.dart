import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// Embedded YouTube player for the video link that TheMealDB gives a recipe.
///
/// Keep every use of the player package in this file, so a change in the
/// package only needs a change here.
class MealVideoPlayer extends StatefulWidget {
  final String videoId;

  const MealVideoPlayer({super.key, required this.videoId});

  /// Returns the video id of a YouTube link, or null when there is no
  /// usable link.
  static String? idFromUrl(String? url) {
    final link = url?.trim();
    if (link == null || link.isEmpty) return null;

    return YoutubePlayerController.convertUrlToId(link);
  }

  @override
  State<MealVideoPlayer> createState() => _MealVideoPlayerState();
}

class _MealVideoPlayerState extends State<MealVideoPlayer> {
  late final YoutubePlayerController _controller =
      YoutubePlayerController.fromVideoId(
    videoId: widget.videoId,
    autoPlay: false,
    params: const YoutubePlayerParams(showFullscreenButton: true),
  );

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: YoutubePlayer(
        controller: _controller,
        aspectRatio: 16 / 9,
      ),
    );
  }
}
