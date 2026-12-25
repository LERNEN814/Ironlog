# Third-Party Notices

IronLog incorporates the following third-party resources and open-source components:

1. **3D Exercise Library, Android OpenGL ES Player & Gym Equipment**
   - **TalktoFit 3D Exercises** (`https://github.com/cihataykas/talktofit-3d-exercises`): MIT License — `Copyright (c) 2026 Mustafa Cihat Aykaş`. Used for the native OpenGL ES 3 Android player (`android/app/src/main/kotlin/app/talktofit/exerciseplayer/`), 680 3D motion clips, and male/female body models.
   - **gym3d** (`https://github.com/devteamdrew/gym3d`): MIT License — `Copyright (c) 2026 devteamdrew`. Used for 3D gym machines and benches (`equipment/gym-*`).
   - Legacy ID alias metadata preserves compatibility with historical workout logs originally mapped from `hasaneyldrm/exercises-dataset`.

2. **GymMane UI Kit (Anatomical Heatmap Vectors, Edge Shader, and Motion Patterns)**
   - Upstream project: `https://github.com/InlitX/GymMane` (`gymmane-reuse-pack`, commit `9972a79`)
   - License: GNU General Public License v3.0 (GPL-3.0)
   - Components adapted in IronLog:
     - `lib/features/heatmap/presentation/gymmane/` (`body_svg.dart`, `body_svg_female.dart`, `body_art.dart`, `heat_levels.dart`, `heat_norm.dart`, `heat_palette.dart`, `body_map.dart`, `calendar_heatmap.dart`, `svg_path.dart`)
     - `assets/shaders/edge_fade.frag`
     - `lib/core/ui/glass/glass_recede.dart`, `edge_blur.dart`, `glass_sheet.dart`, `glass_nav_bar.dart`
     - `lib/core/ui/motion/entrance.dart`, `rolling_text.dart`, `rest_glow.dart`

3. **Neon Motion UI (Asymmetric Spring Physics, Concentric Segmented Pill, Zero-Blur Fake Bloom & Haptic Waveforms)**
   - Upstream project: `https://github.com/LERNEN814/neon-motion-ui` (adapted from `https://github.com/palincat/gama`)
   - License: MIT License — `Copyright (c) 2026 popovicialinc / LERNEN814`
   - Components adapted in IronLog:
     - `lib/core/ui/motion/iron_springs.dart`, `pressable_scale.dart`, `glide_option_selector.dart`, `bouncy_dialog.dart`, `chromatic_bloom_text.dart`, `iron_haptics.dart`
     - `android/app/src/main/kotlin/com/ironlog/app/MainActivity.kt` (`ironlog/haptics` `VibrationEffect` waveform bridge)
