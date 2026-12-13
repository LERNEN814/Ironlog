// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'heat_levels.dart';
import 'kit_colors_bridge.dart';

/// Active default heat tone (`ember`, `green`, `blue`, `mono`).
String heatTone = 'ember';

const List<String> kHeatTones = <String>['ember', 'green', 'blue', 'mono'];

/// Returns the human-readable Chinese label for a heat tone key.
String localizedHeatToneLabel(String tone) => switch (tone) {
  'green' => '翠绿',
  'blue' => '冰蓝',
  'mono' => '极简',
  _ => '炽橙',
};

/// Subtle fill color for untrained muscles so anatomy boundaries remain clear.
Color idleMuscle(HeatmapKitColors gc) =>
    Color.lerp(gc.bgRaised2, gc.textSecondary, 0.28)!;

const Map<String, List<Color>> kHeatRampsDark = <String, List<Color>>{
  'ember': <Color>[
    Color(0xFF7A4028),
    Color(0xFFB4632C),
    Color(0xFFE38B3A),
    Color(0xFFFFC168),
  ],
  'green': <Color>[
    Color(0xFF1B4B2C),
    Color(0xFF2C7A44),
    Color(0xFF3FA95C),
    Color(0xFF63D67F),
  ],
  'blue': <Color>[
    Color(0xFF1E3A5C),
    Color(0xFF2C5E96),
    Color(0xFF3D86C9),
    Color(0xFF6EB4F0),
  ],
  'mono': <Color>[
    Color(0xFF3A3A3A),
    Color(0xFF5E5E5E),
    Color(0xFF8C8C8C),
    Color(0xFFD8D8D8),
  ],
};

const Map<String, List<Color>> kHeatRampsLight = <String, List<Color>>{
  'ember': <Color>[
    Color(0xFFF3BA8C),
    Color(0xFFEC8D49),
    Color(0xFFD95823),
    Color(0xFF9F2F12),
  ],
  'green': <Color>[
    Color(0xFFBBD9BE),
    Color(0xFF7FB88A),
    Color(0xFF488C58),
    Color(0xFF255E32),
  ],
  'blue': <Color>[
    Color(0xFFBACFE8),
    Color(0xFF7EA5D2),
    Color(0xFF3F74AE),
    Color(0xFF1F4876),
  ],
  'mono': <Color>[
    Color(0xFFCFC8BC),
    Color(0xFF9C958A),
    Color(0xFF6B655C),
    Color(0xFF3A352F),
  ],
};

/// Resolves the 4-step intensity ramp matching canvas luminance and [tone].
List<Color> heatRamp(HeatmapKitColors gc, [String? tone]) {
  final table = gc.bg.computeLuminance() < 0.5
      ? kHeatRampsDark
      : kHeatRampsLight;
  return table[tone ?? heatTone] ?? table['ember']!;
}

/// Maps bucket `0..4` to [idleMuscle] or the selected tone's heat ramp.
Color heatLevelColor(HeatmapKitColors gc, int level, {String? tone}) {
  if (level <= 0) return idleMuscle(gc);
  final ramp = heatRamp(gc, tone);
  return ramp[(level - 1).clamp(0, heatLevels - 1)];
}

/// Maps normalized `0..1` intensity directly to its quantized bucket color.
Color heatColor(HeatmapKitColors gc, double v, {String? tone}) =>
    heatLevelColor(gc, heatLevel(v), tone: tone);
