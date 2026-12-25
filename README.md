# IronLog

**IronLog** 是一款面向真实铁馆力量训练场景打造的 **Android 纯离线** 健身记录、肌肉负荷与恢复分析应用（Flutter + Android 原生混合架构）。

零联网权限、零账号依赖，将流畅的液态玻璃与物理弹簧交互、统一矢量解剖热力图、原生 OpenGL ES 3 离线 3D 动作演示库、蓝牙耳机友好的后台组间歇提醒，以及多公式训练量感知 1RM 估算整合在一个简洁顺手的本地工具中。

- **最新版本下载**：[GitHub Releases (v2.2.1)](https://github.com/LERNEN814/Ironlog/releases/latest)
  - 预编译安装包 `IronLog-v2.2.1-android-arm64.apk`（`168.27 MB`，`arm64-v8a` 正式签名版）已内置全部 **680** 个离线 3D 交互动作模型、关键帧缩略图与中文化动作目录。
  - APK SHA-256：`36D8001036BBBC759835B5F25A3918D665720353D35332DAD733E4D21F86B177`
  - 正式签名证书 SHA-256：`E7:AA:C7:6D:6D:02:11:31:EB:DC:62:5F:95:A0:B6:23:60:E9:AA:E5:32:07:CA:7F:E5:0D:53:25:8B:13:38:BF`

---

## 核心特性

### 1. 液态玻璃 × 物理弹簧 UI 与精细触感
- **视觉语言与双主题**：自适应浅色 / 深色主题（曜石黑 `#0B0E14` + 炽焰橙 `#F05A22` 品牌主色），配备 Adaptive / Monochrome 自适应图标。
- **物理动效体系**：融合液态玻璃（Liquid Glass）与 Neon Motion UI 动效规范：
  - **非对称弹簧按压**：单一 `pressProgress` 驱动瞬间干脆按下（`1500 / 0.92`）与轻盈过冲回弹（`440 / 0.46`），同步联动卡片按压微光与表面轻洗。
  - **同心圆角滑动分段器**：首页负荷/恢复、恢复速度、数据中心与 1RM 切换均采用同心圆角滑块（`innerRadius = outerRadius - inset`），支持点按与横向拖滑。
  - **120Hz 零重绘性能规范**：滚动卡片零 `BackdropFilter`、英雄与高光标题采用无模糊 3 层 Fake Bloom 绘制、静态弹窗采用弹簧弹跳入场；并保留可拖拽玻璃底栏（`GlassNavBar`）、边缘雾化着色器（`edge_fade.frag`）、背景退让景深（`GlassRecede`）与当前动作极光环绕动效。
- **Android 原生波形触感**：通过 `VibrationEffect` 为轻点、分段滑动、打勾完成组、创 PR 突破、拖拽排序与保存成功分别编排不同振幅/时长包络。

### 2. 680 动作离线 3D 演示库与智能检索
- **原生 OpenGL ES 3 实时 3D 播放**：基于 TalktoFit 3D 动作体系与 Android 原生 OpenGL ES 3 渲染器，支持 360° 自由旋转视角、双指缩放、播放/暂停、`0.5× / 1.0×` 倍速切换、男/女模型切换以及常见错误动作对比演示。
- **全场景 3D 关键帧缩略图**：全部 680 个动作均内置离屏预渲染 3D 关键帧 WebP 缩略图，动作库卡片、选动作页、日历抽屉及训练页左侧动作栏均能第一眼识别动作轨迹。
- **100% 中文化与模糊语义搜索**：支持常用/置顶动作自动前置、基于 `fuzzywuzzy` 与健身中英语义词表的拼写容错、跳字检索（如 `直臂压` → `绳索直臂下压`）、多词组合及口语部位查询（`练背`、`后束`、`翘臀`、`rdl`、`ohp`），同时兼容历史旧版动作 ID 别名映射。

### 3. 统一矢量解剖热力图（负荷 & 恢复）
- **单几何零错位矢量解剖图**：采用 `535×462` 统一 SVG 解剖路径，支持男/女双性别解剖视图与 4 套热力色系，首页、动作筛选与分享长图完全共用一套坐标系。
- **双模式一键切换（统一多组容量 × 1RM 刺激模型）**：
  - **肌肉负荷热力图**：结合动作生物力学主/辅肌群占比、多组有效容量协同效应、1RM 相对强度以及热身/递减/力竭组差异化权重进行综合计算；支持 `7 天` / `14 天` / `30 天` / `自定义区间` 统计，点击任意肌群可查看有效组数并直达对应动作库。
  - **肌肉恢复进度**：与负荷引擎共用同一套多组刺激计算，基于 14 肌群基础恢复周期（36–72 小时）与指数衰减模型实时计算各肌群恢复百分比、整体恢复环形进度、50%/80% 恢复倒计时，并提供「较快 / 标准 / 较慢」三档恢复速度调节；所有负荷与恢复严格绑定训练发生日期。

### 4. 高效自由的力量训练记录、补记与长图分享
- **铁馆实操导向的记录体验**：
  - 保留简洁的分化计划与快捷开练入口，训练过程中可随时增删组、改重改次、调组间歇、长按拖拽排序或原地替换动作。
  - 修改任一组重量或次数时自动联动后续未完成组；组次卡片支持左滑删除、右滑复制；哑铃/固定器械等动作支持切换**单边重量 / 合并重量**，容量与 1RM 自动换算。
  - 训练进度实时持久化：切后台或进程被系统/手动清理时自动落盘当前进度，重新打开即可在首页「最近训练」、训练页或数据页一键**继续训练**。
  - 完成训练后弹出睡眠质量与精力自评，并自动高亮本次突破的重量 PR 与 1RM PR。
- **训练日历、任意日期补记与历史修改**：
  - 内置 12 周活动热力格子与支持左右滑切月的训练日历；点击任意日期或当日卡片弹出动作汇总抽屉，支持无计时回改历史记录或直接**补记过往漏记的训练**（并支持在编辑页调整训练日期）。
- **单次训练长图一键存相册**：
  - 在已完成训练抽屉中点击「分享」，离线渲染完整训练动作清单卡片 + 本次训练肌肉负荷热力图长图，通过 Android `MediaStore` 免存储权限直接保存到系统相册 `Pictures/IronLog`。

### 5. 蓝牙耳机友好的后台组间歇提醒
- **媒体通道提示音**：Android 原生 `RestTimerForegroundService` 与 `RestCuePlayer` 使用预生成 48kHz 立体声谐波音频经 `USAGE_MEDIA` 通道播放，连接蓝牙耳机时可直接通过耳机播报休息结束提示音。
- **息屏保活与实时倒计时**：通知栏采用 SystemUI 原生倒计时控件实时刷新，结合 `AlarmManager` 精确闹钟与短时 `PARTIAL_WAKE_LOCK` 应对息屏/Doze 限制，并在设置页提供权限自检与主流安卓系统后台保活策略引导。
- **顺手微调**：倒计时胶囊支持 **`-30s` / `+30s`** 快捷调节，并支持按单动作记忆专属组间歇。

### 6. 多算法训练量感知 1RM 与体重趋势
- 并行展示 **Epley**、**Brzycki**、**Wathan**、**Lombardi**、**O'Conner** 五种经典公式，并结合同次训练内的多组稳态有效容量输出综合估测 1RM 与置信区间。
- 支持按 `历史巅峰`、`近 1 个月`、`近半年`、`近 1 年` 及自定义月数/年数查看巅峰与最近 1RM 走势，同时内置体重记录与趋势图表。

### 7. 纯离线隐私与本地数据掌控
- **零网络权限**：`AndroidManifest.xml` 不申请 `INTERNET` 权限，所有训练记录、分化计划、体重数据与偏好均保存在本机（Hive CE + SharedPreferences）。
- 支持调用系统本地文件选择器直接导出/导入 `.json` 完整备份与 `.csv` 表格，也保留分享与剪贴板方案。
- 如需迁移其他健身 App 历史数据，可直接将 [`docs/AI_DATA_IMPORT_GUIDE.md`](docs/AI_DATA_IMPORT_GUIDE.md) 交给 AI 按规范转换导入。

---

## 技术栈

| 模块 | 选型 |
|------|------|
| UI 框架 | Flutter / Dart (`^3.13.5`) |
| 状态管理 | `flutter_riverpod` |
| 本地持久化 | `hive_ce`、`shared_preferences` |
| 3D 动作渲染 | Android Kotlin OpenGL ES 3（TalktoFit 3D Player PlatformView） |
| 图表与动效 | `fl_chart`、`flutter_animate`、`flutter_liquid_glasses`、`path_parsing`、GLSL `edge_fade.frag` |
| 动作检索 | `fuzzywuzzy` + 本地健身中英语义词表 |
| 原生能力 | Android Kotlin（`RestTimerForegroundService`、`RestCuePlayer`、`MediaStore` 相册保存、`VibrationEffect` 触感桥接、`flutter_local_notifications`） |
| 代码生成 | `freezed`、`json_serializable`、`build_runner` |

---

## 仓库结构

```text
Ironlog/
├── flutter_app/                 # Flutter 主工程
│   ├── android/                 # Android 宿主、OpenGL ES 3 播放器、后台提醒与触感服务
│   ├── assets/
│   │   ├── branding/            # 应用图标与头像资产
│   │   ├── exercises/           # 680 动作元数据、中文化映射、别名表与 3D 关键帧 WebP 缩略图
│   │   └── shaders/             # GLSL 边缘雾化着色器 (edge_fade.frag)
│   ├── lib/                     # 主题、玻璃/弹簧动效原语、离线数据层与各功能模块
│   ├── test/                    # 单元测试与 Widget 测试（161+ 用例）
│   └── THIRD_PARTY_NOTICES.md   # 第三方组件与开源许可声明
├── docs/
│   ├── AI_DATA_IMPORT_GUIDE.md  # 给 AI 的历史训练/身体数据整理与兼容指南
│   ├── EXERCISE_TRANSLATION_REVIEW.md  # 680 动作中英译名对照审校表（附 CSV）
│   └── superpowers/             # 架构设计规范与实施计划
├── NOTICE                       # 仓库根目录第三方声明
└── README.md
```

---

## 本地构建与测试

> **关于 3D 离线二进制模型包**：由于 TalktoFit 3D 动作骨骼/网格二进制资产体积较大，`flutter_app/android/app/src/main/assets/talktofit/` 未直接提交至 Git 仓库（见 `flutter_app/.gitignore`）。若仅需直接安装体验，请前往 [Releases](https://github.com/LERNEN814/Ironlog/releases/latest) 下载内置完整 3D 资产的预编译 APK。

准备好本地 Flutter SDK 与 3D 资产目录后，可在 `flutter_app/` 下执行：

```bash
cd flutter_app
flutter pub get
flutter analyze
flutter test --concurrency=1
flutter build apk --release --target-platform android-arm64
# 仅安装到 Android 主用户（避免开启应用分身的系统自动克隆双开实例）
adb install --user 0 -r build/app/outputs/flutter-apk/app-release.apk
```

> **签名配置**：Release 构建支持通过未入库的 `flutter_app/android/key.properties` 加载正式签名密钥（缺失时本地调试构建自动回退为 debug 签名）。发布版 APK 仅保留 `arm64-v8a` ABI 并启用 R8 代码与资源压缩。

---

## Android 权限说明

见 [`flutter_app/android/app/src/main/AndroidManifest.xml`](flutter_app/android/app/src/main/AndroidManifest.xml)：

- `POST_NOTIFICATIONS`：组间歇倒计时通知与前台服务显示
- `VIBRATE`：组间歇结束震动与交互触感波形反馈
- `WAKE_LOCK`：息屏闹钟唤醒与提示音播放期间保持短暂唤醒
- `SCHEDULE_EXACT_ALARM`：息屏或 Doze 休眠时按精确时刻触发组间歇结束提醒
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`：引导将应用设为电池不受限制，降低系统杀后台概率
- `RECEIVE_BOOT_COMPLETED`：设备重启后恢复本地通知调度
- `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_MEDIA_PLAYBACK`：后台组间歇计时与媒体通道提示音播放

无 `INTERNET`、定位、通讯录或外部存储扫描权限（相册保存采用 Android `MediaStore` 免权限写入）。

---

## 致谢与第三方声明

- **3D 动作模型、动画与 OpenGL ES 渲染器**：[cihataykas/talktofit-3d-exercises](https://github.com/cihataykas/talktofit-3d-exercises)（MIT License）、[devteamdrew/gym3d](https://github.com/devteamdrew/gym3d)（MIT License）。
- **肌肉热力图矢量、恢复算法与液态玻璃动效灵感**：[InlitX/GymMane](https://github.com/InlitX/GymMane)（GNU GPL v3.0）。
- **物理弹簧按压、同心圆角分段器、Fake Bloom 与波形触感设计**：[LERNEN814/neon-motion-ui](https://github.com/LERNEN814/neon-motion-ui)（MIT License，衍生自 [palincat/gama](https://github.com/palincat/gama)）。
- **动作库与功能参考**：[DuarteSantos8/openGym](https://github.com/DuarteSantos8/openGym) 及历史别名兼容元数据 `hasaneyldrm/exercises-dataset`。

详细组件路径与许可条款请见 [`NOTICE`](NOTICE) 与 [`flutter_app/THIRD_PARTY_NOTICES.md`](flutter_app/THIRD_PARTY_NOTICES.md)。
