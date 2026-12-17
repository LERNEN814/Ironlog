# IronLog

**IronLog** 是一款专注于力量训练的 **Android 离线优先** 健身记录与肌肉热力图应用（**Flutter 离线优先力量训练版**）。

面向真实力量训练场景打造：零联网权限、流畅液态玻璃界面与物理动效、统一矢量解剖肌肉热力图、中文化全离线动作库、蓝牙耳机友好的组间歇媒体通道提醒，以及多公式结合训练量感知的 1RM 综合估算。

- **最新版本下载**：[GitHub Releases (v2.1.1)](https://github.com/LERNEN814/ironlog/releases/latest)
  - 预编译安装包 `IronLog-v2.1.1-android.apk`（`189.9 MB`）已内置全部 **1,324** 个中文化离线动作与演示媒体。
  - SHA-256：`ABBFD8A5626D6C83DDC85621B0E2FE3C7C4FB622B4785E655B39CEB1DAA17617`

---

## 核心特性

### 1. 液态玻璃 UI 与物理动效
- **主题与图标**：支持自适应浅色 / 深色主题（曜石黑 `#0B0E14` + 炽焰橙 `#F05A22` 品牌主色），并配备自适应启动图标（Adaptive Icon / Monochrome）。
- **流式交互原语**：可拖拽液态玻璃底部导航栏（`GlassNavBar`）、边缘雾化着色器（`EdgeBlur` + `edge_fade.frag`）、弹簧路由与非阻塞式背景退让景深（`GlassRecede`）、极光流光当前动作卡片高亮（`Aurora`）、滚动数字（`RollingText`）以及分阶入场动效（`Rise`）。
- **关于作者页**：首页左上角 `IronLog` 标识与设置页均提供作者信息与开源地址快捷入口。

### 2. 统一矢量解剖肌肉热力图与训练日历
- 基于 GymMane `535×462` 单几何矢量路径与 `path_parsing` 重构绘制，支持男女双性别解剖图与 4 档热力梯度着色。
- 首页肌肉负荷概览、训练分析热力图、动作部位筛选器以及单动作详情中的主/辅肌群高亮共用同一套坐标体系，零错位复用。
- 内置 **84 天训练日历热力图**（`CalendarHeatmap`）与**月度训练日历**：支持左右滑动切换月份；无论是点击日历日期还是日历下方的当日训练卡片，均会统一打开底部动作卡片抽屉，展示各动作重量与容量汇总，并支持直接进入无计时编辑模式回改历史组次、重量或自评。

### 3. 高效自由的力量训练记录流
- **轻量分化计划 + 随时自由微调**：保留简洁的分化模板与快捷开始入口，训练过程中可随时改重、改次数、增删组数、调整组间歇、拖拽调整动作顺序或原地替换动作。
- **贴合铁馆实操的手势与联动**：
  - 调整某一组重量或次数时，后续未完成组会自动联动同步，省去逐组重复输入。
  - 组次卡片支持左滑删除、右滑复制（滑动过程底部渐显红色删除 / 绿色复制反馈）。
  - 非杠铃/非绳索动作支持切换**单边重量 / 合并重量**模式，容量与 1RM 计算自动按需翻倍换算。
- **模糊语义检索 & 常用优先**：内置 1,324 个中文化动作（覆盖龙门架/绳索、杠铃、哑铃、固定器械、史密斯机与自重等），动作列表与选动作页自动置顶/前置常用动作；基于 `fuzzywuzzy` 与健身中英文语义映射，支持拼写容错、中文跳字（如 `直臂压` → `绳索直臂下压`）、多词组合（`哑铃 卧推`）与口语部位检索（如 `练背`、`后束`、`翘臀`、`rdl`、`ohp`）。
- **训练后自评与体重记录**：每次训练结束后弹出睡眠质量与精力状态自评，同时支持日常体重记录与趋势追踪。

### 4. 蓝牙耳机友好的组间歇提醒
- **媒体通道原生提示音**：Android 原生 `RestTimerForegroundService` 与 `RestCuePlayer` 使用预生成的 48kHz 立体声谐波 WAV，通过 `USAGE_MEDIA` / `CONTENT_TYPE_MUSIC` 播放，连接蓝牙耳机时可直接由耳机稳定输出提示音，避免仅响手机扬声器。
- **息屏唤醒与通知栏实时倒计时**：采用 SystemUI 原生倒计时控件（`setUsesChronometer` + `setChronometerCountDown`）在后台保持通知栏每秒平滑刷新；同时结合 `AlarmManager` 精确闹钟唤醒与播放期间 `PARTIAL_WAKE_LOCK` 保活，并在设置页提供「后台保活与权限」自检卡片与三星 One UI 后台策略引导。
- **顺手的时间调节颗粒度**：休息倒计时胶囊提供 **`-30s` / `+30s`** 快捷增减，并在设置页支持实时铃声试听与触感反馈开关。

### 5. 多算法 + 训练量感知 1RM 综合估算
- 并行计算并展示 **Epley**、**Brzycki**、**Wathan**、**Lombardi**、**O'Conner** 五种经典公式结果。
- 结合同次训练内的多组有效训练量与组间疲劳效应输出综合估测 1RM，支持各动作 PR 记录与历史趋势分析。
- 支持按时间段查看 **巅峰 / 最近** 1RM（`历史巅峰`、`1 个月`、`半年`、`1 年` 及按月/年自定义的任意时间范围），并在子区间内同步给出“历史总巅峰”参考值。

### 6. 纯离线与本地数据掌控
- **零网络权限**：`AndroidManifest.xml` 不申请 `INTERNET` 权限，所有训练记录、分化计划、体重日志与自定义偏好均保存在设备本地（Hive CE + SharedPreferences）。
- 支持 **本地文件 `.json` 备份/导入** 与 **`.csv` 导出**（默认调起系统本地文件保存与选择器，也保留分享、复制与粘贴备选方案）。
- 如需从其他健身 App 迁移历史数据，可直接将 [`docs/AI_DATA_IMPORT_GUIDE.md`](docs/AI_DATA_IMPORT_GUIDE.md) 交给 AI 作为整理规范文档。

---

## 技术栈

| 模块 | 选型 |
|------|------|
| UI 框架 | Flutter / Dart (`^3.13.5`) |
| 状态管理 | `flutter_riverpod` |
| 本地持久化 | `hive_ce`、`shared_preferences` |
| 图表与动效 | `fl_chart`、`flutter_animate`、`flutter_liquid_glasses`、`path_parsing`、GLSL `edge_fade.frag` |
| 动作检索 | `fuzzywuzzy` + 本地健身语义词表（中英双语模糊/跳字匹配） |
| 原生能力 | Android Kotlin（`RestTimerForegroundService`、`RestCuePlayer`、`flutter_local_notifications`） |
| 代码生成 | `freezed`、`json_serializable`、`build_runner` |

---

## 仓库结构

```text
Ironlog/
├── flutter_app/                 # Flutter 主工程
│   ├── android/                 # Android 宿主工程、自适应图标与原生休息提醒服务
│   ├── assets/
│   │   ├── branding/            # 品牌图标与头像资产
│   │   ├── exercises/           # 动作中文化映射与离线媒体资产（大型媒体包见下方说明）
│   │   └── shaders/             # GLSL 着色器 (edge_fade.frag)
│   ├── lib/                     # 核心主题、玻璃/动效原语、数据层与各功能模块
│   ├── test/                    # 单元测试与 Widget 测试
│   └── THIRD_PARTY_NOTICES.md   # 第三方资源与开源许可声明
├── docs/
│   ├── AI_DATA_IMPORT_GUIDE.md  # 给 AI 的历史训练/身体数据整理与兼容指南
│   └── superpowers/             # 重构设计规范与实施计划
├── NOTICE                       # 仓库根目录第三方声明
└── README.md
```

> 历史提示：v0.1.0 早期 Kotlin/Compose 原型与旧文档仍完整保留在 Git 提交历史（`v0.1.0` 标签）中，自 `v2.0.0` 起 `main` 分支全面切换为简洁的 Flutter 工程结构。

---

## 本地构建与测试

> **关于离线媒体资产**：由于动作演示图片与动态媒体体积较大，`flutter_app/assets/exercises/images/`、`flutter_app/assets/exercises/videos/` 与 `flutter_app/assets/exercises/data/exercises.json` 未提交到 Git 仓库中（见 `flutter_app/.gitignore`）。若只需直接安装使用，请前往 [Releases](https://github.com/LERNEN814/ironlog/releases/latest) 下载预编译 APK。

在准备好本地 Flutter SDK（与离线媒体目录）后，可在 `flutter_app/` 下执行：

```bash
cd flutter_app
flutter pub get
flutter analyze
flutter test --concurrency=1
flutter build apk --release
# 仅安装到 Android 主空间（避免部分系统开启应用分身时自动克隆到分身用户）
adb install --user 0 -r build/app/outputs/flutter-apk/app-release.apk
```

---

## Android 权限说明

见 [`flutter_app/android/app/src/main/AndroidManifest.xml`](flutter_app/android/app/src/main/AndroidManifest.xml)：

- `POST_NOTIFICATIONS`：组间歇计时与前台服务通知显示
- `VIBRATE`：组间歇结束震动提示
- `WAKE_LOCK`：息屏闹钟唤醒与提示音播放期间保持短暂唤醒
- `SCHEDULE_EXACT_ALARM`：息屏或 Doze 休眠时按精确时刻触发组间歇结束提醒
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`：引导将应用设为电池不受限制，减少系统休眠拦截
- `RECEIVE_BOOT_COMPLETED`：系统重启后恢复本地通知调度
- `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_MEDIA_PLAYBACK`：后台组间歇计时与媒体通道提示音播放

无 `INTERNET`、定位、通讯录或存储扫描权限。

---

## 致谢与第三方声明

- **动作视觉媒体**：`© Gym visual - https://gymvisual.com/`；动作元数据目录衍生自 `hasaneyldrm/exercises-dataset`。
- **肌肉热力图矢量与 UI/动效灵感**：[InlitX/GymMane](https://github.com/InlitX/GymMane)（GNU GPL v3.0），部分适配了其解剖矢量路径、边缘雾化着色器与玻璃/动效模式。
- **功能与动作库参考**：[DuarteSantos8/openGym](https://github.com/DuarteSantos8/openGym)。

详细第三方组件清单与许可信息请见 [`NOTICE`](NOTICE) 与 [`flutter_app/THIRD_PARTY_NOTICES.md`](flutter_app/THIRD_PARTY_NOTICES.md)。
