# IronLog 技术报告

## 1. 项目定位

IronLog 是一款 Android 优先、离线优先的健身训练记录应用。它把训练组、动作模板、身体指标、历史记录、趋势和肌肉热力图放在同一个本地工作流中，重点是训练数据可持续记录、可回看和可导出。

本报告以最新 APK 为基线：

| 项目 | 信息 |
| --- | --- |
| 应用 | IronLog |
| applicationId | `com.ironlog.app` |
| 版本 | `1.0.5` / versionCode `105` |
| APK | `E:\Project\temp-builds\ironlog_v1.0.5_explorer_history_20261007\artifacts\ironlog-1.0.5-105-debug.apk` |
| APK 大小 | 300,949,819 bytes |
| SHA-256 | `C701681A8BBB209E1A64C110C5F73B2A983359BC1F7C511AE4EDCB7FF03B6C50` |
| 构建性质 | debug 测试包，不是 Google Play production signing |
| 最新探索证据 | `E:\Project\temp-builds\ironlog_v1.0.5_explorer_history_20261007\artifacts\` |

## 2. 从 Kotlin/Compose 到 Flutter

### 2.1 原始 Kotlin/Compose 基础

早期 IronLog 采用 Android 原生路线：Kotlin、Jetpack Compose、Material 3、Room、Hilt 和 DataStore。这个组合适合 Android 深度集成，界面以 Compose 组件构建，Room 负责结构化训练数据，DataStore 保存设置，ViewModel/UiState/Route 维持页面状态和导航契约。

这条路线形成了稳定的产品基线：训练记录、模板、身体数据、计时和离线数据安全都有明确的 Android 领域边界。后续转型保留了这些产品契约，而不是只把页面外观重新实现一遍。

### 2.2 为什么转向 Flutter

Flutter 版本的目标是把 UI、交互和可视化实现收敛到 Dart/Flutter 的单一工程，同时继续保持 Android 优先和离线优先。转型关注三件事：

1. 复用已经验证过的领域概念：训练 session、exercise set、模板、体重、历史和肌群负荷。
2. 用 Flutter 更快地迭代热力图、图表、标签、引导线和跨尺寸布局。
3. 把本地存储、导入导出和权限失败降级做成可测试的应用层能力，减少页面对平台细节的直接依赖。

转型不是 Kotlin 数据库的自动迁移。Flutter 版使用自己的 Hive/SharedPreferences 数据格式，旧版 Kotlin/Room 数据需要先导出备份再处理。

## 3. 逆向借鉴与证据边界

逆向工作采用“从 APK 和运行证据提取产品行为，再独立重建实现”的方式。借鉴对象包括页面结构、训练记录工作流、前后视热力图构图、空状态、日期范围、历史统计和重启后的数据保持。

热力图候选包经过路径粒度、SDK 兼容性、代码许可证和艺术资产许可证分别核验。当前生产实现采用部分复用后的 adapter：前后视 SVG 作为基础解剖层，项目自己的 Dart Path 负责稳定 region ID、命中测试、无障碍语义、选中描边和标签锚点；热度、渐变、纹理和引导线由项目控制。参考 PNG 仅用于视觉对照，没有作为生产人体主体。

证据分为三类：

- **代码已闭环**：数据模型、聚合、模板排序持久化、JSON 原子导入、导出、fallback、SVG/Path 分层和测试。
- **设备已验证**：API 30/API 35 模拟器、前后视热力图、宽屏布局、日期范围、lb 显示、Hive 重启读回。
- **环境限制未验证**：真机、横屏、正式同构像素/SSIM 阈值、完整分享目标矩阵，以及部分系统日期选择器和坐标拖拽流程。

因此，不能把当前结果描述为像素级完全复刻或全面真机验收。

## 4. 逐步完善过程

### 阶段 0：侦察、基线和方案

确认 Flutter 3.47.6、Dart 3.13.5 和 Android SDK 环境，读取工程约束、数据契约、热力图规范和许可证资料。对可复用热力图候选进行固定版本和来源记录，拒绝路径粒度不足、旧 SDK 或艺术授权不清晰的直接依赖。

### 阶段 1：工程骨架和领域模型

建立 Flutter/Dart 分层：Widget 负责展示与事件，Riverpod 负责状态和副作用，Repository 暴露领域对象，Hive CE 保存本地数据，SharedPreferences 保存小型设置。Freezed 与 json_serializable 用于不可变模型和备份 JSON。

### 阶段 2：肌肉热力图重建

固定 `1000 x 1080` 设计坐标，分离前视与后视 SVG，保留稳定肌群 ID，并加入渐变、高光、斜纹、描边、标签、引导线、点击命中和无障碍语义。热力分数来自训练数据聚合，不从标签文字反推。日期范围结束时间归一化到当天 `23:59:59.999`，无训练范围显示可访问空状态。

### 阶段 3：训练记录和模板

接入动作模板、训练 session、训练组、次数、重量、单位、RPE、完成状态、组备注和 session 备注。模板排序写入设置并在重建后恢复，训练数据按 kg 统一持久化，同时支持 lb 展示。

### 阶段 4：历史、趋势和数据交换

增加历史筛选、训练量、PR、体重和趋势图；实现 JSON/CSV 导出和 JSON 导入。JSON 导入先解析、校验和迁移，再跨 repository 原子替换，失败时保留已有数据；分享取消、无目标应用、通知权限拒绝等情况都有降级路径。

### 阶段 5：持久化修复、可访问性和发布验收

通过 Android 私有 `filesDir` 通道修复 Hive 重启读回问题，并用模拟器验证强制停止和重启后的数据保持。完成 Flutter 代码 gate：格式检查、`flutter analyze`、串行测试、build_runner 和隔离路径 APK 构建均通过。阶段状态仍是“部分完成”：代码 gate 已通过，设备和同构视觉限制仍未完成。

### 最新 1.0.5 探索

最新 APK 的探索目录包含概览、训练、动作探索器展开态、历史统计和日历截图，说明产品工作流已从核心训练记录扩展到动作发现和历史复盘。该批 APK 元数据已用 `aapt dump badging` 核验；探索截图属于运行证据，不能替代真机和正式发布签名验证。

## 5. 当前技术架构

```text
Flutter UI / Material 3
        |
Riverpod Notifier + application services
        |
Repositories
        |
Hive CE / SharedPreferences / JSON-CSV codecs
        |
Android platform adapters: filesDir, notifications, FileProvider, share
```

核心技术包括 Flutter/Dart、Riverpod 2、Hive CE、Freezed、json_serializable、fl_chart、flutter_animate、csv、path_provider、share_plus、权限和本地通知。热力图使用 SVG 与 CustomPainter 分层，避免把整张 PNG 当作交互主体。

## 6. 功能展示文案

**IronLog：把每一次训练，变成可回看的进步轨迹。**

记录动作、组数、次数、重量和 RPE；用模板快速开始训练；在历史、趋势和 PR 中回看表现；用前后视肌肉热力图观察训练刺激；支持离线记录、JSON/CSV 导出、单位切换和本地持久化。

## 7. 发布说明与限制

当前最新 APK 是 debug 测试包，适合产品展示、交互探索和设备测试，不应直接作为商店生产包。正式发布前仍需补齐生产签名、真机/横屏矩阵、完整分享目标验证和同尺寸同状态视觉对比。热力图基础资产的代码和艺术资产许可必须随二进制再分发保留归因。

