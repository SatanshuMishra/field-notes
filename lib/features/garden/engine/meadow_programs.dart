import 'dart:ui';

const String meadowSkyAsset = 'shaders/meadow_sky.frag';
const String meadowLandAsset = 'shaders/meadow_land.frag';
const String meadowFallsAsset = 'shaders/meadow_falls.frag';
const String meadowLightAsset = 'shaders/meadow_light.frag';
const String meadowReflectionAsset = 'shaders/meadow_reflection.frag';
const String meadowCloudsAsset = 'shaders/meadow_clouds.frag';
const String meadowRaysAsset = 'shaders/meadow_rays.frag';

const int meadowSkyVectors = 94;
const int meadowLandVectors = 103;
const int meadowFallsVectors = 54;
const int meadowLightVectors = 12;
const int meadowReflectionVectors = 54;
const int meadowCloudsVectors = 9;
const int meadowRaysVectors = 4;

class MeadowProgram {
  const MeadowProgram(this._make, {required this.vectors});

  final FragmentShader Function() _make;
  final int vectors;

  int get values => vectors * 4;

  FragmentShader zeroedShader() {
    final FragmentShader shader = _make();
    for (int i = 0; i < values; i++) {
      shader.setFloat(i, 0);
    }
    return shader;
  }
}

class MeadowPrograms {
  const MeadowPrograms({
    required this.sky,
    required this.land,
    required this.falls,
    required this.light,
    required this.reflection,
    required this.clouds,
    required this.rays,
  });

  static Future<MeadowPrograms>? _loading;
  static MeadowPrograms? _loaded;

  final MeadowProgram sky;
  final MeadowProgram land;
  final MeadowProgram falls;
  final MeadowProgram light;
  final MeadowProgram reflection;
  final MeadowProgram clouds;
  final MeadowProgram rays;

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
        FragmentProgram clouds,
        FragmentProgram rays,
      ] = await Future.wait(<Future<FragmentProgram>>[
        FragmentProgram.fromAsset(meadowSkyAsset),
        FragmentProgram.fromAsset(meadowLandAsset),
        FragmentProgram.fromAsset(meadowFallsAsset),
        FragmentProgram.fromAsset(meadowLightAsset),
        FragmentProgram.fromAsset(meadowReflectionAsset),
        FragmentProgram.fromAsset(meadowCloudsAsset),
        FragmentProgram.fromAsset(meadowRaysAsset),
      ]);
      return _loaded = MeadowPrograms(
        sky: MeadowProgram(sky.fragmentShader, vectors: meadowSkyVectors),
        land: MeadowProgram(land.fragmentShader, vectors: meadowLandVectors),
        falls: MeadowProgram(falls.fragmentShader, vectors: meadowFallsVectors),
        light: MeadowProgram(light.fragmentShader, vectors: meadowLightVectors),
        reflection: MeadowProgram(
          reflection.fragmentShader,
          vectors: meadowReflectionVectors,
        ),
        clouds: MeadowProgram(
          clouds.fragmentShader,
          vectors: meadowCloudsVectors,
        ),
        rays: MeadowProgram(rays.fragmentShader, vectors: meadowRaysVectors),
      );
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }
}
