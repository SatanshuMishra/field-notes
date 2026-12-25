import 'dart:ui';

const String meadowBackgroundAsset = 'shaders/meadow_background.frag';
const String meadowLightAsset = 'shaders/meadow_light.frag';

class MeadowPrograms {
  const MeadowPrograms._({required this.background, required this.light});

  static Future<MeadowPrograms>? _loading;
  static MeadowPrograms? _loaded;

  final FragmentProgram background;
  final FragmentProgram light;

  static MeadowPrograms? get loaded => _loaded;

  static Future<MeadowPrograms> load() {
    final MeadowPrograms? loaded = _loaded;
    if (loaded != null) {
      return Future<MeadowPrograms>.value(loaded);
    }
    return _loading ??= _compile();
  }

  static Future<MeadowPrograms> _compile() async {
    try {
      final List<FragmentProgram> programs = await Future.wait(
        <Future<FragmentProgram>>[
          FragmentProgram.fromAsset(meadowBackgroundAsset),
          FragmentProgram.fromAsset(meadowLightAsset),
        ],
      );
      return _loaded = MeadowPrograms._(
        background: programs[0],
        light: programs[1],
      );
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }
}
