import 'package:material_ui/material_ui.dart';

import '../services/image_codec_service.dart';

class ShowImageView extends StatefulWidget {
  const ShowImageView({
    super.key,
    required this.imageBase64,
    this.showId,
    this.cachedImageLookup,
    this.imageLoader,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  final String imageBase64;
  final String? showId;
  final String? Function(String showId)? cachedImageLookup;
  final Future<String?> Function(String showId)? imageLoader;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  @override
  State<ShowImageView> createState() => _ShowImageViewState();
}

class _ShowImageViewState extends State<ShowImageView> {
  String? _loadedBase64;
  String? _requestedShowId;

  @override
  void initState() {
    super.initState();
    _syncImage();
  }

  @override
  void didUpdateWidget(covariant ShowImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showId != widget.showId ||
        oldWidget.imageBase64 != widget.imageBase64) {
      _syncImage();
    }
  }

  void _syncImage() {
    if (widget.imageBase64.isNotEmpty) {
      _loadedBase64 = widget.imageBase64;
      _requestedShowId = widget.showId;
      return;
    }

    final showId = widget.showId;
    if (showId == null || showId.isEmpty) {
      _loadedBase64 = null;
      _requestedShowId = null;
      return;
    }

    final cached = widget.cachedImageLookup?.call(showId);
    if (cached != null && cached.isNotEmpty) {
      _loadedBase64 = cached;
      _requestedShowId = showId;
      return;
    }

    if (_requestedShowId == showId) return;
    _requestedShowId = showId;
    _loadedBase64 = null;

    final loader = widget.imageLoader;
    if (loader == null) return;

    loader(showId).then((fetched) {
      if (!mounted || widget.showId != showId) return;
      if (fetched != null && fetched.isNotEmpty && fetched != _loadedBase64) {
        setState(() => _loadedBase64 = fetched);
      }
    }).catchError((Object _) {
      // Fall back to placeholder if image fetch fails.
    });
  }

  @override
  Widget build(BuildContext context) {
    final effectiveBase64 = widget.imageBase64.isNotEmpty
        ? widget.imageBase64
        : (_loadedBase64 ?? '');
    final bytes = ImageCodecService.decodeCached(effectiveBase64);

    final Widget content = bytes != null
        ? Image.memory(
            bytes,
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _Placeholder(
              width: widget.width,
              height: widget.height,
            ),
          )
        : _Placeholder(width: widget.width, height: widget.height);

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: content,
      );
    }
    return content;
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFE5E7EB),
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_outlined,
        size: 36,
        color: Color(0xFF9CA3AF),
      ),
    );
  }
}
