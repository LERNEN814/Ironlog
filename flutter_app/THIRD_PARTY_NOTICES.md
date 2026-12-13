# Third-Party Notices

IronLog incorporates the following third-party resources and open-source components:

1. **Exercise Media Assets**
   - Source attribution: `© Gym visual - https://gymvisual.com/`
   - Exercise dataset metadata catalog derived from `hasaneyldrm/exercises-dataset` (commit `7455efae41b330c265e7cd4b78dfa848e7ce5ebd`).

2. **GymMane UI Kit (Anatomical Heatmap Vectors, Edge Shader, and Motion Patterns)**
   - Upstream project: `https://github.com/InlitX/GymMane` (`gymmane-reuse-pack`, commit `9972a79`)
   - License: GNU General Public License v3.0 (GPL-3.0)
   - Components adapted in IronLog:
     - `lib/features/heatmap/presentation/gymmane/` (`body_svg.dart`, `body_svg_female.dart`, `body_art.dart`, `heat_levels.dart`, `heat_norm.dart`, `heat_palette.dart`, `body_map.dart`, `calendar_heatmap.dart`, `svg_path.dart`)
     - `assets/shaders/edge_fade.frag`
     - `lib/core/ui/glass/glass_recede.dart`, `edge_blur.dart`, `glass_sheet.dart`, `glass_nav_bar.dart`
     - `lib/core/ui/motion/entrance.dart`, `rolling_text.dart`, `rest_glow.dart`
