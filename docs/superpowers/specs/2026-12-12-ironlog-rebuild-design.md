# IronLog 界面、动效与核心功能重构设计规范

- **日期**：2026-12-12
- **分支**：`ui-refresh-workspace`
- **工作区根目录**：`E:\Project\Ironlog\flutter_app`
- **选定方案**：方案 A — Flutter 模块化重构 + 分层 Liquid Glass + 多算法容量感知 1RM 引擎

---

## 1. 产品定位与重构动机（Intent & The Why）

### 1.1 目标用户与使用场景
IronLog 面向有稳定力量训练习惯、拥有灵活个人训练安排的进阶训练者。用户在健身房佩戴蓝牙耳机、在离线环境下进行自由重量与固定器械训练，需要一款**不打断训练节奏**、**交互手感丝滑**、**肌群热力图直观**、**器械动作库丰富**、**1RM 估算科学透明**的本地优先记录工具。

### 1.2 重构动机
当前 [flutter_app](file:///E:/Project/Ironlog/flutter_app/) 已经具备扎实的数据与资产底座：
- 1,324 个动作（含 316+ 龙门架/杠杆/史密斯/固定器械动作）及 100% 中文映射（`assets/exercises/data/exercise_names_zh.json`）；
- 基于真实前后视 SVG 与精确 Path 的交互式肌肉热力图（`muscle_heatmap.dart`）；
- Hive CE 本地离线持久化、JSON/CSV 备份与 70 项通过的单元/组件测试。

但当前交互与架构存在明显短板，无法达到日常高频使用的标准：
1. **代码高度耦合**：`dashboard_page.dart` 单文件高达 2,847 行，承载了所有主 Tab、编辑器弹窗与导出逻辑；
2. **视觉与动效陈旧**：仅支持基础暗色 Material 卡片，缺乏层次感、大圆角玻璃质感与物理弹簧动效；
3. **训练流关键断点**：缺少自带蓝牙耳机音频路由的组间歇倒计时（且期望 `+30s / -30s` 颗粒度）、缺少训练中快速替换同类器械动作、缺少完练后睡眠质量与精力自评；
4. **GIF 演示粗糙**：180×180 白底 GIF 直接嵌入深色或无修饰容器，视觉割裂；
5. **1RM 算法过于单一**：仅取单组最大重量作为 PR，既未给出主流 1RM 公式推算，也无法区分「单组 `1×12 @ 80kg`」与「多组稳定完成 `5×12 @ 80kg`」背后真实的能力差异。

---

## 2. 目标、非目标与反目标（Goals, Non-Goals, Anti-Goals）

### 2.1 核心目标（Goals）
1. **自适应浅/深色 + 分层 Liquid Glass 视觉与物理弹簧动效**：
   - 支持跟随系统（默认）、浅色、深色三态切换；
   - 悬浮控制层接入 `flutter_liquid_glasses`（移植自 `Kyant0/AndroidLiquidGlass` 的 Impeller SDF 折射、色散、定向高光与阻尼弹簧），内容卡片采用轻量大圆角半透明材质，兼顾质感与 120Hz 滚动帧率；
   - 全流程可打断弹簧动画（`SpringSimulation`）配合精准触觉反馈。
2. **前后视交互式肌肉热力图升级**：
   - 作为首页视觉核心，支持 7/14/30 天及自定义窗口切换、正背面切换；
   - 点击任意肌群除查看负荷详情外，支持一键跳转到按该肌群过滤的动作库，也可在选动作页面用肌肉图直选部位。
3. **自由顺手的力训记录流**：
   - 计划功能极简化，仅保留**基础分化计划**（名称 + 有序动作列表，如推/拉/腿）；
   - 开练前选动作时，**常用动作与置顶动作自动排在最上方**；
   - 训练中支持逐组打勾完成（自动触发组间歇）、随时修改重量/次数/组类型（热身/正式/递减/力竭）、随时调节默认或当前组间歇、**训练中一键替换动作**（默认优先匹配同目标肌群）；
   - 完练点击结束时弹出**睡眠质量与精力自评**面板。
4. **蓝牙耳机优先的组间歇倒计时**：
   - 调节颗粒度为 **`-30s` / `+30s`**；
   - 休息结束提示音通过 Android `USAGE_MEDIA` + `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK` 播放，连接蓝牙耳机时仅从耳机输出并短暂压低背景音乐随后恢复，绝不外放尴尬吵人；支持锁屏/后台持续倒计时与提示。
5. **多算法 + 多组容量感知 1RM 估算引擎**：
   - 并行计算 Epley、Brzycki、Wathan、Lombardi、O'Conner 五种经典算法；
   - 引入有上限的**多组稳态能力修正模型**，科学区分 `1×12 @ 80kg` 与 `5×12 @ 80kg`，同时按次数区间动态加权输出综合推荐 1RM 与置信区间，并透明展示各算法明细。
6. **高质量动作库与动图舞台**：
   - 保留并美化全部 1,324 个动作与丰富器械分类，采用统一的「洁净工作台白底圆角衬垫（Studio Mat）」承载 180×180 GIF，彻底消除黑底白块锯齿与粗糙感；支持中文/英文/别名模糊搜索与自定义动作。
7. **完整保留离线数据与复盘能力**：
   - 保留体重记录与曲线、健身日历、历史训练详情与编辑、PR 徽章、训练量趋势、JSON 原子导入与 JSON/CSV 导出。

### 2.2 明确非目标（Non-Goals）
- **不做**训练进度照片墙或相机拍照功能；
- **不做**饮食记录、卡路里或宏量营养素统计；
- **不做**复杂的多周周期化自动配重/PCT/线性递增排课表；
- **不做**云端账号系统、社交动态、排行榜或联网同步。

### 2.3 反目标（Anti-Goals — 即使功能可运行也视为失败）
- 在长滚动列表的每一张普通卡片上叠加 `ImageFilter.shader` 导致中端安卓机掉帧卡顿；
- 蓝牙耳机已连接时，休息结束提示音仍通过手机扬声器外放，或把正在播放的音乐直接暂停而不恢复；
- 升级模型或迁移 Hive 存储导致既有 v1.0.5 历史训练、模板或备份无法读取；
- 1RM 修正公式在超高组数（如 10×10）下失控暴涨，或只给一个黑盒数字不展示多算法对照；
- 动画播放期间锁定屏幕点击，导致快节奏记录时误吞输入。

---

## 3. 技术与工程约束（Constraints）

1. **运行基线**：Flutter `3.50.0` / Dart `3.14.0`，Android 优先（`minSdk 24`，`compileSdk/targetSdk 36`，Impeller 默认开启）。
2. **离线与权限红线**：严禁申请 `INTERNET`、`USE_EXACT_ALARM`、`REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`。前台倒计时服务仅在休息倒计时运行期间短暂存活，计时结束或取消后立即 `stopSelf()`。
3. **存储与向后兼容**：继续使用 Hive CE（`JsonCrudRepository`）+ `SharedPreferences`（`AppSettings`）。所有新增模型字段必须具备安全的默认值或可空类型，确保 v1.0.5 数据与 JSON 备份无缝反序列化。
4. **资产与版权合规**：`assets/exercises/images/`、`videos/`、`data/exercises.json` 保持本地存放并由 `.gitignore` 忽略；动作详情与设置「关于」页面保留 `© Gym visual - https://gymvisual.com/` 署名。
5. **代码质量与测试基线（[设计决策]）**：
   - 纯领域与存储单元测试（`models_repository_test`、`settings_store_test`、`exercise_dataset_loader_test`、`exercise_localization_test`、`heatmap_aggregation_test`、`heatmap_visual_test`、`muscle_heatmap_test`、`personal_records_test`）保持全绿；
   - `workout_history_filter_test.dart` 将 `dashboard_page.dart` 导入迁移为抽离后的纯领域模块导入，断言不变；
   - `widget_test.dart` 随新 4 Tab 架构（`首页 | 训练 | 动作 | 数据`）、`7/14/30` 天窗口、`-30s/+30s` 休息计时、替换动作与完练自评同步迁移重写，**保留全部等价行为覆盖**并新增重构功能测试；
   - 解决 Flutter 3.50.0 下 `package:flutter/material.dart` 弃用提示，实现零 error、零 warning 的干净分析结果。

---

## 4. 方案选型（Approaches Considered）

| 方案 | 核心思路 | 优点 | 代价/风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（已选定）** | Flutter 模块化重构 + 分层 Liquid Glass（`flutter_liquid_glasses` 浮层 + 轻量圆角卡片）+ 弹簧物理 | 高度贴近 `Kyant0/AndroidLiquidGlass` 光学折射与色散质感；直接复用 1,324 动作库与 70 项测试底座；分层渲染保障 120Hz 帧率；非 Impeller/测试环境自动降级 | 引入第三方 Impeller Shader 包，需用抽象层隔离便于未来替换 | **采纳** |
| **方案 B** | Flutter 模块化重构 + 100% 自研 GLSL 片段着色器与 `BackdropFilter` | 零第三方 UI 包依赖，SDK 升级完全可控 | 首版难以达到多通道色散与液态边界形变精度，着重调参耗时较长 | 放弃 |
| **方案 C** | 退回根目录归档的原生 Kotlin/Compose + 官方 `io.github.kyant0:backdrop` | 直接使用原版 AndroidLiquidGlass | 需废弃已完成的 Flutter v1.0.5 全部成果（1,324 动作、直接开练流、70 项测试），返工成本极高 | 放弃 |

---

## 5. 视觉、材质与动效设计系统（Design System）

### 5.1 自适应浅色 / 深色主题
`AppSettings.themeMode` 支持 `'system'`（新安装默认）、`'light'`、`'dark'`。

- **浅色模式（Light）**：
  - 画布底色：`#F4F6FA`（带极微弱的冷暖环境渐变光斑，为顶部与底部 Liquid Glass 折射提供丰富背景纹理）；
  - 卡片表层：纯白半透明 `#FFFFFF`（82% 不透明度）+ `1px` 顶部/四周高光描边（`#FFFFFF` 90%）；
  - 主强调色：活力熔岩橙 `#F05A22` / 琥珀金 `#FF8F4A`；状态辅助色：恢复翠绿 `#10B981`、中等负荷琥珀 `#F59E0B`、高疲劳珊瑚红 `#EF4444`；文字主色 `#111827`，次级文字 `#4B5563`。
- **深色模式（Dark）**：
  - 画布底色：`#0B0E14`（带极柔和的深蓝灰微光，避免纯黑死板）；
  - 卡片表层：`#161B26`（80% 不透明度）+ 顶部 `1px` 微弱玻璃边缘反光（`#FFFFFF` 10%）；
  - 主强调色：`#FF8F4A`；文字主色 `#F3F4F6`，次级文字 `#9CA3AF`。
- **字体排版规范**：
  - 使用系统字体（利用其原生光学字号与中英文混排清晰度）；
  - 所有重量、次数、倒计时、1RM 数值强制启用等宽数字 `FontFeature.tabularFigures()`，防止倒计时或改重时数字横向抖动；
  - 英雄级指标（如综合 1RM、本周容量）采用负字距（`-0.5` ~ `-1.0`）与高字重（`w700`），小标签微正字距提高可读性。

### 5.2 分层 Liquid Glass 架构（`core/ui/glass/`）
统一通过 `IronGlassSurface` 组件封装，严禁业务页面直接裸调第三方 Shader：
- **Tier 1 — 悬浮折射层（`IronGlassTier.floating`）**：接入 `flutter_liquid_glasses` 的 `GlassSurface`（SDF 折射、边缘高光、色散与自适应色调），仅用于以下 4 类高频悬浮控件：
  1. 底部悬浮胶囊导航栏（4 个入口 + 随点击/滑动弹性跟随的液态高亮胶囊）；
  2. 训练中底部悬浮组间歇计时胶囊（与展开后的圆形倒计时控制台）；
  3. 顶部悬浮功能胶囊（返回、日期范围切换、设置入口）；
  4. 模态底部浮层（完练自评 Sheet、训练中替换动作 Sheet、1RM 算法拆解 Sheet）。
  - **自动降级策略**：在非 Impeller 环境（Widget 测试、老旧 GPU 回退模式）或系统开启减弱透明度时，自动回退为标准 `BackdropFilter` 磨砂或高不透明度圆角表面，保证不崩溃且文字对比度达标。
- **Tier 2 — 滚动内容卡片层（`IronGlassTier.card`）**：大圆角（`22–26 dp`）半透明圆角表面 + 顶部 1px 高光渐变描边 + 轻投影，**不使用逐卡折射 Shader**，保证千级动作列表与历史长列表在任何手机上 120Hz 丝滑滚动。

### 5.3 物理弹簧动效体系（`core/ui/motion/`）
- **核心参数（[设计决策]）**：
  - 标准界面切换（页面 Push/Pop、Tab 切换、面板展开）：临界阻尼弹簧 `SpringDescription(mass: 1.0, stiffness: 320, damping: 2 * sqrt(320))`（`dampingRatio = 1.0`，约 0.35s 平滑落位，无多余回弹）。
  - 交互反馈/手势释放（打勾完成一组、胶囊跟随、卡片按下回弹、动作拖拽换位）：轻欠阻尼弹簧 `dampingRatio = 0.8`，支持携带手势松手速度并随时打断重定目标（用户无需等待动画结束即可点击下一组）。
- **多模态触感同步**：
  - 增减 `-30s / +30s`、调节组数/重量步进：`HapticFeedback.selectionClick()`；
  - 勾选完成一组：`HapticFeedback.mediumImpact()`；
  - 达成新 PR 或完成整次训练：`HapticFeedback.heavyImpact()`。
- **无障碍兼容**：检测 `MediaQuery.disableAnimations` 时自动退化为短时交叉淡入淡出。

---

## 6. 信息架构、页面流与核心交互（IA & User Flows）

采用 **4 Tab 悬浮胶囊导航**：`首页` | `训练` | `动作` | `数据`（`设置` 置于首页右上角悬浮图标入口）。

```text
+-------------------------------------------------------+
|  [首页]            [训练]         [动作]       [数据]  |  <- 悬浮 Liquid Glass 胶囊底栏
+-------------------------------------------------------+
     |                 |              |            |
     v                 v              v            v
  热力图中心        选动作/分化     1,324+动作库   日历/历史
  快速开练/体重     实时训练页       白底GIF舞台    1RM多算法
  [右上角设置]      -30/+30休息环   肌群筛选       体重趋势
                    替换动作/完练自评
```

### 6.1 首页（Home / Heatmap Hub）
- **顶部栏**：今日/本周状态问候胶囊 + 右上角设置按钮。
- **核心区 — 交互式前后视肌肉热力图**：
  - 保留并升级双面 SVG + Path 渲染，适配浅/深两套主题的渐进热力色阶（低负荷冷青/柔和灰 → 中负荷琥珀 → 高负荷熔岩橙红）；
  - 支持时间窗口快捷切换（近 7 天 / 近 14 天 / 近 30 天 / 自定义）、正面/背面/双面并排；
  - 点击任意肌群，下方平滑浮现该肌群卡片：7 日负荷状态、刺激组数，以及直达按钮 **「去练该部位动作 →」**（一键带肌群筛选进入训练选动作或动作库）。
- **快速开练区**：
  - 若存在 `status == 'paused'` 的未完成训练，顶部展示醒目的**「继续上次训练」**胶囊横幅；
  - **「自由开始训练」**主按钮 + 横向滚动的**基础分化计划快捷芯片**（如 `推日` / `拉日` / `腿日`）。
- **轻量摘要卡**：最近一次训练摘要卡 + 体重趋势迷你折线卡（点击可快速记体重或进趋势页）。

### 6.2 训练流程（Workout Setup → Active Workout → Check-in）

#### A. 极简分化计划 + 常用置顶选动作页（`WorkoutSetupPage`）
- **基础分化计划区（Simplified Splits）**：
  - 仅支持创建/编辑/删除基础分化计划（字段：计划名 + 有序动作列表及默认组数/次数/重量），**不引入周期排班/周历绑定**；
  - 点击某分化计划可直接「一键按此开练」，也可先载入后再临时增删替换动作。
- **常用动作置顶排序规则（[设计决策]）**：
  - 动作排序信号不直接依赖易被快照覆盖的 `ExerciseTemplate` 字段：**手动置顶（`pinnedExerciseIds`）与每动作默认休息秒数（`exerciseRestSeconds`）统一保存在 `AppSettings` 中**（随 JSON 备份同步保留），**`usageCount` 与 `lastUsedAt` 则从 `WorkoutSession`（已完成且含有效完成组的训练）实时聚合派生**。这样无论动作来自内置 1,324 动作库还是自定义动作，都能即时响应历史编辑、导入与旧版 v1.0.5 数据，且删除动作库快照不会丢失置顶状态；
  - 排序权重：`isPinned` 手动置顶优先 → `usageCount` 降序 → `lastUsedAt` 近到远 → 中文拼音/原名；
  - 列表顶部显式划分 **「常用与置顶动作」** 区块，常用三大项与个人高频器械永远处于拇指第一屏位置；
  - 支持搜索框 + 器械筛选（固定器械/龙门架/史密斯/杠铃/哑铃/自重）+ 「按肌肉图选动作」开关。
- 底部悬浮已选动作托盘，显示已选数量，点击 **「开始训练」** 进入训练页。

#### B. 健身房实战训练页（`ActiveWorkoutPage`）
```text
+-------------------------------------------------------+
|  [<]  推日训练 · 32:14            [暂停]   [完成训练]  |
+------+------------------------------------------------+
| 动作 |  杠铃平板卧推  [杠铃]        [GIF演示] [替换动作] |
| 侧栏 |  上次: 80kg × 12 (2天前)    默认休息: 120s [改] |
|      |------------------------------------------------|
| [1]  |  W  热身   60.0 kg  ×  10 reps   [✓]           |
| [2*] |  N  正式   80.0 kg  ×  12 reps   [✓] (已打勾)   |
| [3]  |  N  正式   80.0 kg  ×  12 reps   [ ]           |
|      |  [ + 添加一组 ]                                 |
| [+]  |------------------------------------------------|
| 添动作|  ~~~~~~~~~ 悬浮 Liquid Glass 休息条 ~~~~~~~~~   |
+------+  ( 01:42 )  [-30s]  [+30s]  [跳过]              |
       +------------------------------------------------+
```
- **左侧动作切换栏**：保留并优化拖拽排序、顶部 `+ 添加动作`、拖拽至底部圆角垃圾区删除。
- **训练主卡片**：
  - **动作头**：中文动作名 + 器械标签 + **GIF 演示按钮**（弹窗播放）+ **「替换动作」按钮**；
  - **训练中替换动作（In-Workout Exercise Swap）**：点击「替换动作」弹出 `ExerciseSwapSheet`，**默认自动筛选与当前动作相同主目标肌群**（如平板杠铃卧推 → 自动推荐上斜哑铃卧推、坐姿器械推胸、史密斯卧推等），也可取消筛选任选其他动作。
    - **替换数据语义（[设计决策]）**：若当前动作已有已勾完成组（`completed == true`），保留已完成的组记录并将剩余未完成组迁移/新建为新动作；若当前动作尚无已完成组，则直接就地替换为新动作并按新动作上次历史或默认组数预填，同时更新 `session.exerciseOrder`。
  - **组行录入与打勾**：
    - 每组支持点击组标切换组类型：`W`（热身组，不计入 1RM 主分析） / `N`（正式组） / `D`（递减组） / `F`（力竭组）；
    - 重量（kg/lb 自适应步进或键盘直输）、次数、可选 RPE/RIR 芯片；
    - 右侧大尺寸**打勾按钮**：点击触发弹簧动画 + 震动，立即落库保存；若打勾的是有效组且未处于训练最后一步，**自动启动组间歇倒计时**。
- **悬浮组间歇倒计时胶囊（`RestTimerCapsule`）**：
  - 紧凑态显示剩余时间环形进度 + **`-30s`** + **`+30s`** + **跳过**；
  - 点击胶囊主体可展开快速档位（`60s / 90s / 120s / 150s / 180s`）及暂停/继续；
  - **`-30s` / `+30s` 边界规则（[设计决策]）**：
    - `-30s`：若剩余时间 `> 30s`，直接减 30 秒；若剩余时间 `<= 30s`，归零并**立即正常结束休息**（触发一次轻量完成提示或直接收起胶囊，不陷入负数）。
    - `+30s`：加 30 秒，上限 `600s`（10 分钟）。

#### C. 完练自评与总结弹窗（`PostWorkoutCheckinSheet`）
点击 **「完成训练」** 后（若本场有至少 1 组勾选完成），先平滑弹出半透明 Liquid Glass 自评弹窗：
1. **今日睡眠质量（1–5 档）**：`1 很差` / `2 较差` / `3 一般` / `4 良好` / `5 极佳`；
2. **当前精力状态（1–5 档）**：`1 疲惫` / `2 偏低` / `3 正常` / `4 充沛` / `5 爆棚`；
3. 可选训练备注输入框 + 开关「顺便保存/更新为基础分化计划」；
4. 主按钮 **「完成并保存」**（下方附小字 **「跳过评分直接保存」**，确保绝不卡住流程）；
5. 保存后展示简洁的本场训练总结（总容量、完成组数、新 PR 祝贺徽章——包括**绝对重量 PR**与首次突破的**综合推算 1RM PR**、本次涉及肌群迷你热力预览）。

#### D. PR 判定语义（[设计决策]）
- **绝对重量 PR**（`personalRecordsByExercise`）：训练中每次勾选完成有效组时，若 `set.weight`（kg）严格大于该动作历史已完成组最高重量，立即触发实时 PR 标识与 `heavyImpact` 震动；
- **综合推算 1RM PR**：在完练总结与数据中心，基于 `one_rm_calculator.dart` 计算本场动作的 `composite1Rm`，若超越该动作历史最高 `composite1Rm` 且未触发绝对重量 PR，则展示 **「新推算 1RM PR」** 徽章。

### 6.3 动作库与动图舞台（`ExerciseExplorerPage` & `ExerciseDetailSheet`）
- **全面覆盖器械**：针对 `exercises.json` 中已包含的 157 个绳索/龙门架、81 个杠杆固定器械、48 个史密斯、15 个雪橇/蹬腿机、15 个助力器械等，在筛选栏首屏突出常用器械标签，解决 GymMane 器械偏少痛点。
- **白底洁净动图舞台（解决 GIF 粗糙感）**：
  - 由于上游 GymVisual 180×180 GIF 均为纯白背景，直接放在深色卡片上会出现强烈白框锯齿。
  - 解决方案：统一设计 `ExerciseMediaStage` 组件——使用圆角 `18–22 dp` 纯白柔光衬垫（Light 模式下配极淡描边，Dark 模式下配微弱内发光柔和边框 + `padding: 8` 呼吸留白），让动图看起来像一张精致的「教学卡片」而非贴上去的粗糙图片；
  - 列表页展示静态 PNG 缩略图保障极速滚动，详情页/训练预览弹窗播放清晰循环 GIF（支持点击暂停/重播），并保留 `© Gym visual - https://gymvisual.com/` 署名与步骤说明、1RM 历史迷你图及「置顶为常用动作」开关。

### 6.4 数据中心与设置（`AnalyticsTabPage` & `SettingsPage`）
`数据` Tab 顶部采用分段胶囊切换三个子视图：
1. **日历与历史**：月历视图（训练日高亮圆点，按部位着色）+ 历史训练卡片（显示训练部位、总容量、组数、**睡眠/精力自评小徽章**）；支持点击查看/修改历史记录，以及左滑删除（保留已验证的立即移除状态防 Dismissible 树报错机制）。
2. **极限重量（1RM）中心**：
   - 动作选择器（常用已练动作排最前）；
   - **主展示卡（[设计决策]）**：以该动作的**历史巅峰推算 1RM（All-time Peak `composite1Rm`）** 作为核心大号等宽数字展示，同时在副标题明确列出**最近一次训练推算 1RM**（如 `最近 114.2 kg · 距巅峰 -2.2 kg`）、**置信区间**（如 `112 – 122 kg`）与**多组稳态修正徽章**（如 `+5.5 kg · 基于 5×12@80kg 多组稳态表现`）；
   - **五算法透明对照卡**：列表/条形对比 **Epley / Brzycki / Wathan / Lombardi / O'Conner**（同时显示单组基准值与多组修正后估算值，并标注各算法在当前次数区间的权重）；
   - **e1RM 历史趋势折线图**：按训练日绘制综合 1RM 变化曲线，直观看出力量真实增长。
3. **体重与趋势**：体重快速录入卡片 + 体重折线图（30 天 / 90 天 / 全部）+ 周训练容量柱状/折线图 + 绝对重量 PR 榜单。
4. **设置页**：主题切换（跟随系统/浅色/深色）、重量单位（kg/lb）、默认组间歇（30s 步进：30s–300s）、**休息结束提示方式**（仅耳机发声[默认，未连耳机自动降级仅震动] / 媒体通道自动 / 仅震动 / 静音，附「试听提示音」按钮并回显当前耳机连接状态）、JSON/CSV 备份导出与原子导入、关于与第三方归属。

---

## 7. 多算法 + 多组容量感知 1RM 估算引擎（精确规格）

模块路径：`lib/features/analytics/domain/one_rm_calculator.dart`（纯 Dart 领域逻辑，不依赖 Flutter/Android，100% 单元测试覆盖）。

### 7.1 有效组过滤与规范存储单位（[设计决策]）
- 仅纳入满足以下条件的训练组：`completed == true`、`setType != SetType.warmup`、`weight > 0`、`reps > 0`。
- **规范存储单位契约**：沿用并彻底统一现有 v1.0.5 契约——**`ExerciseSet.weight` 在存储层始终以千克（`kg`）持久化**（`WorkoutSession.totalVolume`、`personalRecordsByExercise`、`MuscleLoadAggregator` 均直接按 `kg` 计算）；`ExerciseSet.unit` 仅记录录入/展示单位偏好。因此新 `ActiveWorkoutPage` 在 `lb` 模式下保存时需将输入先换算为 `kg` 再写入 `weight`，而 `one_rm_calculator.dart` **直接将 `set.weight` 视为 `kg`**（绝不再乘以 `0.45359237`，彻底避免旧版 `lb` 历史记录被错误减半），仅在 UI 展示时按用户当前设置格式化为 `kg` 或 `lb`。
- 若单组 `reps == 1` 且无额外 RIR 且无多组补偿，所有公式直接返回 `weight`。

### 7.2 单组有效次数与五大经典公式
若用户在某组显式记录了 `rpe`（范围 `6.0 .. 10.0`），则显式保留次数 $\text{rir}_{\text{explicit}} = 10.0 - \text{rpe}$；否则 $\text{rir}_{\text{explicit}} = 0$。
定义单组有效次数：
$$r_1 = \text{clamp}(r + \text{rir}_{\text{explicit}},\; 1.0,\; 30.0)$$

给定重量 $w$ 与有效次数 $r_{\text{eff}}$（当 $r_{\text{eff}} \le 1.0$ 时各公式均直接返回 $w$）：
1. **Epley**：$w \cdot \left(1 + \frac{r_{\text{eff}}}{30}\right)$
2. **Brzycki**：$w \cdot \frac{36}{37 - \min(r_{\text{eff}}, 30)}$
3. **Wathan**：$\frac{100 \cdot w}{48.8 + 53.8 \cdot e^{-0.075 \cdot r_{\text{eff}}}}$
4. **Lombardi**：$w \cdot r_{\text{eff}}^{0.10}$
5. **O'Conner**：$w \cdot (1 + 0.025 \cdot r_{\text{eff}})$

### 7.3 次数区间动态权重（防止高次数下单一公式失真）
- **低次数力量区间（$r_{\text{eff}} \le 5$）**：Epley `0.25`、Brzycki `0.30`、Wathan `0.25`、Lombardi `0.10`、O'Conner `0.10`
- **中等增肌区间（$5 < r_{\text{eff}} \le 10$）**：Epley `0.25`、Brzycki `0.20`、Wathan `0.30`、Lombardi `0.125`、O'Conner `0.125`
- **高次数耐力/容量区间（$r_{\text{eff}} > 10$）**：Epley `0.25`、Brzycki `0.05`（高次数下 Brzycki 呈陡峭发散，大幅降权）、Wathan `0.35`、Lombardi `0.20`、O'Conner `0.15`

### 7.4 多组稳态能力补偿模型（解决 `1×12` vs `5×12` 不准的问题）
在**同一次训练（同一 `WorkoutSession`）**的同一个动作内：
1. **选定锚定组（Anchor Set）**：计算每组基于 $r_1$ 的单组加权综合 e1RM，选出最高值所在组作为锚定组（记为重量 $w_{\text{top}}$、次数 $r_{\text{top}}$、单组基准 `singleSetComposite1Rm`）。
2. **统计同场次高质量维持组数 $N_{\text{qual}}$**：统计该场训练中同一动作满足以下条件的已完成正式/递减/力竭组数量：
   - `weight >= 0.90 * w_top`
   - `reps >= max(1, (0.75 * r_top).floor())`
3. **计算隐含保留次数补偿 $\Delta r_{\text{sets}}$**：
   - 若 $N_{\text{qual}} \le 1$：$\Delta r_{\text{raw}} = 0$（单组无补偿）。
   - 若 $N_{\text{qual}} \ge 2$：采用自然对数边际递减曲线，避免高组数无限膨胀：
     $$\Delta r_{\text{raw}} = 1.45 \cdot \ln(N_{\text{qual}})$$
     （$N=2 \to +1.01$ 次，$N=3 \to +1.59$ 次，$N=4 \to +2.01$ 次，$N=5 \to +2.33$ 次，$N=6 \to +2.60$ 次）
   - **次数区间衰减因子 $\alpha$**：大重量低次数多组更接近真实力竭、保留空间略小：
     - $r_{\text{top}} \le 3 \implies \alpha = 0.70$
     - $4 \le r_{\text{top}} \le 7 \implies \alpha = 0.85$
     - $r_{\text{top}} \ge 8 \implies \alpha = 1.00$
   - **与显式 RPE 去重 + 上限保护**：若用户已在锚定组填了 RPE/RIR，不重复叠加估算保留次数：
     $$\Delta r_{\text{final}} = \max\!\left(0,\; \min(3.0,\; \alpha \cdot \Delta r_{\text{raw}}) - 0.75 \cdot \text{rir}_{\text{explicit}}\right)$$
     未填 RPE 时 $\Delta r_{\text{final}} = \min(3.0,\; \alpha \cdot \Delta r_{\text{raw}})$。
4. **最终综合输出**：
   - 修正后等效次数：$r_{\text{sustained}} = \text{clamp}(r_1 + \Delta r_{\text{final}},\; 1.0,\; 30.0)$；
   - 以 $(w_{\text{top}}, r_{\text{sustained}})$ 重新计算五种公式，并用 $r_{\text{sustained}}$ 所属区间的权重加权求和，得到 **`composite1Rm`**；
   - 同时返回：
     - `singleSetComposite1Rm`（未加多组补偿的单组综合基准）
     - `multiSetBonusKg = composite1Rm - singleSetComposite1Rm`
     - `qualifyingSetCount = N_qual`
     - `confidenceLow` / `confidenceHigh`（修正后五种公式中的最小值与最大值区间）
     - `formulaBreakdown`（包含 5 种算法各自的 `singleSetValue`、`adjustedValue` 与 `weight`）

### 7.5 核心测试向量验证（用户原例）
以 `80 kg` 杠铃卧推为例：
- **场景 A：`1 × 12 @ 80 kg`（未填 RPE）**
  - $N_{\text{qual}} = 1$，$\Delta r_{\text{final}} = 0$，$r_{\text{sustained}} = 12$
  - 单组各公式：Epley `112.0`、Brzycki `115.2`、Wathan `114.6`、Lombardi `102.6`、O'Conner `104.0`
  - 高次数权重下 `composite1Rm` ≈ **`110.9 kg`**（`multiSetBonusKg = 0.0 kg`）
- **场景 B：`5 × 12 @ 80 kg`（未填 RPE）**
  - $N_{\text{qual}} = 5$，$\alpha = 1.0$，$\Delta r_{\text{final}} = 1.45 \cdot \ln(5) \approx 2.333$，$r_{\text{sustained}} \approx 14.333$
  - 修正后各公式：Epley `118.2`、Brzycki `127.0`、Wathan `120.7`、Lombardi `104.4`、O'Conner `108.7`
  - 高次数权重下 `composite1Rm` ≈ **`116.4 kg`**（`multiSetBonusKg ≈ +5.5 kg`，相比单组稳健上调约 +5%，且不会受 Brzycki 发散牵引失真）

---

## 8. 组间歇倒计时与蓝牙耳机音频架构（Rest Timer & Headphone Audio）

### 8.1 Flutter 计时器控制层
- `RestTimerController`（Riverpod Notifier）采用**墙钟时间锚定（`endTimeUtc`）**驱动：`remaining = endTimeUtc.difference(now)`，App 切后台或锁屏恢复后依然绝对精确，不丢秒。
- 提供精确操作：`start(durationSeconds, exerciseId)`、`adjustSeconds(-30 | +30)`（`-30` 在剩余 `<= 30s` 时归零并立即触发休息结束；`+30` 上限 `600s`）、`setDuration(preset)`、`togglePause()`、`skip()`。

### 8.2 Android 原生蓝牙耳机音频通路（`MainActivity.kt` + `RestCuePlayer.kt` + `RestTimerForegroundService.kt`）
- **Channel 契约**：`MethodChannel("ironlog/audio")`：
  - `startRestTimer(endTimeEpochMs, alertMode, vibrate)`
  - `updateRestTimer(endTimeEpochMs)`
  - `cancelRestTimer()`
  - `playPreviewCue()`（供设置页试听耳机效果）
- **为什么确保走蓝牙耳机而不是外放**：
  1. **严禁使用通知默认铃声通道响铃**：Android `NotificationChannel` 的声音由系统根据音频策略路由，往往在手机响铃或部分 ROM 上同时外放。因此我们将休息倒计时通知渠道设为**纯静音低打扰常驻提示（`IMPORTANCE_LOW`, `setSound(null, null)`）**，仅用于保活与锁屏查看剩余秒数。
  2. **使用标准媒体流 + 瞬时压低焦点 + 耳机门控（[设计决策]）**：
     - 音频属性：`AudioAttributes.USAGE_MEDIA` + `AudioAttributes.CONTENT_TYPE_SONIFICATION`。Android 在连接蓝牙耳机（A2DP / LE Audio）或有线/USB 耳机时，会强制把 `USAGE_MEDIA` 路由至耳机；
     - **未连耳机防误外放门控**：在默认 `RestAlertMode.headphoneOnly` 模式下，播放前通过 `AudioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)` 检查是否存在外接耳机设备（`TYPE_BLUETOOTH_A2DP`、`TYPE_BLE_HEADSET`、`TYPE_WIRED_HEADSET`、`TYPE_WIRED_HEADPHONES`、`TYPE_USB_HEADSET`）；**若未连接任何耳机则跳过声音播放、仅触发震动**，彻底杜绝健身房蓝牙断开时外放尴尬。同时提供 `RestAlertMode.mediaAuto` 供在家无耳机训练的用户手动切换；
     - 播放前向 `AudioManager` 请求 `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`：正在听的音乐 App 会平滑降低音量（Ducking），提示音播完约 150ms 后立即 `abandonAudioFocusRequest`，音乐无缝恢复原音量；
     - **纯内存合成提示音（零音频资源体积）**：`RestCuePlayer.kt` 在内存用正弦波+汉宁窗（Hann Envelope）实时合成一段清脆悦耳的双音上扬提示音（例如 880 Hz → 1320 Hz，总长 ~450ms），通过 `AudioTrack`（`MODE_STATIC`）播放，延迟 < 10ms。
  3. **前台保活**：在 `AndroidManifest.xml` 中为 `RestTimerForegroundService` 声明 `FOREGROUND_SERVICE` 与 `FOREGROUND_SERVICE_MEDIA_PLAYBACK`（以及 `VIBRATE` 权限），仅在倒计时进行中启动，计时到达 0 或被跳过时立即停止服务并释放 `WakeLock`/Handler。
  4. **无头与测试安全**：Flutter 侧 `RestAudioService` 捕获 `MissingPluginException` / 平台异常并安全降级，绝不影响 `flutter test` 运行。

---

## 9. 数据模型演进与向后兼容（Data Model & Schema v2）

所有新字段均带 `@Default(...)` 或可空类型，不破坏既有 v1.0.5 Hive 盒与 JSON 导入文件：

| 模型 | 新增 / 调整字段 | 默认值 / 兼容性说明 |
| --- | --- | --- |
| `domain_enums.dart` | 新增 `SetType` (`working`, `warmup`, `drop`, `failure`)；新增 `RestAlertMode` (`headphoneOnly`, `mediaAuto`, `vibrateOnly`, `silent`) | 枚举均附 `@JsonValue` |
| `ExerciseSet` | 新增 `@Default(SetType.working) SetType setType` | 旧数据无此键时自动反序列化为 `SetType.working` |
| `WorkoutSession` | 新增 `int? sleepQuality`（1–5）、`int? energyLevel`（1–5）；`@Default(2) int schemaVersion` | 旧数据读入时自评字段为 `null`，不触发任何迁移失败 |
| `AppSettings` | 默认 `themeMode = 'system'`；新增 `int defaultRestSeconds = 90`、`RestAlertMode restAlertMode = RestAlertMode.headphoneOnly`、`bool restVibrationEnabled = true`、`List<String> pinnedExerciseIds = const []`、`Map<String, int> exerciseRestSeconds = const {}` | 读取旧配置中已有的 `'dark'` / `'light'` 保持尊重，缺省才用 `'system'`；动作置顶与个性化休息时长保存在 `AppSettings`（及备份 `settings` 中），不依赖易被快照覆盖的动作库副本 |
| `BackupBundle` | `BackupCodec.decodeJson` 兼容 `backupVersion` 为 `1` 或 `2` | 导出默认写入 `backupVersion: 1`（[设计决策]：保持与旧版校验兼容，新增字段作为可选 JSON 键随载体自动保留） |

---

## 10. 模块化工程结构（拆解 `dashboard_page.dart`）

```text
flutter_app/lib/
├── main.dart
├── app.dart
├── core/
│   ├── audio/              # rest_audio_service.dart (MethodChannel 桥接)
│   ├── export/             # backup_codec.dart, platform_export_service.dart
│   ├── models/             # Freezed 不可变模型 (v2 兼容扩展)
│   ├── notifications/      # notification_service.dart
│   ├── providers/          # repository_providers, settings_providers, export_providers...
│   ├── settings/           # app_settings.dart, settings_store.dart
│   ├── storage/            # repositories.dart, json_store.dart, app_storage_path.dart
│   ├── theme/              # app_theme.dart, app_colors.dart, app_typography.dart
│   └── ui/
│       ├── glass/          # iron_glass_surface.dart, glass_nav_bar.dart, glass_sheet.dart, glass_card.dart
│       └── motion/         # iron_springs.dart, pressable_scale.dart, spring_page_route.dart
└── features/
    ├── shell/              # app_shell_page.dart (4 Tab 容器 + 悬浮导航 + 全局悬浮休息胶囊)
    ├── home/               # home_page.dart + 快捷开练/最近摘要/体重迷你卡
    ├── heatmap/            # muscle_load_aggregator.dart, muscle_region.dart, 主题自适应 muscle_heatmap.dart
    ├── workout/
    │   ├── application/    # rest_timer_controller.dart, exercise_ranking.dart
    │   └── presentation/   # workout_tab_page, workout_setup_page, active_workout_page,
    │                       # widgets/{rest_timer_capsule, exercise_swap_sheet, post_workout_checkin_sheet, set_row_card}
    ├── exercises/          # exercise_catalog, dataset_loader, explorer_page, detail_sheet, media_stage, localization
    ├── analytics/
    │   ├── domain/         # one_rm_calculator.dart, personal_records.dart
    │   └── presentation/   # analytics_tab_page, history_calendar_section, one_rm_section, body_weight_trends_section
    └── settings/           # settings_page.dart
```

---

## 11. 分阶段交付与验证策略（Phased Delivery）

1. **阶段 1 — 基础底座与主题系统**：引入 `flutter_liquid_glasses`，搭建浅/深主题、`IronGlassSurface`（含降级路径）、弹簧动效原语，完成模型 v2 扩展与 Freezed 代码生成 + 兼容测试。
2. **阶段 2 — 领域引擎与音频通道**：实现 `one_rm_calculator.dart`（含全部测试向量）、`exercise_ranking.dart`、`RestTimerController`（`-30s/+30s`），以及 Android `RestCuePlayer.kt` + `RestTimerForegroundService.kt` + `MethodChannel("ironlog/audio")`。
3. **阶段 3 — Shell、首页热力图与动作库重构**：落地 4 Tab 悬浮玻璃导航、`HomePage`、主题自适应可跳转肌肉热力图、`ExerciseExplorerPage` 与白底工作台 GIF 舞台。
4. **阶段 4 — 实战训练流重构**：极简分化计划管理、常用置顶选动作页、`ActiveWorkoutPage`（组类型切换、`-30s/+30s` 悬浮休息胶囊、训练中替换动作）及完练睡眠/精力自评弹窗。
5. **阶段 5 — 数据中心与设置重构**：1RM 五算法对照与趋势页、日历与含睡眠/精力徽章的历史页、体重趋势与设置页（含耳机试听）。
6. **阶段 6 — 全面验证**：全量 `flutter analyze`（0 errors/warnings）、`flutter test --concurrency=1`（覆盖原 70 项 + 新增所有领域与交互测试）、Android Debug APK 编译与模拟/真机音频及 UI 验证。

---

## 12. 留给实施者的工程细节（Decisions Left to the Builder）

以下实现细节由实施阶段自行定夺，无需再次打断用户确认：
- 具体的卡片圆角像素（20–26 dp 范围内微调）、边距与渐变色停靠点；
- `RestCuePlayer.kt` 合成正弦波的采样率（如 44100 Hz）、精准频率（如 880 Hz / 1320 Hz）与汉宁窗包络时长；
- `flutter_liquid_glasses` 的 `GlassParams` 具体数值（折射高度、深度、色散强度），以实际 Android Impeller 真机/模拟器视觉通透度为准；
- 动作库详情页的文字步骤折叠方式与 `fl_chart` 折线图触摸 Tooltip 具体格式；
- 解决 `package:flutter/material.dart` 弃用提示的具体方式（迁移至推荐导入或统一封装导出）。
