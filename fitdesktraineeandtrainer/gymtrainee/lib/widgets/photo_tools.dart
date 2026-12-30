import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gymtrainee/theme/app_palette.dart';
import 'package:gymtrainee/widgets/api_client.dart';
import 'package:image/image.dart' as img;

const maxPhotoBytes = 6 * 1024 * 1024;

/// A JPEG below [limit]. Photos that already fit are returned untouched.
/// Null when the file is not a picture this phone can read.
Future<Uint8List?> preparePhoto(Uint8List bytes, {int limit = maxPhotoBytes}) async {
  final isJpeg = bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8;
  if (isJpeg && bytes.length < limit) return bytes;
  return compute(_shrink, (bytes, limit));
}

Uint8List? _shrink((Uint8List, int) job) {
  final (bytes, limit) = job;
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {}
  if (decoded == null) return null;
  final upright = img.bakeOrientation(decoded);
  for (var side = 2048; side >= 256; side = side * 3 ~/ 4) {
    final longest = upright.width > upright.height ? upright.width : upright.height;
    final sized = longest <= side
        ? upright
        : img.copyResize(upright,
            width: upright.width >= upright.height ? side : null,
            height: upright.width >= upright.height ? null : side);
    final out = img.encodeJpg(sized, quality: 82);
    if (out.length < limit) return out;
  }
  return null;
}

/// Shows a private photo. It is loaded with the member's token and kept in
/// memory only, never on disk or in the gallery.
class PrivatePhoto extends StatefulWidget {
  final String url;
  final BoxFit fit;
  final int? cacheWidth;
  const PrivatePhoto(this.url, {super.key, this.fit = BoxFit.cover, this.cacheWidth});

  /// The token must never be sent to another server.
  static bool isOwnServer(String url) {
    final u = Uri.tryParse(url), own = Uri.parse(Api.host);
    return u != null && u.scheme == own.scheme && u.host == own.host && u.port == own.port;
  }

  @override
  State<PrivatePhoto> createState() => _PrivatePhotoState();
}

class _PrivatePhotoState extends State<PrivatePhoto> {
  late final Future<Map<String, String>> _headers = Api.authHeaders();

  static Widget get _broken => ColoredBox(
    color: AppPalette.surface,
    child: Center(
        child: Icon(Icons.broken_image_outlined, color: AppPalette.textSecondary, size: 30)),
  );
  static Widget get _loading => ColoredBox(
    color: AppPalette.surface,
    child: Center(
        child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.secondary))),
  );

  @override
  Widget build(BuildContext context) {
    if (!PrivatePhoto.isOwnServer(widget.url)) return _broken;
    return FutureBuilder(
      future: _headers,
      builder: (_, snap) => !snap.hasData
          ? _loading
          : Image.network(
              widget.url,
              headers: {'Authorization': snap.data!['Authorization'] ?? '', 'Accept': 'image/*'},
              fit: widget.fit,
              cacheWidth: widget.cacheWidth,
              gaplessPlayback: true,
              loadingBuilder: (_, child, progress) => progress == null ? child : _loading,
              errorBuilder: (_, _, _) => _broken,
            ),
    );
  }
}
