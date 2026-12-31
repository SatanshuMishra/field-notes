import 'dart:ui';

const String meadowSkyAsset = 'shaders/meadow_sky.frag';
const String meadowLandAsset = 'shaders/meadow_land.frag';
const String meadowFallsAsset = 'shaders/meadow_falls.frag';
const String meadowLightAsset = 'shaders/meadow_light.frag';
const String meadowReflectionAsset = 'shaders/meadow_reflection.frag';

class MeadowPrograms {
  const MeadowPrograms._({
    required this.sky,
    required this.land,
    required this.falls,
    required this.light,
    required this.reflection,
  });

  static Future<MeadowPrograms>? _loading;
  static MeadowPrograms? _loaded;

  final FragmentProgram sky;
  final FragmentProgram land;
  final FragmentProgram falls;
  final FragmentProgram light;
  final FragmentProgram reflection;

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
      final [
        FragmentProgram sky,
        FragmentProgram land,
        FragmentProgram falls,
        FragmentProgram light,
        FragmentProgram reflection,
      ] = await Future.wait(<Future<FragmentProgram>>[
        FragmentProgram.fromAsset(meadowSkyAsset),
        FragmentProgram.fromAsset(meadowLandAsset),
        FragmentProgram.fromAsset(meadowFallsAsset),
        FragmentProgram.fromAsset(meadowLightAsset),
        FragmentProgram.fromAsset(meadowReflectionAsset),
      ]);
      return _loaded = MeadowPrograms._(
        sky: sky,
        land: land,
        falls: falls,
        light: light,
        reflection: reflection,
      );
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }
}
