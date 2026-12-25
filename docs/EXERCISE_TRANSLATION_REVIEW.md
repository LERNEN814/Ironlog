# IronLog 680 动作库中英文对照核对表

本表由当前内置 3D 动作库（`talktofit_exercises.json` + `exercise_names_zh.json` + `exercise_localization.dart`）自动导出，展示 App 实际显示的中文译名。

## 使用方式
- **快速浏览 / GitHub / Markdown 审阅**：直接查看本文件，按训练部位分组。
- **Excel / WPS 批量筛选与修改**：打开配套表格 [`docs/exercise_translation_review.csv`](exercise_translation_review.csv)（UTF-8 BOM 编码，Excel 打开不乱码），把想改的动作填到最后一列 **「修改后中文译名」**，保存后交给我即可一键回写同步到 App。

## 核对概览（自动预筛）
- **总动作数**：680 个（100% 已有中文译名）
- **中文译名重复**：0 组（标记为 `重名`，建议核对是否需补充器械/握距区分）
- **译名含较长英文残留**：1 个（标记为 `含英文`）
- **译名偏长（≥ 16 字）**：1 个（标记为 `偏长`，可精简为铁馆常用简称）

### 分部位统计
| 训练部位 | 动作数 |
|---|---:|
| 胸部 | 59 |
| 背部 | 107 |
| 肩部 | 91 |
| 大腿与臀部 | 201 |
| 小腿 | 23 |
| 上臂（二头/三头） | 67 |
| 前臂 | 20 |
| 核心与腰腹 | 73 |
| 有氧与体能 | 39 |

## 胸部（59）
| 序号 | 英文原名 | 当前中文译名 | 器械 | 目标肌群 | 标记 | clip_id |
|---:|---|---|---|---|---|---|
| 1 | Suspension Chest Fly | TRX吊带夹胸飞鸟 | TRX/悬吊带 | 胸大肌 · 腹肌 · 三角肌 |  | `suspension-chest-fly` |
| 2 | Suspension Chest Press | TRX吊带推胸 | TRX/悬吊带 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `suspension-chest-press` |
| 3 | Suspension Chest Stretch | TRX吊带胸拉伸 | TRX/悬吊带 | 胸大肌 · 三角肌 · 肱二头肌 |  | `suspension-chest-stretch` |
| 4 | Suspension Clock Press | TRX吊带时钟式推举 | TRX/悬吊带 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `suspension-clock-press` |
| 5 | Suspension Feet Elevated Push-Up | TRX吊带双脚垫高俯卧撑 | TRX/悬吊带 | 胸大肌 · 三角肌 · 肱三头肌 · 腹肌 |  | `suspension-feet-elevated-push-up` |
| 6 | Suspension Single Arm Chest Press | TRX吊带单侧臂推胸 | TRX/悬吊带 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 · 腹斜肌 |  | `suspension-single-arm-chest-press` |
| 7 | Suspension Single Leg Chest Press | TRX吊带单侧腿推胸 | TRX/悬吊带 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 · 臀肌 |  | `suspension-single-leg-chest-press` |
| 8 | Suspension Split Fly | TRX吊带分腿飞鸟 | TRX/悬吊带 | 胸大肌 · 腹肌 · 三角肌 |  | `suspension-split-fly` |
| 9 | Smith Machine Bench Press | 史密斯平板卧推 | 史密斯机 | 胸大肌 · 三角肌 · 肱三头肌 |  | `smith-machine-bench-press` |
| 10 | Smith Machine Decline Bench Press | 史密斯下斜卧推 | 史密斯机 | 胸大肌 · 肱三头肌 · 三角肌 |  | `smith-machine-decline-bench-press` |
| 11 | Smith Machine Incline Bench Press | 史密斯上斜卧推 | 史密斯机 | 胸大肌 · 三角肌 · 肱三头肌 |  | `smith-machine-incline-bench-press` |
| 12 | Dumbbell Bench Press | 哑铃卧推 | 哑铃 | 胸大肌 · 三角肌 · 肱三头肌 |  | `dumbbell-bench-press` |
| 13 | Dumbbell Chest Fly | 哑铃平板飞鸟 | 哑铃 | 胸大肌 · 三角肌 · 肱二头肌 |  | `dumbbell-chest-fly` |
| 14 | Dumbbell Decline Bench Press | 哑铃下斜卧推 | 哑铃 | 胸大肌 · 肱三头肌 · 三角肌 |  | `dumbbell-decline-bench-press` |
| 15 | Dumbbell Decline Chest Fly | 哑铃下斜夹胸飞鸟 | 哑铃 | 胸大肌 · 三角肌 · 肱二头肌 |  | `dumbbell-decline-chest-fly` |
| 16 | Dumbbell Incline Bench Press | 哑铃上斜卧推 | 哑铃 | 胸大肌 · 三角肌 · 肱三头肌 |  | `dumbbell-incline-bench-press` |
| 17 | Dumbbell Incline Chest Fly | 哑铃上斜飞鸟 | 哑铃 | 胸大肌 · 三角肌 · 肱二头肌 |  | `dumbbell-incline-chest-fly` |
| 18 | Dumbbell Single Arm Chest Press | 哑铃单侧臂推胸 | 哑铃 | 胸大肌 · 三角肌 · 肱三头肌 · 腹肌 |  | `dumbbell-single-arm-chest-press` |
| 19 | Incline Dumbbell Fly with Twist | 上斜哑铃飞鸟转体 | 哑铃 | 胸大肌 · 三角肌 · 肱二头肌 |  | `incline-dumbbell-fly-with-twist` |
| 20 | Neutral-Grip Dumbbell Bench Press | 对握握哑铃卧推 | 哑铃 | 胸大肌 · 肱三头肌 · 三角肌 |  | `neutral-grip-dumbbell-bench-press` |
| 21 | Kettlebell Bench Press | 壶铃卧推 | 壶铃 | 胸大肌 · 三角肌 · 肱三头肌 |  | `kettlebell-bench-press` |
| 22 | Kettlebell Incline Bench Press | 壶铃上斜卧推 | 壶铃 | 胸大肌 · 三角肌 · 肱三头肌 |  | `kettlebell-incline-bench-press` |
| 23 | Plyometric Kettlebell Push-Up | 增强式壶铃俯卧撑 | 壶铃 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `plyometric-kettlebell-push-up` |
| 24 | Decline Machine Chest Press | 固定器械下斜推胸 | 杠杆器械 | 胸大肌 · 肱三头肌 · 三角肌 |  | `decline-machine-chest-press` |
| 25 | Incline Machine Chest Press | 固定器械上斜推胸 | 杠杆器械 | 胸大肌 · 三角肌 · 肱三头肌 |  | `incline-machine-chest-press` |
| 26 | Lever Incline Single Arm Chest Press | 悍马机上斜单侧臂推胸 | 杠杆器械 | 胸大肌 · 三角肌 · 肱三头肌 · 腹肌 |  | `lever-incline-single-arm-chest-press` |
| 27 | Lever Lying Chest Press Plate Loaded | 悍马机仰卧推胸挂片式 | 杠杆器械 | 胸大肌 · 三角肌 · 肱三头肌 |  | `lever-lying-chest-press-plate-loaded` |
| 28 | Machine Chest Press | 固定器械坐姿推胸 | 杠杆器械 | 胸大肌 · 三角肌 · 肱三头肌 |  | `machine-chest-press` |
| 29 | Machine Pec Fly | 蝴蝶机夹胸 | 杠杆器械 | 胸大肌 · 三角肌 |  | `machine-pec-fly` |
| 30 | Barbell Bench Press | 杠铃卧推 | 杠铃 | 胸大肌 · 三角肌 · 肱三头肌 |  | `barbell-bench-press` |
| 31 | Barbell Incline Bench Press | 杠铃上斜卧推 | 杠铃 | 胸大肌 · 三角肌 · 肱三头肌 |  | `barbell-incline-bench-press` |
| 32 | Decline Barbell Bench Press | 下斜杠铃卧推 | 杠铃 | 胸大肌 · 肱三头肌 · 三角肌 |  | `decline-barbell-bench-press` |
| 33 | Reverse-Grip Barbell Bench Press | 反握握杠铃卧推 | 杠铃 | 胸大肌 · 肱三头肌 · 三角肌 |  | `reverse-grip-barbell-bench-press` |
| 34 | Wide-Grip Barbell Bench Press | 宽握杠铃卧推 | 杠铃 | 胸大肌 · 三角肌 · 肱三头肌 |  | `wide-grip-barbell-bench-press` |
| 35 | Stability Ball Feet Elevated Push-Up | 健身球球双脚垫高俯卧撑 | 瑜伽球 | 胸大肌 · 三角肌 · 腹肌 · 肱三头肌 |  | `stability-ball-feet-elevated-push-up` |
| 36 | Cable Bench Chest Fly | 绳索凳上夹胸飞鸟 | 绳索 | 胸大肌 · 三角肌 · 肱二头肌 |  | `cable-bench-chest-fly` |
| 37 | Cable Bench Press | 绳索 卧推 | 绳索 | 胸大肌 · 三角肌 · 肱三头肌 |  | `cable-bench-press` |
| 38 | Cable Chest Press | 绳索推胸 | 绳索 | 胸大肌 · 三角肌 · 肱三头肌 |  | `cable-chest-press` |
| 39 | Cable Decline Bench Press | 绳索下斜卧推 | 绳索 | 胸大肌 · 肱三头肌 · 三角肌 |  | `cable-decline-bench-press` |
| 40 | Cable High-to-Low Fly | 绳索高位至低位飞鸟 | 绳索 | 胸大肌 · 三角肌 |  | `cable-high-to-low-fly` |
| 41 | Cable Incline Bench Press | 绳索 上斜 卧推 | 绳索 | 胸大肌 · 三角肌 · 肱三头肌 |  | `cable-incline-bench-press` |
| 42 | Cable Low-to-High Fly | 绳索低位至高位飞鸟 | 绳索 | 胸大肌 · 三角肌 |  | `cable-low-to-high-fly` |
| 43 | Cable Pec Fly | 绳索蝴蝶机夹胸 | 绳索 | 胸大肌 · 三角肌 |  | `cable-pec-fly` |
| 44 | Cable Standing Single Arm Chest Press | 绳索站姿单侧臂推胸 | 绳索 | 胸大肌 · 三角肌 · 肱三头肌 · 腹肌 |  | `cable-standing-single-arm-chest-press` |
| 45 | Single-Arm Cable Fly | 单臂龙门架夹胸 | 绳索 | 胸大肌 · 三角肌 · 腹肌 |  | `single-arm-cable-fly` |
| 46 | Archer Push-Up | 弓箭手俯卧撑 | 自重 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `archer-push-up` |
| 47 | Bodyweight Elevated Push Up | 徒手垫高俯卧撑 | 自重 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `bodyweight-elevated-push-up` |
| 48 | Bodyweight Knee Push Ups | 徒手膝推向上 | 自重 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `bodyweight-knee-push-ups` |
| 49 | Decline Push Up | 下斜俯卧撑 | 自重 | 胸大肌 · 三角肌 · 肱三头肌 · 腹肌 |  | `decline-push-up` |
| 50 | Incline Push Up | 上斜俯卧撑 | 自重 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `incline-push-up` |
| 51 | Incline Push-Up Depth Jump | 上斜俯卧撑跳深跳 | 自重 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `incline-push-up-depth-jump` |
| 52 | Parallel Bar Dips | 双杠臂屈伸 | 自重 | 胸大肌 · 肱三头肌 · 三角肌 |  | `parallel-bar-dips` |
| 53 | Plyometric Push-Up Test | 增强式俯卧撑测试 | 自重 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `plyometric-push-up-test` |
| 54 | Push Up | 俯卧撑 | 自重 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `push-up` |
| 55 | Reverse Grip Incline Push-Up | 反握握上斜俯卧撑 | 自重 | 胸大肌 · 三角肌 · 肱三头肌 · 肱二头肌 |  | `reverse-grip-incline-push-up` |
| 56 | Standing Wall Shoulder Opening Stretch | 站姿靠墙肩打开拉伸 | 自重 | 胸大肌 · 三角肌 · 肱二头肌 |  | `standing-wall-shoulder-opening-stretch` |
| 57 | Wide Incline Push-Up | 宽上斜俯卧撑 | 自重 | 胸大肌 · 三角肌 · 肱三头肌 |  | `wide-incline-push-up` |
| 58 | Wide Push-Up | 宽俯卧撑 | 自重 | 胸大肌 · 三角肌 · 肱三头肌 · 腹肌 |  | `wide-push-up` |
| 59 | Medicine Ball Throw | 药球球抛球 | 药球 | 胸大肌 · 肱三头肌 · 三角肌 · 腹肌 · 背阔肌 |  | `medicine-ball-throw` |

## 背部（107）
| 序号 | 英文原名 | 当前中文译名 | 器械 | 目标肌群 | 标记 | clip_id |
|---:|---|---|---|---|---|---|
| 60 | Suspension I Raise | TRX吊带I字平举 | TRX/悬吊带 | 斜方肌 · 背阔肌 · 三角肌后束 · 腹肌 |  | `suspension-i-raise` |
| 61 | Suspension Inverted Row | TRX吊带反向划船 | TRX/悬吊带 | 背阔肌 · 三角肌后束 · 肱二头肌 · 腹肌 |  | `suspension-inverted-row` |
| 62 | Suspension Power Pull | TRX吊带爆发拉 | TRX/悬吊带 | 背阔肌 · 腹斜肌 · 三角肌 · 三角肌后束 · 腹肌 · 肱二头肌 |  | `suspension-power-pull` |
| 63 | Suspension Row | TRX吊带划船 | TRX/悬吊带 | 背阔肌 · 三角肌后束 · 肱二头肌 · 腹肌 |  | `suspension-row` |
| 64 | Suspension Single Arm Row | TRX吊带单侧臂划船 | TRX/悬吊带 | 背阔肌 · 三角肌后束 · 肱二头肌 · 腹肌 · 腹斜肌 |  | `suspension-single-arm-row` |
| 65 | Trap Bar Shrug | 六角杠单杠耸肩 | 六角杠铃 | 斜方肌 · 背阔肌 · 前臂 |  | `trap-bar-shrug` |
| 66 | Smith Machine Bent-Over Row | 史密斯俯身划船 | 史密斯机 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `smith-machine-bent-over-row` |
| 67 | Smith Machine Standing Shrugs | 史密斯站姿耸肩 | 史密斯机 | 斜方肌 · 背阔肌 · 前臂 |  | `smith-machine-standing-shrugs` |
| 68 | Chest-Supported Dumbbell Row | 胸托哑铃划船 | 哑铃 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `chest-supported-dumbbell-row` |
| 69 | Dumbbell Back Extension | 哑铃山羊挺身 | 哑铃 | 下背部 · 臀肌 · 腘绳肌 |  | `dumbbell-back-extension` |
| 70 | Dumbbell Incline Row (Elbows In) | 哑铃上斜划船肘部内收 | 哑铃 | 背阔肌 · 肱二头肌 · 三角肌后束 |  | `dumbbell-incline-row-elbows-in` |
| 71 | Dumbbell Pullover | 哑铃仰卧直臂上拉 | 哑铃 | 背阔肌 · 胸大肌 · 肱三头肌 |  | `dumbbell-pullover` |
| 72 | Dumbbell Row Bilateral | 哑铃划船双侧 | 哑铃 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `dumbbell-row-bilateral` |
| 73 | Dumbbell Row Unilateral | 哑铃划船单侧 | 哑铃 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `dumbbell-row-unilateral` |
| 74 | Dumbbell Seated Shrug | 哑铃坐姿耸肩 | 哑铃 | 斜方肌 · 背阔肌 · 前臂 |  | `dumbbell-seated-shrug` |
| 75 | Dumbbell Shrug | 哑铃耸肩 | 哑铃 | 斜方肌 · 背阔肌 · 前臂 |  | `dumbbell-shrug` |
| 76 | Dumbbell Single Arm Row | 哑铃单臂俯身划船 | 哑铃 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `dumbbell-single-arm-row` |
| 77 | Dumbbell Superman | 哑铃超人式挺身 | 哑铃 | 下背部 · 臀肌 · 背阔肌 · 腘绳肌 · 三角肌后束 |  | `dumbbell-superman` |
| 78 | Kettlebell Gorilla Row | 壶铃大猩猩划船 | 壶铃 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 · 腹肌 |  | `kettlebell-gorilla-row` |
| 79 | Kettlebell Renegade Rows | 壶铃叛徒式划船 | 壶铃 | 背阔肌 · 腹肌 · 肱二头肌 · 三角肌后束 · 肱三头肌 |  | `kettlebell-renegade-rows` |
| 80 | Kettlebell Row | 壶铃划船 | 壶铃 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `kettlebell-row` |
| 81 | Kettlebell Row (Single) | 壶铃划船单侧 | 壶铃 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `kettlebell-row-single` |
| 82 | Kettlebell Shrug | 壶铃耸肩 | 壶铃 | 斜方肌 · 背阔肌 · 前臂 |  | `kettlebell-shrug` |
| 83 | Kettlebell Single Arm Row | 壶铃单侧臂划船 | 壶铃 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `kettlebell-single-arm-row` |
| 84 | Band Assisted Pull-Up | 弹力带 辅助 引体向上 | 弹力带 | 背阔肌 · 肱二头肌 · 前臂 · 三角肌后束 · 斜方肌 |  | `band-assisted-pull-up` |
| 85 | Band Pullover | 弹力带直臂上拉 | 弹力带 | 背阔肌 · 腹肌 · 肱三头肌 |  | `band-pullover` |
| 86 | Band Row | 弹力带划船 | 弹力带 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `band-row` |
| 87 | Band Shrug | 弹力带 耸肩 | 弹力带 | 斜方肌 · 背阔肌 · 前臂 |  | `band-shrug` |
| 88 | Machine 45 Degree Back Extension | 45度罗马椅挺身 | 杠杆器械 | 下背部 · 臀肌 · 腘绳肌 |  | `machine-45-degree-back-extension` |
| 89 | Machine Assisted Pull Up | 器械助力引体向上 | 杠杆器械 | 背阔肌 · 肱二头肌 · 前臂 · 三角肌后束 · 斜方肌 |  | `machine-assisted-pull-up` |
| 90 | Machine Back Extension | 器械山羊挺身 | 杠杆器械 | 下背部 · 臀肌 · 腘绳肌 |  | `machine-back-extension` |
| 91 | Machine Lat Pullover | 固定器械直臂下拉 | 杠杆器械 | 背阔肌 · 胸大肌 · 肱三头肌 |  | `machine-lat-pullover` |
| 92 | Machine Neutral Row | 固定器械对握划船 | 杠杆器械 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `machine-neutral-row` |
| 93 | Machine Plate Loaded T Bar Row | 挂片式T杆划船 | 杠杆器械 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `machine-plate-loaded-t-bar-row` |
| 94 | Machine Underhand Row | 固定器械反握划船 | 杠杆器械 | 背阔肌 · 肱二头肌 · 三角肌后束 |  | `machine-underhand-row` |
| 95 | Standing Calf Raise Machine Shrug | 站姿提踵器械耸肩 | 杠杆器械 | 斜方肌 · 背阔肌 |  | `standing-calf-raise-machine-shrug` |
| 96 | Barbell Behind The Back 30 Degree Shrug | 杠铃颈后背30度耸肩 | 杠铃 | 斜方肌 · 背阔肌 · 三角肌后束 |  | `barbell-behind-the-back-30-degree-shrug` |
| 97 | Barbell Bent Over Row | 杠铃俯身划船 | 杠铃 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `barbell-bent-over-row` |
| 98 | Barbell Bent Over Row - Overhand | 杠铃俯身划船正握 | 杠铃 | 背阔肌 · 三角肌后束 · 斜方肌 · 肱二头肌 · 下背部 |  | `barbell-bent-over-row-overhand` |
| 99 | Barbell Pullover | 杠铃 上拉 | 杠铃 | 背阔肌 · 胸大肌 · 肱三头肌 |  | `barbell-pullover` |
| 100 | Barbell Rack Pull | 杠铃 架 拉 | 杠铃 | 下背部 · 臀肌 · 腘绳肌 · 斜方肌 · 背阔肌 · 前臂 |  | `barbell-rack-pull` |
| 101 | Barbell Shrug | 杠铃耸肩 | 杠铃 | 斜方肌 · 背阔肌 · 前臂 |  | `barbell-shrug` |
| 102 | Barbell Spinal Jefferson Curl | 杠铃脊柱杰斐逊弯举 | 杠铃 | 下背部 · 腘绳肌 · 臀肌 · 腹肌 |  | `barbell-spinal-jefferson-curl` |
| 103 | Bodyweight Spinal Jefferson Curl | 徒手脊柱杰斐逊弯举 | 杠铃 | 下背部 · 腘绳肌 · 臀肌 · 腹肌 |  | `bodyweight-spinal-jefferson-curl` |
| 104 | Dumbbell Spinal Jefferson Curl | 哑铃脊柱杰斐逊弯举 | 杠铃 | 下背部 · 腘绳肌 · 臀肌 · 腹肌 |  | `dumbbell-spinal-jefferson-curl` |
| 105 | Kettlebell Spinal Jefferson Curl | 壶铃脊柱杰斐逊弯举 | 杠铃 | 下背部 · 腘绳肌 · 臀肌 · 腹肌 |  | `kettlebell-spinal-jefferson-curl` |
| 106 | Lying Cambered Barbell Row | 仰卧弧形杠杠铃划船 | 杠铃 | 背阔肌 · 三角肌后束 · 斜方肌 · 肱二头肌 |  | `lying-cambered-barbell-row` |
| 107 | Pendlay Row | 潘德雷划船 | 杠铃 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `pendlay-row` |
| 108 | Snatch-Grip High Pull | 抓举握高拉 | 杠铃 | 斜方肌 · 臀肌 · 三角肌 · 背阔肌 · 腘绳肌 · 股四头肌 · 小腿 |  | `snatch-grip-high-pull` |
| 109 | Underhand Barbell Row | 反握杠铃划船 | 杠铃 | 背阔肌 · 肱二头肌 · 三角肌后束 · 下背部 |  | `underhand-barbell-row` |
| 110 | Band Kneeling Pulldown | 弹力带跪姿下拉 | 绳索 | 背阔肌 · 肱二头肌 · 三角肌后束 · 前臂 · 斜方肌 |  | `band-kneeling-pulldown` |
| 111 | Band Seated Pulldown | 弹力带坐姿下拉 | 绳索 | 背阔肌 · 肱二头肌 · 三角肌后束 · 前臂 · 斜方肌 |  | `band-seated-pulldown` |
| 112 | Cable 30 Degree Shrug | 绳索30度耸肩 | 绳索 | 斜方肌 · 背阔肌 · 三角肌后束 |  | `cable-30-degree-shrug` |
| 113 | Cable Rope Pullover | 绳索直臂上拉 | 绳索 | 背阔肌 · 肱三头肌 · 胸大肌 · 三角肌后束 · 腹肌 |  | `cable-rope-pullover` |
| 114 | Cable Row Bar Standing Row | 绳索划船单杠站姿划船 | 绳索 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `cable-row-bar-standing-row` |
| 115 | Cable Seated Single Arm Row | 坐姿单臂绳索划船 | 绳索 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `cable-seated-single-arm-row` |
| 116 | Cable Single Arm High Row Bench Supported | 绳索单侧臂高位划船凳上支撑 | 绳索 | 背阔肌 · 三角肌后束 · 肱二头肌 |  | `cable-single-arm-high-row-bench-supported` |
| 117 | Cable Single Arm Neutral Grip Row | 绳索单侧臂对握握划船 | 绳索 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `cable-single-arm-neutral-grip-row` |
| 118 | Cable Single Arm Underhand Grip Row | 绳索单侧臂反握握划船 | 绳索 | 背阔肌 · 肱二头肌 · 三角肌后束 |  | `cable-single-arm-underhand-grip-row` |
| 119 | Cable Supinating Row | 绳索旋外划船 | 绳索 | 背阔肌 · 肱二头肌 · 三角肌后束 · 斜方肌 · 下背部 |  | `cable-supinating-row` |
| 120 | Lat Pulldown | 高位下拉 | 绳索 | 背阔肌 · 肱二头肌 · 三角肌后束 · 前臂 · 斜方肌 |  | `lat-pulldown` |
| 121 | Lever Lateral Wide Pulldown | 宽握悍马机下拉 | 绳索 | 背阔肌 · 三角肌后束 · 肱二头肌 |  | `lever-lateral-wide-pulldown` |
| 122 | Machine Pulldown | 固定器械下拉 | 绳索 | 背阔肌 · 肱二头肌 · 三角肌后束 · 前臂 · 斜方肌 |  | `machine-pulldown` |
| 123 | Machine Seated Cable Row | 坐姿绳索划船 | 绳索 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `machine-seated-cable-row` |
| 124 | Narrow Pulldown | 窄握高位下拉 | 绳索 | 背阔肌 · 肱二头肌 · 前臂 |  | `narrow-pulldown` |
| 125 | Neutral-Grip Lat Pulldown | 对握高位下拉 | 绳索 | 背阔肌 · 肱二头肌 · 前臂 |  | `neutral-grip-lat-pulldown` |
| 126 | Single-Arm Lat Pulldown | 单臂高位下拉 | 绳索 | 背阔肌 · 肱二头肌 · 腹肌 |  | `single-arm-lat-pulldown` |
| 127 | Straight-Arm Lat Pulldown | 绳索直臂下压 | 绳索 | 背阔肌 · 肱三头肌 · 胸大肌 · 三角肌后束 · 腹肌 |  | `straight-arm-lat-pulldown` |
| 128 | Wide-Grip Lat Pulldown | 宽握高位下拉 | 绳索 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 |  | `wide-grip-lat-pulldown` |
| 129 | Wide-Grip Seated Cable Row | 宽握坐姿绳索划船 | 绳索 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 |  | `wide-grip-seated-cable-row` |
| 130 | Back Extension | 山羊挺身 | 自重 | 下背部 · 臀肌 · 腘绳肌 |  | `back-extension` |
| 131 | Backpack Row | 背包负重划船 | 自重 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `backpack-row` |
| 132 | Chest-Supported T-Bar Row | 胸托T杆划船 | 自重 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `chest-supported-t-bar-row` |
| 133 | Chin Ups | 下巴向上 | 自重 | 背阔肌 · 肱二头肌 · 前臂 · 胸大肌 |  | `chin-ups` |
| 134 | Foot Assisted Pull-Up | 脚助力引体向上 | 自重 | 背阔肌 · 肱二头肌 · 前臂 · 三角肌后束 · 斜方肌 · 股四头肌 |  | `foot-assisted-pull-up` |
| 135 | Front Raise and Pullover | 前平举接直臂上拉 | 自重 | 背阔肌 · 胸大肌 · 三角肌 |  | `front-raise-and-pullover` |
| 136 | Hammer Strength High Row | 锤式悍马机高位划船 | 自重 | 背阔肌 · 三角肌后束 · 肱二头肌 |  | `hammer-strength-high-row` |
| 137 | Hammer Strength Iso-Lateral Row | 锤式悍马机静力侧向划船 | 自重 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `hammer-strength-iso-lateral-row` |
| 138 | Hammer Strength Single Arm High Row | 锤式悍马机单侧臂高位划船 | 自重 | 背阔肌 · 三角肌后束 · 肱二头肌 |  | `hammer-strength-single-arm-high-row` |
| 139 | Hammer Strength Single Arm Iso Lateral Row | 锤式悍马机单侧臂静力侧向划船 | 自重 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `hammer-strength-single-arm-iso-lateral-row` |
| 140 | Inverted Row | 变式 划船 | 自重 | 背阔肌 · 三角肌后束 · 肱二头肌 · 腹肌 |  | `inverted-row` |
| 141 | L-Sit Pull-Up | L坐引体向上 | 自重 | 背阔肌 · 肱二头肌 · 腹肌 · 前臂 · 三角肌后束 · 斜方肌 |  | `l-sit-pull-up` |
| 142 | Landmine T Bar Rows | 地雷管T字单杠划船 | 自重 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `landmine-t-bar-rows` |
| 143 | Meadows Row | 梅多斯单臂划船 | 自重 | 背阔肌 · 三角肌后束 · 斜方肌 · 肱二头肌 |  | `meadows-row` |
| 144 | Muscle Up | 肌肉 变式 | 自重 | 背阔肌 · 肱三头肌 · 胸大肌 · 肱二头肌 · 腹肌 |  | `muscle-up` |
| 145 | Neck Curl | 颈部弯举 | 自重 | 斜方肌 |  | `neck-curl` |
| 146 | Neck Extension | 颈部伸展 | 自重 | 斜方肌 · 背阔肌 |  | `neck-extension` |
| 147 | Neutral-Grip Pull-Up | 对握引体向上 | 自重 | 背阔肌 · 肱二头肌 · 前臂 |  | `neutral-grip-pull-up` |
| 148 | Prone Press Up Spinal Extension | 俯卧推举向上脊柱伸展 | 自重 | 下背部 · 肱三头肌 · 腹肌 |  | `prone-press-up-spinal-extension` |
| 149 | Prone Y T Raises | 俯卧Y字T字平举 | 自重 | 斜方肌 · 三角肌后束 · 背阔肌 |  | `prone-y-t-raises` |
| 150 | Pull Ups | 拉向上 | 自重 | 背阔肌 · 肱二头肌 · 前臂 · 三角肌后束 · 斜方肌 |  | `pull-ups` |
| 151 | Scapular Pull-Up | 变式 引体向上 | 自重 | 背阔肌 · 斜方肌 |  | `scapular-pull-up` |
| 152 | Seal Row | 海豹划船 | 自重 | 背阔肌 · 三角肌后束 · 斜方肌 · 肱二头肌 |  | `seal-row` |
| 153 | Seated Chin Tuck Neck Retraction | 坐姿下巴收膝颈部后缩 | 自重 | 斜方肌 · 背阔肌 |  | `seated-chin-tuck-neck-retraction` |
| 154 | Seated Lateral Neck Flexion Hold | 坐姿侧向颈部屈曲静力保持 | 自重 | 斜方肌 |  | `seated-lateral-neck-flexion-hold` |
| 155 | Seated Pelvic Tilt Anterior Posterior | 坐姿骨盆倾转前倾后倾 | 自重 | 下背部 · 腹肌 |  | `seated-pelvic-tilt-anterior-posterior` |
| 156 | Seated Shoulder Rolls Scapular Retraction | 坐姿肩滚动肩胛后缩 | 自重 | 斜方肌 · 背阔肌 |  | `seated-shoulder-rolls-scapular-retraction` |
| 157 | Seated Thoracic Extension Chest Opener | 坐姿胸椎伸展胸打开 | 自重 | 背阔肌 · 胸大肌 · 下背部 |  | `seated-thoracic-extension-chest-opener` |
| 158 | Single-Arm Landmine Row | 单侧臂地雷管划船 | 自重 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `single-arm-landmine-row` |
| 159 | Straight Bar Bench Mid Row | 直单杠凳上中段划船 | 自重 | 背阔肌 · 三角肌后束 · 肱二头肌 · 斜方肌 · 下背部 |  | `straight-bar-bench-mid-row` |
| 160 | Supermans | 超人挺身 | 自重 | 下背部 · 臀肌 · 背阔肌 · 腘绳肌 · 三角肌后束 |  | `supermans` |
| 161 | Supine Overhead Shoulder Flexion Test | 仰卧过头肩屈曲测试 | 自重 | 背阔肌 · 三角肌 · 斜方肌 |  | `supine-overhead-shoulder-flexion-test` |
| 162 | Thoracic Extension over Foam Roller | 胸椎伸展上方泡沫轴滚轴 | 自重 | 下背部 · 背阔肌 · 胸大肌 |  | `thoracic-extension-over-foam-roller` |
| 163 | Towel Doorframe Row | 毛巾门框划船 | 自重 | 背阔肌 · 肱二头肌 · 三角肌后束 · 前臂 |  | `towel-doorframe-row` |
| 164 | Weighted Pull Ups | 负重拉向上 | 自重 | 背阔肌 · 肱二头肌 · 前臂 · 三角肌后束 · 斜方肌 |  | `weighted-pull-ups` |
| 165 | Wide-Grip Pull-Up | 宽握引体向上 | 自重 | 背阔肌 · 肱二头肌 · 三角肌后束 · 前臂 · 斜方肌 |  | `wide-grip-pull-up` |
| 166 | Yates Row | 耶茨反握划船 | 自重 | 背阔肌 · 肱二头肌 · 斜方肌 · 下背部 |  | `yates-row` |

## 肩部（91）
| 序号 | 英文原名 | 当前中文译名 | 器械 | 目标肌群 | 标记 | clip_id |
|---:|---|---|---|---|---|---|
| 167 | EZ Bar Upright Row | EZ曲杆单杠直立划船 | EZ杠铃 | 三角肌 · 斜方肌 · 肱二头肌 |  | `ez-bar-upright-row` |
| 168 | Suspension Inverted Shoulder Press | TRX吊带倒立/反向推肩 | TRX/悬吊带 | 三角肌 · 肱三头肌 · 腹肌 · 斜方肌 |  | `suspension-inverted-shoulder-press` |
| 169 | Suspension Shoulder Scarecrow | TRX吊带肩稻草人外旋 | TRX/悬吊带 | 三角肌后束 · 背阔肌 · 斜方肌 · 腹肌 |  | `suspension-shoulder-scarecrow` |
| 170 | Suspension T Fly | TRX吊带T字飞鸟 | TRX/悬吊带 | 三角肌后束 · 背阔肌 · 斜方肌 · 腹肌 |  | `suspension-t-fly` |
| 171 | Suspension W Fly | TRX吊带W字飞鸟 | TRX/悬吊带 | 三角肌后束 · 背阔肌 · 斜方肌 · 腹肌 |  | `suspension-w-fly` |
| 172 | Suspension Y Raise | TRX吊带Y字平举 | TRX/悬吊带 | 三角肌后束 · 背阔肌 · 斜方肌 · 腹肌 |  | `suspension-y-raise` |
| 173 | Smith Machine Seated Overhead Press | 史密斯坐姿推肩 | 史密斯机 | 三角肌 · 肱三头肌 · 斜方肌 |  | `smith-machine-seated-overhead-press` |
| 174 | Smith Machine Single Arm Shoulder Press Seated Side On | 史密斯单侧臂推肩坐姿侧向 | 史密斯机 | 三角肌 · 肱三头肌 · 腹肌 |  | `smith-machine-single-arm-shoulder-press-seated-side-on` |
| 175 | Dumbbell Front Raise | 哑铃 前平举 | 哑铃 | 三角肌 · 胸大肌 |  | `dumbbell-front-raise` |
| 176 | Dumbbell Halo | 哑铃绕头光环 | 哑铃 | 三角肌 · 腹肌 · 肱三头肌 · 背阔肌 |  | `dumbbell-halo` |
| 177 | Dumbbell Incline Front Raise | 哑铃上斜前平举 | 哑铃 | 三角肌 · 背阔肌 |  | `dumbbell-incline-front-raise` |
| 178 | Dumbbell Lateral Raise | 哑铃侧平举 | 哑铃 | 三角肌 · 斜方肌 |  | `dumbbell-lateral-raise` |
| 179 | Dumbbell Laying Reverse Fly | 哑铃俯卧反向飞鸟 | 哑铃 | 三角肌后束 · 背阔肌 · 斜方肌 · 三角肌 |  | `dumbbell-laying-reverse-fly` |
| 180 | Dumbbell Lying Single Arm Rear Lateral Raise | 哑铃仰卧单侧臂后束侧平举 | 哑铃 | 三角肌后束 · 背阔肌 · 三角肌 |  | `dumbbell-lying-single-arm-rear-lateral-raise` |
| 181 | Dumbbell Neutral High Incline Bench Press | 哑铃对握高位上斜卧推 | 哑铃 | 三角肌 · 胸大肌 · 肱三头肌 |  | `dumbbell-neutral-high-incline-bench-press` |
| 182 | Dumbbell Push Press | 哑铃 推 推举 | 哑铃 | 三角肌 · 肱三头肌 · 股四头肌 · 臀肌 |  | `dumbbell-push-press` |
| 183 | Dumbbell Rear Delt Fly | 哑铃俯身后束飞鸟 | 哑铃 | 三角肌后束 · 背阔肌 · 斜方肌 · 三角肌 |  | `dumbbell-rear-delt-fly` |
| 184 | Dumbbell Seated Full Lateral Raise | 哑铃坐姿全程侧平举 | 哑铃 | 三角肌 · 斜方肌 |  | `dumbbell-seated-full-lateral-raise` |
| 185 | Dumbbell Seated Lateral Raises | 哑铃坐姿侧平举 | 哑铃 | 三角肌 · 斜方肌 |  | `dumbbell-seated-lateral-raises` |
| 186 | Dumbbell Seated Overhead Press | 哑铃坐姿推举 | 哑铃 | 三角肌 · 肱三头肌 · 斜方肌 |  | `dumbbell-seated-overhead-press` |
| 187 | Dumbbell Seated Rear Delt Fly | 哑铃坐姿后束飞鸟 | 哑铃 | 三角肌后束 · 背阔肌 · 斜方肌 · 三角肌 |  | `dumbbell-seated-rear-delt-fly` |
| 188 | Dumbbell Single Arm Neutral Overhead Press | 哑铃单侧臂对握过头推举 | 哑铃 | 三角肌 · 肱三头肌 · 斜方肌 · 腹斜肌 |  | `dumbbell-single-arm-neutral-overhead-press` |
| 189 | Dumbbell Single Arm Upright Row | 哑铃单侧臂直立划船 | 哑铃 | 三角肌 · 斜方肌 · 肱二头肌 |  | `dumbbell-single-arm-upright-row` |
| 190 | Dumbbell Turkish Get-Up | 哑铃土耳其起立 | 哑铃 | 三角肌 · 腹肌 · 臀肌 · 股四头肌 · 腹斜肌 · 肱三头肌 |  | `dumbbell-turkish-get-up` |
| 191 | Dumbbell Upright Row | 哑铃 变式 划船 | 哑铃 | 三角肌 · 斜方肌 · 肱二头肌 |  | `dumbbell-upright-row` |
| 192 | Leaning Single Arm Dumbbell Lateral Raise | 斜身单侧臂哑铃侧平举 | 哑铃 | 三角肌 · 斜方肌 |  | `leaning-single-arm-dumbbell-lateral-raise` |
| 193 | Single-Arm Dumbbell Overhead Press | 单侧臂哑铃过头推举 | 哑铃 | 三角肌 · 肱三头肌 · 斜方肌 · 腹斜肌 |  | `single-arm-dumbbell-overhead-press` |
| 194 | Standing Alternating Dumbbell Overhead Press | 站姿交替哑铃过头推举 | 哑铃 | 三角肌 · 肱三头肌 · 斜方肌 |  | `standing-alternating-dumbbell-overhead-press` |
| 195 | Standing Dumbbell Overhead Press | 哑铃站姿推举 | 哑铃 | 三角肌 · 肱三头肌 · 斜方肌 |  | `standing-dumbbell-overhead-press` |
| 196 | Standing Neutral Grip Dumbbell Overhead Press | 站姿对握握哑铃过头推举 | 哑铃 | 三角肌 · 肱三头肌 · 斜方肌 |  | `standing-neutral-grip-dumbbell-overhead-press` |
| 197 | Kettlebell Front Raise | 壶铃前平举 | 壶铃 | 三角肌 · 胸大肌 |  | `kettlebell-front-raise` |
| 198 | Kettlebell Halo | 壶铃绕头光环 | 壶铃 | 三角肌 · 腹肌 · 肱三头肌 · 背阔肌 |  | `kettlebell-halo` |
| 199 | Kettlebell Push Press | 壶铃借力推举 | 壶铃 | 三角肌 · 肱三头肌 · 股四头肌 · 臀肌 |  | `kettlebell-push-press` |
| 200 | Kettlebell Seated Overhead Press | 壶铃坐姿过头推举 | 壶铃 | 三角肌 · 肱三头肌 · 斜方肌 |  | `kettlebell-seated-overhead-press` |
| 201 | Kettlebell Turkish Get-Up | 壶铃土耳其起立 | 壶铃 | 三角肌 · 腹肌 · 臀肌 · 股四头肌 · 腹斜肌 · 肱三头肌 |  | `kettlebell-turkish-get-up` |
| 202 | Single Arm Kettlebell Military Press to Side | 单侧臂壶铃军姿推举至侧向 | 壶铃 | 三角肌 · 肱三头肌 · 腹斜肌 · 斜方肌 |  | `single-arm-kettlebell-military-press-to-side` |
| 203 | Two Arm Kettlebell Military Press | 双臂壶铃军姿推举 | 壶铃 | 三角肌 · 肱三头肌 · 斜方肌 |  | `two-arm-kettlebell-military-press` |
| 204 | Band External Rotation | 弹力带外旋旋转 | 弹力带 | 三角肌后束 · 背阔肌 |  | `band-external-rotation` |
| 205 | Band Internal Rotation Endurance Test | 弹力带内旋旋转耐力测试 | 弹力带 | 三角肌 · 胸大肌 · 背阔肌 |  | `band-internal-rotation-endurance-test` |
| 206 | Band Lateral Raise | 弹力带侧平举 | 弹力带 | 三角肌 · 斜方肌 |  | `band-lateral-raise` |
| 207 | Band Overhead Press | 弹力带过头推举 | 弹力带 | 三角肌 · 肱三头肌 · 斜方肌 |  | `band-overhead-press` |
| 208 | Band Shoulder Dislocates | 弹力带肩绕肩 | 弹力带 | 三角肌 · 三角肌后束 · 胸大肌 · 背阔肌 |  | `band-shoulder-dislocates` |
| 209 | Band Single Arm Lateral Raise | 弹力带单侧臂侧平举 | 弹力带 | 三角肌 · 斜方肌 |  | `band-single-arm-lateral-raise` |
| 210 | Machine Lateral Raise | 固定器械侧平举 | 杠杆器械 | 三角肌 · 斜方肌 |  | `machine-lateral-raise` |
| 211 | Machine Plate Loaded Front Military Press | 挂片式前置推肩机 | 杠杆器械 | 三角肌 · 肱三头肌 · 斜方肌 |  | `machine-plate-loaded-front-military-press` |
| 212 | Reverse Pec Deck | 蝴蝶机反向飞鸟 | 杠杆器械 | 三角肌后束 · 背阔肌 · 斜方肌 |  | `reverse-pec-deck` |
| 213 | Selectorized Overhead Press Machine | 固定器械坐姿推肩 | 杠杆器械 | 三角肌 · 肱三头肌 · 斜方肌 |  | `selectorized-overhead-press-machine` |
| 214 | Barbell Front Raise | 杠铃 前平举 | 杠铃 | 三角肌 · 胸大肌 |  | `barbell-front-raise` |
| 215 | Barbell High Incline Bench Press | 杠铃高位上斜卧推 | 杠铃 | 三角肌 · 胸大肌 · 肱三头肌 |  | `barbell-high-incline-bench-press` |
| 216 | Barbell Overhead Press | 杠铃站姿推举 | 杠铃 | 三角肌 · 肱三头肌 · 斜方肌 |  | `barbell-overhead-press` |
| 217 | Barbell Rear Delt Row | 杠铃俯身后束划船 | 杠铃 | 三角肌后束 · 背阔肌 · 斜方肌 · 肱二头肌 · 下背部 |  | `barbell-rear-delt-row` |
| 218 | Barbell Upright Row | 杠铃直立划船 | 杠铃 | 三角肌 · 斜方肌 · 肱二头肌 |  | `barbell-upright-row` |
| 219 | Double Kettlebell Clean and Press | 双侧壶铃翻站推举 | 杠铃 | 三角肌 · 臀肌 · 肱三头肌 · 腘绳肌 · 股四头肌 · 斜方肌 |  | `double-kettlebell-clean-and-press` |
| 220 | Dumbbell Single Arm Clean And Press | 哑铃单侧臂翻站推举 | 杠铃 | 三角肌 · 臀肌 · 股四头肌 · 肱三头肌 · 斜方肌 · 腘绳肌 |  | `dumbbell-single-arm-clean-and-press` |
| 221 | Seated Barbell Military Press | 杠铃坐姿推举 | 杠铃 | 三角肌 · 肱三头肌 · 斜方肌 |  | `seated-barbell-military-press` |
| 222 | Band High Face Pull | 弹力带高位面拉 | 绳索 | 三角肌后束 · 背阔肌 · 斜方肌 · 肱二头肌 |  | `band-high-face-pull` |
| 223 | Cable Bar Face Pull | 绳索单杠面拉 | 绳索 | 三角肌后束 · 背阔肌 · 斜方肌 · 肱二头肌 |  | `cable-bar-face-pull` |
| 224 | Cable Crossover Rear Delt Fly | 龙门架交叉后束飞鸟 | 绳索 | 三角肌后束 · 背阔肌 · 斜方肌 · 三角肌 |  | `cable-crossover-rear-delt-fly` |
| 225 | Cable External Rotation | 绳索外旋旋转 | 绳索 | 三角肌后束 · 背阔肌 |  | `cable-external-rotation` |
| 226 | Cable Front Raise | 绳索 前平举 | 绳索 | 三角肌 · 胸大肌 |  | `cable-front-raise` |
| 227 | Cable Low Single Arm Lateral Raise | 绳索低位单侧臂侧平举 | 绳索 | 三角肌 · 斜方肌 |  | `cable-low-single-arm-lateral-raise` |
| 228 | Cable Overhead Press | 绳索过头推举 | 绳索 | 三角肌 · 肱三头肌 · 斜方肌 |  | `cable-overhead-press` |
| 229 | Cable Rope Face Pulls | 绳索面部拉 | 绳索 | 三角肌后束 · 背阔肌 · 斜方肌 · 肱二头肌 |  | `cable-rope-face-pulls` |
| 230 | Cable Rope Kneeling Face Pull | 绳索跪姿面拉 | 绳索 | 三角肌后束 · 背阔肌 · 斜方肌 · 肱二头肌 |  | `cable-rope-kneeling-face-pull` |
| 231 | Cable Rope Upright Row | 绳索直立划船 | 绳索 | 三角肌 · 斜方肌 · 肱二头肌 |  | `cable-rope-upright-row` |
| 232 | Cable Seated Rope Face Pull | 坐姿绳索面拉 | 绳索 | 三角肌后束 · 背阔肌 · 斜方肌 · 肱二头肌 |  | `cable-seated-rope-face-pull` |
| 233 | Cable Single Arm Rear Delt Row | 单臂绳索后束划船 | 绳索 | 三角肌后束 · 背阔肌 · 斜方肌 · 肱二头肌 |  | `cable-single-arm-rear-delt-row` |
| 234 | Cable Upright Row | 绳索 变式 划船 | 绳索 | 三角肌 · 斜方肌 · 肱二头肌 |  | `cable-upright-row` |
| 235 | Leaning Cable Lateral Raise | 斜身绳索侧平举 | 绳索 | 三角肌 · 斜方肌 |  | `leaning-cable-lateral-raise` |
| 236 | Suspension Face Pull | TRX吊带面拉 | 绳索 | 三角肌后束 · 背阔肌 · 斜方肌 · 腹肌 |  | `suspension-face-pull` |
| 237 | Anti Gravity Press | 抗重力推举 | 自重 | 三角肌 · 三角肌后束 · 斜方肌 · 背阔肌 |  | `anti-gravity-press` |
| 238 | Arm Circles Front / Back | 臂画圈前置背 | 自重 | 三角肌 · 三角肌后束 · 斜方肌 |  | `arm-circles-front-back` |
| 239 | Arnold Press | 阿诺德推举 | 自重 | 三角肌 · 肱三头肌 · 斜方肌 |  | `arnold-press` |
| 240 | Behind-the-Neck Press | 颈后颈部推举 | 自重 | 三角肌 · 肱三头肌 · 斜方肌 |  | `behind-the-neck-press` |
| 241 | Bradford Press | 布拉德福德推举 | 自重 | 三角肌 · 肱三头肌 · 斜方肌 |  | `bradford-press` |
| 242 | Broomstick Pass Throughs | 木棍传递穿过 | 自重 | 三角肌 · 三角肌后束 · 胸大肌 · 背阔肌 |  | `broomstick-pass-throughs` |
| 243 | Cuban Press | 古巴推举 | 自重 | 三角肌 · 三角肌后束 · 肱三头肌 · 斜方肌 |  | `cuban-press` |
| 244 | Devil Press | 魔鬼推举 | 自重 | 三角肌 · 臀肌 · 胸大肌 · 腘绳肌 · 肱三头肌 · 股四头肌 · 腹肌 |  | `devil-press` |
| 245 | Landmine Press | 地雷管推举 | 自重 | 三角肌 · 胸大肌 · 肱三头肌 · 腹肌 |  | `landmine-press` |
| 246 | Lateral Raise to Front Raise | 侧平举至前平举 | 自重 | 三角肌 · 斜方肌 |  | `lateral-raise-to-front-raise` |
| 247 | Lying Single Arm Lateral Raise | 仰卧单侧臂侧平举 | 自重 | 三角肌 · 斜方肌 |  | `lying-single-arm-lateral-raise` |
| 248 | Man Maker | 全能波比划船推举 | 自重 | 三角肌 · 背阔肌 · 胸大肌 · 股四头肌 · 肱三头肌 · 腹肌 · 臀肌 |  | `man-maker` |
| 249 | Overhead Hold with Load | 过头静力保持负重 | 自重 | 三角肌 · 斜方肌 · 腹肌 · 肱三头肌 |  | `overhead-hold-with-load` |
| 250 | Pike Push-Up | 倒V俯卧撑 | 自重 | 三角肌 · 肱三头肌 · 斜方肌 · 腹肌 |  | `pike-push-up` |
| 251 | Push Jerk | 挺举借力推 | 自重 | 三角肌 · 肱三头肌 · 股四头肌 · 臀肌 · 小腿 · 腹肌 |  | `push-jerk` |
| 252 | Push-Up Plus | 俯卧撑 变式 | 自重 | 三角肌 · 胸大肌 · 背阔肌 · 腹肌 |  | `push-up-plus` |
| 253 | Single Arm Incline Lateral Raise | 单侧臂上斜侧平举 | 自重 | 三角肌 · 斜方肌 |  | `single-arm-incline-lateral-raise` |
| 254 | Single-Arm Landmine Press | 单侧臂地雷管推举 | 自重 | 三角肌 · 胸大肌 · 肱三头肌 · 腹肌 |  | `single-arm-landmine-press` |
| 255 | Split Jerk | 分腿挺 | 自重 | 三角肌 · 肱三头肌 · 股四头肌 · 臀肌 · 小腿 · 腹肌 |  | `split-jerk` |
| 256 | Z Press | Z推举 | 自重 | 三角肌 · 肱三头肌 · 腹肌 · 斜方肌 |  | `z-press` |
| 257 | Plate Front Raise | 杠铃片前平举 | 负重 | 三角肌 · 胸大肌 |  | `plate-front-raise` |

## 大腿与臀部（201）
| 序号 | 英文原名 | 当前中文译名 | 器械 | 目标肌群 | 标记 | clip_id |
|---:|---|---|---|---|---|---|
| 258 | Hamstring Curl | 腘绳肌弯举 | TRX/悬吊带 | 腘绳肌 · 小腿 |  | `hamstring-curl` |
| 259 | Nordic Hamstring Curl | 北欧腿弯举腘绳肌弯举 | TRX/悬吊带 | 腘绳肌 · 臀肌 · 小腿 · 下背部 |  | `nordic-hamstring-curl` |
| 260 | Romanian Deadlift Hamstring Sweeps | 罗马尼亚硬拉腘绳肌扫腿 | TRX/悬吊带 | 腘绳肌 · 臀肌 · 小腿 · 下背部 |  | `romanian-deadlift-hamstring-sweeps` |
| 261 | Suspension Assisted Hip Hinge | TRX吊带助力髋铰链 | TRX/悬吊带 | 腘绳肌 · 臀肌 · 下背部 |  | `suspension-assisted-hip-hinge` |
| 262 | Suspension Assisted Jump Squat | TRX吊带助力深蹲跳 | TRX/悬吊带 | 股四头肌 · 臀肌 · 小腿 · 腘绳肌 |  | `suspension-assisted-jump-squat` |
| 263 | Suspension Assisted Lateral Lunge | TRX吊带助力侧向弓步蹲 | TRX/悬吊带 | 髋内收肌 · 股四头肌 · 臀肌 · 髋外展肌 |  | `suspension-assisted-lateral-lunge` |
| 264 | Suspension Assisted Reverse Lunge | TRX吊带助力后撤弓步蹲 | TRX/悬吊带 | 股四头肌 · 臀肌 · 腘绳肌 |  | `suspension-assisted-reverse-lunge` |
| 265 | Suspension Assisted Single Leg Hinge | TRX吊带助力单侧腿髋铰链 | TRX/悬吊带 | 腘绳肌 · 臀肌 · 髋外展肌 · 下背部 |  | `suspension-assisted-single-leg-hinge` |
| 266 | Suspension Assisted Single Leg Squat | TRX吊带助力单侧腿深蹲 | TRX/悬吊带 | 股四头肌 · 臀肌 · 髋外展肌 · 腘绳肌 |  | `suspension-assisted-single-leg-squat` |
| 267 | Suspension Burpee | TRX吊带波比跳 | TRX/悬吊带 | 股四头肌 · 腹肌 · 臀肌 · 胸大肌 · 三角肌 · 肱三头肌 |  | `suspension-burpee` |
| 268 | Suspension Crossing Balance Lunge | TRX吊带交叉平衡弓步蹲 | TRX/悬吊带 | 臀肌 · 股四头肌 · 髋外展肌 · 腘绳肌 |  | `suspension-crossing-balance-lunge` |
| 269 | Suspension Hamstring Curl | TRX吊带腘绳肌弯举 | TRX/悬吊带 | 腘绳肌 · 臀肌 · 小腿 · 腹肌 |  | `suspension-hamstring-curl` |
| 270 | Suspension Hamstring Stretch | TRX吊带腘绳肌拉伸 | TRX/悬吊带 | 腘绳肌 · 小腿 |  | `suspension-hamstring-stretch` |
| 271 | Suspension Hip Press | TRX吊带髋推举 | TRX/悬吊带 | 臀肌 · 腘绳肌 · 腹肌 |  | `suspension-hip-press` |
| 272 | Suspension Lunge | TRX吊带弓步蹲 | TRX/悬吊带 | 股四头肌 · 臀肌 · 腘绳肌 · 髋外展肌 |  | `suspension-lunge` |
| 273 | Suspension Sprinter Start | TRX吊带短跑起跑 | TRX/悬吊带 | 股四头肌 · 臀肌 · 腹肌 · 小腿 |  | `suspension-sprinter-start` |
| 274 | Suspension Squat | TRX吊带深蹲 | TRX/悬吊带 | 股四头肌 · 臀肌 · 腘绳肌 |  | `suspension-squat` |
| 275 | Suspension Squat Row | TRX吊带深蹲划船 | TRX/悬吊带 | 股四头肌 · 臀肌 · 背阔肌 · 肱二头肌 · 腘绳肌 |  | `suspension-squat-row` |
| 276 | Trap Bar Deadlift | 六角杠铃 硬拉 | 六角杠铃 | 股四头肌 · 臀肌 · 腘绳肌 · 斜方肌 · 下背部 · 前臂 |  | `trap-bar-deadlift` |
| 277 | Smith Machine Bulgarian Split Squat | 史密斯保加利亚分腿蹲 | 史密斯机 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `smith-machine-bulgarian-split-squat` |
| 278 | Smith Machine Front Squat | 史密斯前蹲 | 史密斯机 | 股四头肌 · 臀肌 · 髋内收肌 · 腹肌 |  | `smith-machine-front-squat` |
| 279 | Smith Machine Squat | 史密斯深蹲 | 史密斯机 | 股四头肌 · 臀肌 · 髋内收肌 · 腘绳肌 |  | `smith-machine-squat` |
| 280 | Smith Machine Sumo Romanian Deadlift | 史密斯相扑罗马尼亚硬拉 | 史密斯机 | 臀肌 · 腘绳肌 · 髋内收肌 · 下背部 |  | `smith-machine-sumo-romanian-deadlift` |
| 281 | Deficit Dumbbell Romanian Deadlift | 垫高大行程哑铃罗马尼亚硬拉 | 哑铃 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `deficit-dumbbell-romanian-deadlift` |
| 282 | Dumbbell Alternating Forward Lunge | 哑铃交替前跨箭步蹲 | 哑铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 前臂 |  | `dumbbell-alternating-forward-lunge` |
| 283 | Dumbbell Bulgarian Split Squat | 哑铃保加利亚分腿蹲 | 哑铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 前臂 |  | `dumbbell-bulgarian-split-squat` |
| 284 | Dumbbell Cossack Squat | 哑铃哥萨克深蹲 | 哑铃 | 髋内收肌 · 股四头肌 · 臀肌 · 腘绳肌 |  | `dumbbell-cossack-squat` |
| 285 | Dumbbell Cross Body Romanian Deadlift | 哑铃交叉自重罗马尼亚硬拉 | 哑铃 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 腹斜肌 · 前臂 · 背阔肌 |  | `dumbbell-cross-body-romanian-deadlift` |
| 286 | Dumbbell Deadlift | 哑铃硬拉 | 哑铃 | 臀肌 · 腘绳肌 · 下背部 · 股四头肌 · 背阔肌 · 斜方肌 · 前臂 |  | `dumbbell-deadlift` |
| 287 | Dumbbell Feet Elevated Glute Bridge | 哑铃双脚垫高臀桥 | 哑铃 | 臀肌 · 腘绳肌 · 腹肌 |  | `dumbbell-feet-elevated-glute-bridge` |
| 288 | Dumbbell Figure Four Heels Elevated Hip Thrust | 哑铃4字四双脚跟垫高臀推 | 哑铃 | 臀肌 · 腘绳肌 · 髋外展肌 |  | `dumbbell-figure-four-heels-elevated-hip-thrust` |
| 289 | Dumbbell Front Squat | 哑铃前蹲 | 哑铃 | 股四头肌 · 臀肌 · 髋内收肌 · 腹肌 |  | `dumbbell-front-squat` |
| 290 | Dumbbell Front Squat (Tempo) | 哑铃前蹲慢速控制 | 哑铃 | 股四头肌 · 臀肌 · 髋内收肌 · 腹肌 |  | `dumbbell-front-squat-tempo` |
| 291 | Dumbbell Goblet Alternating Curtsy Lunge | 哑铃高脚杯交替交叉弓步蹲 | 哑铃 | 臀肌 · 股四头肌 · 髋外展肌 · 髋内收肌 |  | `dumbbell-goblet-alternating-curtsy-lunge` |
| 292 | Dumbbell Goblet Bulgarian Split Squat | 哑铃高脚杯保加利亚分腿蹲 | 哑铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 腹肌 |  | `dumbbell-goblet-bulgarian-split-squat` |
| 293 | Dumbbell Goblet Forward Lunge | 哑铃高脚杯前跨箭步蹲 | 哑铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 腹肌 |  | `dumbbell-goblet-forward-lunge` |
| 294 | Dumbbell Goblet Reverse Lunge | 哑铃高脚杯后撤弓步蹲 | 哑铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 腹肌 |  | `dumbbell-goblet-reverse-lunge` |
| 295 | Dumbbell Goblet Split Squat | 哑铃高脚杯分腿蹲 | 哑铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 腹肌 |  | `dumbbell-goblet-split-squat` |
| 296 | Dumbbell Goblet Squat | 哑铃高脚杯深蹲 | 哑铃 | 股四头肌 · 臀肌 · 髋内收肌 · 腹肌 |  | `dumbbell-goblet-squat` |
| 297 | Dumbbell Good Morning | 哑铃早安式体前屈 | 哑铃 | 腘绳肌 · 臀肌 · 下背部 · 背阔肌 |  | `dumbbell-good-morning` |
| 298 | Dumbbell Heels Elevated Hip Thrust | 哑铃双脚跟垫高臀推 | 哑铃 | 臀肌 · 腘绳肌 |  | `dumbbell-heels-elevated-hip-thrust` |
| 299 | Dumbbell Lateral Lunge | 哑铃侧向弓步蹲 | 哑铃 | 髋内收肌 · 臀肌 · 股四头肌 · 腘绳肌 |  | `dumbbell-lateral-lunge` |
| 300 | Dumbbell Leg Curl | 哑铃腿弯举 | 哑铃 | 腘绳肌 · 小腿 · 臀肌 |  | `dumbbell-leg-curl` |
| 301 | Dumbbell Overhead Squat | 哑铃过头深蹲 | 哑铃 | 股四头肌 · 臀肌 · 三角肌 · 腹肌 · 背阔肌 · 髋内收肌 |  | `dumbbell-overhead-squat` |
| 302 | Dumbbell Reverse Lunge | 哑铃后撤弓步蹲 | 哑铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 前臂 |  | `dumbbell-reverse-lunge` |
| 303 | Dumbbell Single Leg Hip Thrust | 哑铃单侧腿臀推 | 哑铃 | 臀肌 · 腘绳肌 · 腹肌 |  | `dumbbell-single-leg-hip-thrust` |
| 304 | Dumbbell Squat | 哑铃 深蹲 | 哑铃 | 股四头肌 · 臀肌 · 髋内收肌 · 前臂 · 腘绳肌 |  | `dumbbell-squat` |
| 305 | Dumbbell Step-Up (Low) | 哑铃登阶低位 | 哑铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `dumbbell-step-up-low` |
| 306 | Dumbbell Step-Up High | 哑铃登阶高位 | 哑铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `dumbbell-step-up-high` |
| 307 | Dumbbell Stiff Leg Deadlift | 哑铃 直腿 腿 硬拉 | 哑铃 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `dumbbell-stiff-leg-deadlift` |
| 308 | Dumbbell Sumo Squat | 哑铃相扑深蹲 | 哑铃 | 髋内收肌 · 臀肌 · 股四头肌 · 腘绳肌 |  | `dumbbell-sumo-squat` |
| 309 | Dumbbell Thruster | 哑铃深蹲推举 | 哑铃 | 股四头肌 · 臀肌 · 三角肌 · 肱三头肌 · 腹肌 |  | `dumbbell-thruster` |
| 310 | Dumbbell Walking Lunges | 哑铃快走弓步蹲 | 哑铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 前臂 |  | `dumbbell-walking-lunges` |
| 311 | Heel Elevated Dumbbell Front Squat | 脚跟垫高哑铃前蹲 | 哑铃 | 股四头肌 · 臀肌 · 髋内收肌 · 腹肌 |  | `heel-elevated-dumbbell-front-squat` |
| 312 | Kickstand Dumbbell Romanian Deadlift | 支撑脚分腿哑铃罗马尼亚硬拉 | 哑铃 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `kickstand-dumbbell-romanian-deadlift` |
| 313 | Single-Leg Dumbbell Romanian Deadlift | 单侧腿哑铃罗马尼亚硬拉 | 哑铃 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 髋外展肌 · 前臂 · 背阔肌 |  | `single-leg-dumbbell-romanian-deadlift` |
| 314 | Single-Leg Dumbbell Romanian Deadlift (Deficit) | 单侧腿哑铃罗马尼亚硬拉垫高大行程 | 哑铃 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 髋外展肌 · 前臂 · 背阔肌 | 偏长 | `single-leg-dumbbell-romanian-deadlift-deficit` |
| 315 | Kettlebell Alternating Curtsy Lunge | 壶铃交替交叉弓步蹲 | 壶铃 | 臀肌 · 股四头肌 · 髋外展肌 · 髋内收肌 |  | `kettlebell-alternating-curtsy-lunge` |
| 316 | Kettlebell Assisted Bulgarian Split Squat | 壶铃助力保加利亚分腿蹲 | 壶铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 前臂 |  | `kettlebell-assisted-bulgarian-split-squat` |
| 317 | Kettlebell Goblet Squat | 壶铃 变式 深蹲 | 壶铃 | 股四头肌 · 臀肌 · 髋内收肌 · 腹肌 |  | `kettlebell-goblet-squat` |
| 318 | Kettlebell Hip Thrust | 壶铃臀推 | 壶铃 | 臀肌 · 腘绳肌 · 股四头肌 · 腹肌 |  | `kettlebell-hip-thrust` |
| 319 | Kettlebell Romanian Deadlift | 壶铃罗马尼亚硬拉 | 壶铃 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `kettlebell-romanian-deadlift` |
| 320 | Kettlebell Sumo Deadlift | 壶铃相扑硬拉 | 壶铃 | 臀肌 · 髋内收肌 · 股四头肌 · 腘绳肌 · 下背部 |  | `kettlebell-sumo-deadlift` |
| 321 | Kettlebell Swing | 壶铃 摆荡 | 壶铃 | 臀肌 · 腘绳肌 · 下背部 · 腹肌 · 三角肌 · 前臂 |  | `kettlebell-swing` |
| 322 | Kettlebell Thruster | 壶铃 推蹲 | 壶铃 | 股四头肌 · 臀肌 · 三角肌 · 肱三头肌 · 腹肌 |  | `kettlebell-thruster` |
| 323 | Kettlebell Walking Lunges | 壶铃快走弓步蹲 | 壶铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 前臂 |  | `kettlebell-walking-lunges` |
| 324 | Band Glute Bridge | 弹力带臀桥 | 弹力带 | 臀肌 · 腘绳肌 · 髋外展肌 · 股四头肌 · 腹肌 |  | `band-glute-bridge` |
| 325 | Band Good Morning | 弹力带早安式体前屈 | 弹力带 | 腘绳肌 · 臀肌 · 下背部 · 背阔肌 |  | `band-good-morning` |
| 326 | Band Hip Abduction | 弹力带髋外展 | 弹力带 | 髋外展肌 · 臀肌 |  | `band-hip-abduction` |
| 327 | Band Leg Curl | 弹力带腿弯举 | 弹力带 | 腘绳肌 · 小腿 · 臀肌 |  | `band-leg-curl` |
| 328 | Band Pull Through | 弹力带 拉 | 弹力带 | 臀肌 · 腘绳肌 · 下背部 |  | `band-pull-through` |
| 329 | Band Romanian Deadlift | 弹力带罗马尼亚硬拉 | 弹力带 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `band-romanian-deadlift` |
| 330 | Band Squat | 弹力带 深蹲 | 弹力带 | 股四头肌 · 臀肌 · 髋内收肌 · 腘绳肌 |  | `band-squat` |
| 331 | Banded Clamshell | 弹力带贝壳式髋外展 | 弹力带 | 髋外展肌 · 臀肌 |  | `banded-clamshell` |
| 332 | Banded Monster Walk | 弹力带怪兽步走 | 弹力带 | 髋外展肌 · 臀肌 · 股四头肌 |  | `banded-monster-walk` |
| 333 | Glute Kickback Machine | 后踢臀器械 | 杠杆器械 | 臀肌 · 腘绳肌 |  | `glute-kickback-machine` |
| 334 | Lever Romanian Deadlift Plate Loaded | 悍马机罗马尼亚硬拉挂片式 | 杠杆器械 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `lever-romanian-deadlift-plate-loaded` |
| 335 | Lying Leg Curl | 俯卧腿弯举 | 杠杆器械 | 腘绳肌 · 小腿 · 臀肌 |  | `lying-leg-curl` |
| 336 | Machine 45 Degree Single Leg Press | 45度单腿倒蹬 | 杠杆器械 | 股四头肌 · 臀肌 · 髋内收肌 · 腘绳肌 |  | `machine-45-degree-single-leg-press` |
| 337 | Machine Goblet Sissy Squat | 器械高脚杯西斯深蹲 | 杠杆器械 | 股四头肌 · 臀肌 · 腹肌 |  | `machine-goblet-sissy-squat` |
| 338 | Machine Hack Squat | 哈克深蹲机 | 杠杆器械 | 股四头肌 · 臀肌 · 髋内收肌 |  | `machine-hack-squat` |
| 339 | Machine Hip Abduction | 坐姿髋外展机 | 杠杆器械 | 髋外展肌 · 臀肌 |  | `machine-hip-abduction` |
| 340 | Machine Hip Adduction | 坐姿髋内收机 | 杠杆器械 | 髋内收肌 |  | `machine-hip-adduction` |
| 341 | Machine Hip Thrust | 臀推机 | 杠杆器械 | 臀肌 · 腘绳肌 · 股四头肌 · 腹肌 |  | `machine-hip-thrust` |
| 342 | Machine Horizontal Leg Press | 水平腿举机 | 杠杆器械 | 股四头肌 · 臀肌 · 髋内收肌 · 腘绳肌 |  | `machine-horizontal-leg-press` |
| 343 | Machine Leg Extension | 固定器械坐姿腿屈伸 | 杠杆器械 | 股四头肌 |  | `machine-leg-extension` |
| 344 | Machine Leg Press | 倒蹬机腿举 | 杠杆器械 | 股四头肌 · 臀肌 · 髋内收肌 · 腘绳肌 |  | `machine-leg-press` |
| 345 | Machine Plate Loaded Leg Extension | 挂片式腿屈伸机 | 杠杆器械 | 股四头肌 |  | `machine-plate-loaded-leg-extension` |
| 346 | Reverse Hack Squat | 反向哈克深蹲 | 杠杆器械 | 臀肌 · 股四头肌 · 腘绳肌 |  | `reverse-hack-squat` |
| 347 | Seated Leg Curl | 坐姿腿弯举 | 杠杆器械 | 腘绳肌 · 小腿 |  | `seated-leg-curl` |
| 348 | Single-Leg Press | 单腿倒蹬 | 杠杆器械 | 股四头肌 · 臀肌 · 髋内收肌 · 腘绳肌 |  | `single-leg-press` |
| 349 | Alternating Barbell Forward Lunges | 交替杠铃向前弓步蹲 | 杠铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `alternating-barbell-forward-lunges` |
| 350 | Barbell Banded Back Squat | 杠铃弹力带颈后深蹲 | 杠铃 | 股四头肌 · 臀肌 · 髋内收肌 · 下背部 · 腘绳肌 |  | `barbell-banded-back-squat` |
| 351 | Barbell Box Squats | 杠铃跳箱深蹲 | 杠铃 | 臀肌 · 股四头肌 · 腘绳肌 · 髋内收肌 · 下背部 |  | `barbell-box-squats` |
| 352 | Barbell Bulgarian Split Squat | 杠铃保加利亚分腿蹲 | 杠铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `barbell-bulgarian-split-squat` |
| 353 | Barbell Clean and Jerk | 杠铃挺举 | 杠铃 | 臀肌 · 股四头肌 · 斜方肌 · 腘绳肌 · 下背部 · 肱三头肌 · 背阔肌 · 三角肌 · 小腿 |  | `barbell-clean-and-jerk` |
| 354 | Barbell Clean And Press | 杠铃 抓举推举 | 杠铃 | 臀肌 · 股四头肌 · 斜方肌 · 腘绳肌 · 下背部 · 肱三头肌 · 背阔肌 · 三角肌 · 小腿 |  | `barbell-clean-and-press` |
| 355 | Barbell Deadlift | 杠铃硬拉 | 杠铃 | 臀肌 · 腘绳肌 · 下背部 · 股四头肌 · 背阔肌 · 斜方肌 · 前臂 |  | `barbell-deadlift` |
| 356 | Barbell Front Rack Step Up Knee Drive | 杠铃前置深蹲架登阶膝爆发提膝 | 杠铃 | 股四头肌 · 臀肌 · 腹肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `barbell-front-rack-step-up-knee-drive` |
| 357 | Barbell Glute Bridge | 杠铃 臀桥 | 杠铃 | 臀肌 · 腘绳肌 · 股四头肌 · 腹肌 |  | `barbell-glute-bridge` |
| 358 | Barbell Hack Squat | 杠铃哈克深蹲 | 杠铃 | 股四头肌 · 臀肌 · 腘绳肌 · 前臂 · 斜方肌 |  | `barbell-hack-squat` |
| 359 | Barbell Hip Thrust | 杠铃臀推 | 杠铃 | 臀肌 · 腘绳肌 · 股四头肌 · 腹肌 |  | `barbell-hip-thrust` |
| 360 | Barbell Muscle Snatch | 杠铃强力抓举 | 杠铃 | 臀肌 · 斜方肌 · 股四头肌 · 腘绳肌 · 背阔肌 · 三角肌 · 下背部 · 小腿 |  | `barbell-muscle-snatch` |
| 361 | Barbell Power Snatch | 杠铃高抓 | 杠铃 | 臀肌 · 斜方肌 · 股四头肌 · 腘绳肌 · 背阔肌 · 三角肌 · 下背部 · 小腿 |  | `barbell-power-snatch` |
| 362 | Barbell Reverse Lunge | 杠铃后撤弓步蹲 | 杠铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `barbell-reverse-lunge` |
| 363 | Barbell Romanian Deadlift | 杠铃罗马尼亚硬拉 | 杠铃 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `barbell-romanian-deadlift` |
| 364 | Barbell Snatch | 杠铃抓举 | 杠铃 | 臀肌 · 斜方肌 · 股四头肌 · 腘绳肌 · 背阔肌 · 三角肌 · 下背部 · 小腿 |  | `barbell-snatch` |
| 365 | Barbell Split Squat | 杠铃分腿蹲 | 杠铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `barbell-split-squat` |
| 366 | Barbell Squat | 杠铃深蹲 | 杠铃 | 股四头肌 · 臀肌 · 髋内收肌 · 下背部 · 腘绳肌 |  | `barbell-squat` |
| 367 | Barbell Step Up Knee Drive | 杠铃登阶膝爆发提膝 | 杠铃 | 股四头肌 · 臀肌 · 腹肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `barbell-step-up-knee-drive` |
| 368 | Barbell Stiff Leg Deadlifts | 杠铃直腿腿硬拉 | 杠铃 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `barbell-stiff-leg-deadlifts` |
| 369 | Barbell Thruster | 杠铃 推蹲 | 杠铃 | 股四头肌 · 臀肌 · 三角肌 · 肱三头肌 · 腹肌 |  | `barbell-thruster` |
| 370 | Barbell Walking Lunge | 杠铃行进箭步蹲 | 杠铃 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `barbell-walking-lunge` |
| 371 | Deficit Barbell Romanian Deadlift | 垫高大行程杠铃罗马尼亚硬拉 | 杠铃 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `deficit-barbell-romanian-deadlift` |
| 372 | Hang Clean | 悬垂翻 | 杠铃 | 臀肌 · 股四头肌 · 斜方肌 · 腘绳肌 · 下背部 · 背阔肌 · 三角肌 · 小腿 |  | `hang-clean` |
| 373 | Hang Power Clean | 悬垂高翻 | 杠铃 | 臀肌 · 股四头肌 · 斜方肌 · 腘绳肌 · 下背部 · 背阔肌 · 三角肌 · 小腿 |  | `hang-power-clean` |
| 374 | Hang Snatch | 悬垂抓 | 杠铃 | 臀肌 · 斜方肌 · 股四头肌 · 腘绳肌 · 背阔肌 · 三角肌 · 下背部 · 小腿 |  | `hang-snatch` |
| 375 | Power Clean - no overhead press | 高翻无过头推举 | 杠铃 | 臀肌 · 股四头肌 · 斜方肌 · 腘绳肌 · 下背部 · 背阔肌 · 三角肌 · 小腿 |  | `power-clean-no-overhead-press` |
| 376 | Single Arm Dumbbell Snatch | 单侧臂哑铃抓举 | 杠铃 | 臀肌 · 三角肌 · 斜方肌 · 腘绳肌 · 股四头肌 · 腹肌 |  | `single-arm-dumbbell-snatch` |
| 377 | Single-Leg Barbell Squat (Low Box) | 单侧腿杠铃深蹲低位跳箱 | 杠铃 | 股四头肌 · 臀肌 · 髋内收肌 · 腘绳肌 |  | `single-leg-barbell-squat-low-box` |
| 378 | Snatch Pull | 抓举 拉 | 杠铃 | 臀肌 · 斜方肌 · 腘绳肌 · 股四头肌 · 下背部 · 背阔肌 · 小腿 |  | `snatch-pull` |
| 379 | Snatch-Grip Deadlift | 抓举握硬拉 | 杠铃 | 臀肌 · 腘绳肌 · 背阔肌 · 下背部 · 斜方肌 · 股四头肌 |  | `snatch-grip-deadlift` |
| 380 | Zercher Squat | 泽奇深蹲 | 杠铃 | 股四头肌 · 臀肌 · 腹肌 · 背阔肌 · 肱二头肌 |  | `zercher-squat` |
| 381 | Stability Ball Leg Curl | 健身球球腿弯举 | 瑜伽球 | 腘绳肌 · 臀肌 · 小腿 · 腹肌 |  | `stability-ball-leg-curl` |
| 382 | Cable Bench Straight Leg Kickback | 绳索凳上直腿后踢 | 绳索 | 臀肌 · 腘绳肌 |  | `cable-bench-straight-leg-kickback` |
| 383 | Cable Hip Abduction | 绳索髋外展 | 绳索 | 髋外展肌 · 臀肌 |  | `cable-hip-abduction` |
| 384 | Cable Kickback | 绳索后踢臀 | 绳索 | 臀肌 · 腘绳肌 |  | `cable-kickback` |
| 385 | Cable Pull Through | 绳索跨下前拉 | 绳索 | 臀肌 · 腘绳肌 · 下背部 |  | `cable-pull-through` |
| 386 | Cable Single Leg Laying Leg Curl | 绳索单侧腿俯卧腿弯举 | 绳索 | 腘绳肌 · 小腿 · 臀肌 |  | `cable-single-leg-laying-leg-curl` |
| 387 | Standing Cable Hip Abduction | 站姿绳索髋外展 | 绳索 | 髋外展肌 · 臀肌 |  | `standing-cable-hip-abduction` |
| 388 | 2-to-1 Landing | 2至1落地缓冲 | 自重 | 股四头肌 · 臀肌 · 小腿 · 腘绳肌 · 髋外展肌 · 腹肌 |  | `2-to-1-landing` |
| 389 | 90/90 Hip Switches | 9090髋交替切换 | 自重 | 臀肌 · 髋外展肌 · 髋内收肌 · 腹肌 |  | `90-90-hip-switches` |
| 390 | Adductor Groin Stretch | 内收肌腹股沟拉伸 | 自重 | 髋内收肌 · 腘绳肌 |  | `adductor-groin-stretch` |
| 391 | Assisted Pistol Squat | 助力单腿深蹲 | 自重 | 股四头肌 · 臀肌 · 髋内收肌 · 腹肌 |  | `assisted-pistol-squat` |
| 392 | B-stance Back Extension | b站距山羊挺身 | 自重 | 臀肌 · 腘绳肌 · 下背部 |  | `b-stance-back-extension` |
| 393 | B-Stance Hip Thrust | b站距臀推 | 自重 | 臀肌 · 腘绳肌 · 股四头肌 · 腹肌 |  | `b-stance-hip-thrust` |
| 394 | Belt Squat | 腰带负重深蹲 | 自重 | 股四头肌 · 臀肌 · 髋内收肌 · 腘绳肌 |  | `belt-squat` |
| 395 | Bodyweight Alternating Lateral Lunge | 徒手交替侧向弓步蹲 | 自重 | 髋内收肌 · 臀肌 · 股四头肌 · 腘绳肌 |  | `bodyweight-alternating-lateral-lunge` |
| 396 | Bodyweight Alternating Reverse Lunges | 徒手交替反握弓步蹲 | 自重 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `bodyweight-alternating-reverse-lunges` |
| 397 | Bodyweight Box Squat | 徒手箱式深蹲 | 自重 | 股四头肌 · 臀肌 · 髋内收肌 · 腘绳肌 |  | `bodyweight-box-squat` |
| 398 | Bodyweight Deadlift | 徒手硬拉 | 自重 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `bodyweight-deadlift` |
| 399 | Bodyweight Deficit Reverse Lunge | 徒手垫高大行程后撤弓步蹲 | 自重 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `bodyweight-deficit-reverse-lunge` |
| 400 | Bodyweight Hip Abduction | 徒手髋外展 | 自重 | 髋外展肌 · 臀肌 |  | `bodyweight-hip-abduction` |
| 401 | Bodyweight Reverse Lunge | 徒手后撤弓步蹲 | 自重 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `bodyweight-reverse-lunge` |
| 402 | Bodyweight Squat | 徒手深蹲 | 自重 | 股四头肌 · 臀肌 · 髋内收肌 · 腘绳肌 |  | `bodyweight-squat` |
| 403 | Bodyweight Squat to Stand | 徒手深蹲至站 | 自重 | 腘绳肌 · 臀肌 · 股四头肌 · 髋内收肌 · 下背部 |  | `bodyweight-squat-to-stand` |
| 404 | Bodyweight Step-Up | 徒手登阶 | 自重 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `bodyweight-step-up` |
| 405 | Box Jump | 跳箱 | 自重 | 股四头肌 · 臀肌 · 小腿 · 腘绳肌 · 腹肌 |  | `box-jump` |
| 406 | Broad Jump | 立定跳远 | 自重 | 股四头肌 · 臀肌 · 小腿 · 腘绳肌 · 腹肌 |  | `broad-jump` |
| 407 | Bulgarian Split Squat | 保加利亚分腿蹲 | 自重 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `bulgarian-split-squat` |
| 408 | Burpee | 波比跳 | 自重 | 股四头肌 · 胸大肌 · 三角肌 · 腹肌 · 臀肌 · 肱三头肌 · 小腿 |  | `burpee` |
| 409 | Copenhagen Plank | 哥本哈根内收平板支撑 | 自重 | 髋内收肌 · 腹斜肌 · 腹肌 · 臀肌 |  | `copenhagen-plank` |
| 410 | Cossack Squat | 哥萨克深蹲 | 自重 | 髋内收肌 · 股四头肌 · 臀肌 · 腘绳肌 |  | `cossack-squat` |
| 411 | Deficit Deadlift | 垫高大行程硬拉 | 自重 | 臀肌 · 腘绳肌 · 下背部 · 股四头肌 · 背阔肌 · 斜方肌 · 前臂 |  | `deficit-deadlift` |
| 412 | Eccentric Nordic Assisted | 离心北欧腿弯举助力 | 自重 | 腘绳肌 · 臀肌 · 小腿 · 下背部 |  | `eccentric-nordic-assisted` |
| 413 | Fire Hydrants | 消防栓式 | 自重 | 髋外展肌 · 臀肌 |  | `fire-hydrants` |
| 414 | Forward Lunge | 前跨箭步蹲 | 自重 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `forward-lunge` |
| 415 | Frog Pump | 青蛙臀桥 | 自重 | 臀肌 · 髋外展肌 · 髋内收肌 |  | `frog-pump` |
| 416 | Frog Rock Backs | 青蛙式摇摆背 | 自重 | 髋内收肌 · 臀肌 · 腹肌 |  | `frog-rock-backs` |
| 417 | Front Squat | 前蹲 | 自重 | 股四头肌 · 臀肌 · 髋内收肌 · 腹肌 · 背阔肌 |  | `front-squat` |
| 418 | Front-Foot-Elevated Split Squat | 前置脚垫高分腿蹲 | 自重 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `front-foot-elevated-split-squat` |
| 419 | Glute Bridge | 臀桥 | 自重 | 臀肌 · 腘绳肌 · 股四头肌 · 腹肌 |  | `glute-bridge` |
| 420 | Goblet Squat Prying Hold | 高脚杯深蹲撬髋静力保持 | 自重 | 髋内收肌 · 臀肌 · 股四头肌 · 腹肌 |  | `goblet-squat-prying-hold` |
| 421 | Good Mornings | 早安式体前屈 | 自重 | 腘绳肌 · 臀肌 · 下背部 · 背阔肌 |  | `good-mornings` |
| 422 | Hip Circles | 髋画圈 | 自重 | 髋外展肌 · 腹肌 · 臀肌 |  | `hip-circles` |
| 423 | Hip Hinge Drill | 髋铰链专项练习 | 自重 | 臀肌 · 腘绳肌 · 下背部 |  | `hip-hinge-drill` |
| 424 | Hip Hinge Speed Romanian Deadlift | 髋铰链速度罗马尼亚硬拉 | 自重 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 前臂 · 背阔肌 |  | `hip-hinge-speed-romanian-deadlift` |
| 425 | Jump Squats | 跳深蹲 | 自重 | 股四头肌 · 臀肌 · 小腿 · 腘绳肌 · 腹肌 |  | `jump-squats` |
| 426 | Knee Flexion Extension Range of Motion | 膝屈曲伸展幅度动态 | 自重 | 股四头肌 · 腘绳肌 |  | `knee-flexion-extension-range-of-motion` |
| 427 | Pause Squat | 底部停顿深蹲 | 自重 | 股四头肌 · 臀肌 · 髋内收肌 · 下背部 · 腘绳肌 |  | `pause-squat` |
| 428 | Pendulum Squat / V-Squat | 钟摆深蹲V柄深蹲 | 自重 | 股四头肌 · 臀肌 · 髋内收肌 |  | `pendulum-squat-v-squat` |
| 429 | Pistol Squat | 单腿深蹲 | 自重 | 股四头肌 · 臀肌 · 髋内收肌 · 腹肌 |  | `pistol-squat` |
| 430 | Prying Goblet Squat | 撬髋高脚杯深蹲 | 自重 | 髋内收肌 · 臀肌 · 股四头肌 · 腹肌 |  | `prying-goblet-squat` |
| 431 | Quadruped Bent Knee Hip Extension | 四足跪姿屈膝髋伸展 | 自重 | 臀肌 · 腘绳肌 |  | `quadruped-bent-knee-hip-extension` |
| 432 | Reverse Hyperextension | 反握山羊挺身 | 自重 | 臀肌 · 腘绳肌 · 下背部 |  | `reverse-hyperextension` |
| 433 | Seated Hip Rotation Range Test | 坐姿髋旋转幅度测试 | 自重 | 臀肌 · 髋外展肌 · 髋内收肌 |  | `seated-hip-rotation-range-test` |
| 434 | Single Leg Balance | 单侧腿平衡 | 自重 | 臀肌 · 小腿 · 髋外展肌 · 腹肌 |  | `single-leg-balance` |
| 435 | Single Leg Balance Reach | 单侧腿平衡伸展 | 自重 | 臀肌 · 股四头肌 · 髋外展肌 · 腘绳肌 |  | `single-leg-balance-reach` |
| 436 | Single Leg Glute Bridge | 单侧腿臀桥 | 自重 | 臀肌 · 腘绳肌 · 腹肌 · 髋外展肌 |  | `single-leg-glute-bridge` |
| 437 | Single Legged Romanian Deadlifts | 单侧单腿罗马尼亚硬拉 | 自重 | 腘绳肌 · 臀肌 · 下背部 · 髋内收肌 · 髋外展肌 · 前臂 · 背阔肌 |  | `single-legged-romanian-deadlifts` |
| 438 | Single-Leg Hip Thrust | 单侧腿臀推 | 自重 | 臀肌 · 腘绳肌 · 腹肌 |  | `single-leg-hip-thrust` |
| 439 | Single-Leg Slider Leg Curl | 单侧腿滑盘腿弯举 | 自重 | 腘绳肌 · 臀肌 · 小腿 · 下背部 |  | `single-leg-slider-leg-curl` |
| 440 | Single-Leg Step-Down | 单侧腿下阶 | 自重 | 股四头肌 · 臀肌 · 髋外展肌 · 小腿 |  | `single-leg-step-down` |
| 441 | Sissy Squat | 西西里 深蹲 | 自重 | 股四头肌 · 腹肌 |  | `sissy-squat` |
| 442 | Skater Bound | 滑冰者跨步跳 | 自重 | 臀肌 · 髋外展肌 · 股四头肌 · 髋内收肌 · 小腿 · 腘绳肌 |  | `skater-bound` |
| 443 | Slider Adductor Slide | 滑盘内收肌滑动 | 自重 | 髋内收肌 · 股四头肌 · 臀肌 |  | `slider-adductor-slide` |
| 444 | Snap Down Landing | 急停爆发向下落地缓冲 | 自重 | 股四头肌 · 臀肌 · 小腿 · 腘绳肌 · 腹肌 |  | `snap-down-landing` |
| 445 | Split Squat Isometric Hold | 分腿蹲等长静力保持 | 自重 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `split-squat-isometric-hold` |
| 446 | Squat Thrusts | 深蹲臀推 | 自重 | 股四头肌 · 腹肌 · 三角肌 · 臀肌 · 小腿 |  | `squat-thrusts` |
| 447 | Squat to Calf Raise | 深蹲至提踵 | 自重 | 股四头肌 · 小腿 · 臀肌 |  | `squat-to-calf-raise` |
| 448 | Step-Up with Knee Drive | 登阶膝爆发提膝 | 自重 | 股四头肌 · 臀肌 · 腹肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `step-up-with-knee-drive` |
| 449 | Sumo Deadlift | 相扑硬拉 | 自重 | 臀肌 · 髋内收肌 · 股四头肌 · 腘绳肌 · 下背部 · 前臂 |  | `sumo-deadlift` |
| 450 | Towel Slide Leg Curl | 毛巾滑动腿弯举 | 自重 | 腘绳肌 · 臀肌 · 小腿 · 下背部 |  | `towel-slide-leg-curl` |
| 451 | Tuck Jump | 收膝跳 | 自重 | 股四头肌 · 臀肌 · 小腿 · 腹肌 · 腘绳肌 |  | `tuck-jump` |
| 452 | Vertical Jump | 垂直跳 | 自重 | 股四头肌 · 臀肌 · 小腿 · 腘绳肌 · 腹肌 |  | `vertical-jump` |
| 453 | Walking Knee Hugs | 快走膝抱膝 | 自重 | 臀肌 · 腘绳肌 · 小腿 |  | `walking-knee-hugs` |
| 454 | Walking Lunge | 行走弓步 | 自重 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `walking-lunge` |
| 455 | Walking Lunge with Twist | 行进箭步蹲转体 | 自重 | 股四头肌 · 臀肌 · 腹斜肌 · 腹肌 · 腘绳肌 · 髋内收肌 · 小腿 |  | `walking-lunge-with-twist` |
| 456 | Wall Sit | 靠墙静蹲 | 自重 | 股四头肌 · 臀肌 · 髋内收肌 · 小腿 |  | `wall-sit` |
| 457 | Wall Ball | 靠墙球 | 药球 | 股四头肌 · 臀肌 · 三角肌 · 肱三头肌 · 腹肌 |  | `wall-ball` |
| 458 | Plate Forward Lunge | 杠铃片前跨箭步蹲 | 负重 | 股四头肌 · 臀肌 · 腘绳肌 · 髋内收肌 · 小腿 · 腹肌 |  | `plate-forward-lunge` |

## 小腿（23）
| 序号 | 英文原名 | 当前中文译名 | 器械 | 目标肌群 | 标记 | clip_id |
|---:|---|---|---|---|---|---|
| 459 | Smith Machine Calf Raise | 史密斯提踵 | 史密斯机 | 小腿 |  | `smith-machine-calf-raise` |
| 460 | Dumbbell Single Leg Calf Raise | 哑铃 单腿 提踵 | 哑铃 | 小腿 |  | `dumbbell-single-leg-calf-raise` |
| 461 | Dumbbell Tibialis Raise | 哑铃胫骨前肌勾脚 | 哑铃 | 小腿 |  | `dumbbell-tibialis-raise` |
| 462 | Kettlebell Calf Raise | 壶铃提踵 | 壶铃 | 小腿 |  | `kettlebell-calf-raise` |
| 463 | Banded Ankle Dorsiflexion Mobilization | 弹力带脚踝背屈松动训练 | 弹力带 | 小腿 |  | `banded-ankle-dorsiflexion-mobilization` |
| 464 | Banded Eccentric Tibialis Raise | 弹力带离心胫骨前肌勾脚 | 弹力带 | 小腿 |  | `banded-eccentric-tibialis-raise` |
| 465 | Jump Rope | 跳绳 | 有氧器械 | 小腿 · 股四头肌 · 前臂 · 腹肌 |  | `jump-rope` |
| 466 | Machine Seated Calf Raise | 坐姿提踵机 | 杠杆器械 | 小腿 |  | `machine-seated-calf-raise` |
| 467 | Standing Calf Raise (Machine) | 站姿提踵器械 | 杠杆器械 | 小腿 |  | `standing-calf-raise-machine` |
| 468 | Bent Knee Soleus Raise | 屈膝比目鱼肌平举 | 自重 | 小腿 |  | `bent-knee-soleus-raise` |
| 469 | Bodyweight Donkey Calf Raise | 徒手驴式提踵 | 自重 | 小腿 |  | `bodyweight-donkey-calf-raise` |
| 470 | Calf Press | 小腿推举 | 自重 | 小腿 |  | `calf-press` |
| 471 | Eccentric Calf Lowers | 离心小腿下 | 自重 | 小腿 |  | `eccentric-calf-lowers` |
| 472 | Heel and Toe Walks | 脚跟接脚尖走 | 自重 | 小腿 |  | `heel-and-toe-walks` |
| 473 | Jumping Jack | 开合跳 | 自重 | 小腿 · 三角肌 · 髋外展肌 · 股四头肌 · 髋内收肌 |  | `jumping-jack` |
| 474 | Knee to Wall Ankle Dorsiflexion Test | 膝至靠墙脚踝背屈测试 | 自重 | 小腿 |  | `knee-to-wall-ankle-dorsiflexion-test` |
| 475 | Pogo Hops | 弹簧小跳单脚跳 | 自重 | 小腿 · 股四头肌 |  | `pogo-hops` |
| 476 | Seated Ankle Circles | 坐姿脚踝画圈 | 自重 | 小腿 |  | `seated-ankle-circles` |
| 477 | Seated Calf Raise | 坐姿提踵 | 自重 | 小腿 |  | `seated-calf-raise` |
| 478 | Single Leg Hop | 单侧腿单脚跳 | 自重 | 小腿 · 股四头肌 · 臀肌 · 髋外展肌 |  | `single-leg-hop` |
| 479 | Single-Leg Standing Calf Raise | 单侧腿站姿提踵 | 自重 | 小腿 |  | `single-leg-standing-calf-raise` |
| 480 | Tibialis Raise | 胫骨前肌勾脚 | 自重 | 小腿 |  | `tibialis-raise` |
| 481 | Timed Side Hop Test | 计时侧向单脚跳测试 | 自重 | 小腿 · 髋外展肌 · 股四头肌 · 臀肌 |  | `timed-side-hop-test` |

## 上臂（二头/三头）（67）
| 序号 | 英文原名 | 当前中文译名 | 器械 | 目标肌群 | 标记 | clip_id |
|---:|---|---|---|---|---|---|
| 482 | EZ Bar Preacher Curl | EZ曲杆牧师凳弯举 | EZ杠铃 | 肱二头肌 · 前臂 |  | `ez-bar-preacher-curl` |
| 483 | EZ Bar Skullcrusher | EZ曲杆仰卧臂屈伸 | EZ杠铃 | 肱三头肌 |  | `ez-bar-skullcrusher` |
| 484 | Suspension Biceps Curl | TRX吊带二头弯举 | TRX/悬吊带 | 肱二头肌 · 前臂 · 腹肌 |  | `suspension-biceps-curl` |
| 485 | Suspension Inverted Biceps Curl | TRX吊带倒立/反向二头弯举 | TRX/悬吊带 | 肱二头肌 · 前臂 · 腹肌 · 背阔肌 |  | `suspension-inverted-biceps-curl` |
| 486 | Suspension Kneeling Triceps Extension | TRX吊带跪姿三头臂屈伸 | TRX/悬吊带 | 肱三头肌 · 腹肌 · 胸大肌 |  | `suspension-kneeling-triceps-extension` |
| 487 | Suspension Single Arm Biceps Curl | TRX吊带单侧臂二头弯举 | TRX/悬吊带 | 肱二头肌 · 前臂 · 腹肌 |  | `suspension-single-arm-biceps-curl` |
| 488 | Suspension Standing Triceps Extension | TRX吊带站姿三头臂屈伸 | TRX/悬吊带 | 肱三头肌 · 腹肌 · 胸大肌 |  | `suspension-standing-triceps-extension` |
| 489 | Smith Machine Close Grip Bench Press | 史密斯窄距卧推 | 史密斯机 | 肱三头肌 · 胸大肌 · 三角肌 |  | `smith-machine-close-grip-bench-press` |
| 490 | Dumbbell Close Grip Push-Up | 哑铃窄距握俯卧撑 | 哑铃 | 肱三头肌 · 胸大肌 · 三角肌 · 腹肌 |  | `dumbbell-close-grip-push-up` |
| 491 | Dumbbell Concentration Curl | 哑铃集中弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `dumbbell-concentration-curl` |
| 492 | Dumbbell Curl | 哑铃弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `dumbbell-curl` |
| 493 | Dumbbell Decline Skullcrusher | 哑铃下斜仰卧臂屈伸 | 哑铃 | 肱三头肌 |  | `dumbbell-decline-skullcrusher` |
| 494 | Dumbbell Hammer Curl | 哑铃锤式弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `dumbbell-hammer-curl` |
| 495 | Dumbbell Hammer Preacher Curl | 哑铃锤式牧师凳弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `dumbbell-hammer-preacher-curl` |
| 496 | Dumbbell Incline Curl | 哑铃上斜弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `dumbbell-incline-curl` |
| 497 | Dumbbell Incline Hammer Curl | 哑铃 上斜 锤式 弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `dumbbell-incline-hammer-curl` |
| 498 | Dumbbell Preacher Curl | 哑铃牧师凳弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `dumbbell-preacher-curl` |
| 499 | Dumbbell Seated Overhead Tricep Extension | 哑铃坐姿过头三头臂屈伸 | 哑铃 | 肱三头肌 |  | `dumbbell-seated-overhead-tricep-extension` |
| 500 | Dumbbell Single Arm Incline Bench Preacher Curl | 哑铃单侧臂上斜凳上牧师凳弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `dumbbell-single-arm-incline-bench-preacher-curl` |
| 501 | Dumbbell Skullcrusher | 哑铃仰卧臂屈伸 | 哑铃 | 肱三头肌 |  | `dumbbell-skullcrusher` |
| 502 | Dumbbell Standing Single Arm Curl | 哑铃站姿单侧臂弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `dumbbell-standing-single-arm-curl` |
| 503 | Dumbbell Standing Single Arm Hammer Curl | 哑铃站姿单侧臂锤式弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `dumbbell-standing-single-arm-hammer-curl` |
| 504 | Dumbbell Tricep Kickback | 哑铃三头俯身臂屈伸 | 哑铃 | 肱三头肌 · 三角肌后束 |  | `dumbbell-tricep-kickback` |
| 505 | Seated Dumbbell Curl | 坐姿哑铃弯举 | 哑铃 | 肱二头肌 · 前臂 |  | `seated-dumbbell-curl` |
| 506 | Kettlebell Curl | 壶铃弯举 | 壶铃 | 肱二头肌 · 前臂 |  | `kettlebell-curl` |
| 507 | Kettlebell Floor Press | 壶铃地板卧推 | 壶铃 | 肱三头肌 · 胸大肌 · 三角肌 |  | `kettlebell-floor-press` |
| 508 | Kettlebell Goblet Curl | 壶铃高脚杯弯举 | 壶铃 | 肱二头肌 · 前臂 |  | `kettlebell-goblet-curl` |
| 509 | Band Curl | 弹力带弯举 | 弹力带 | 肱二头肌 · 前臂 |  | `band-curl` |
| 510 | Band Tricep Kickbacks | 弹力带三头后踢 | 弹力带 | 肱三头肌 · 三角肌后束 |  | `band-tricep-kickbacks` |
| 511 | Machine Dips | 固定器械坐姿臂屈伸 | 杠杆器械 | 肱三头肌 · 胸大肌 · 三角肌 |  | `machine-dips` |
| 512 | Machine Preacher Curl | 固定器械牧师凳弯举 | 杠杆器械 | 肱二头肌 · 前臂 |  | `machine-preacher-curl` |
| 513 | Machine Tricep Extension | 固定器械三头臂屈伸 | 杠杆器械 | 肱三头肌 |  | `machine-tricep-extension` |
| 514 | Barbell Close Grip Bench Press | 杠铃窄距卧推 | 杠铃 | 肱三头肌 · 胸大肌 · 三角肌 |  | `barbell-close-grip-bench-press` |
| 515 | Barbell Curl | 杠铃弯举 | 杠铃 | 肱二头肌 · 前臂 |  | `barbell-curl` |
| 516 | Barbell Drag Curl | 杠铃 变式 弯举 | 杠铃 | 肱二头肌 · 前臂 |  | `barbell-drag-curl` |
| 517 | Barbell Floor Press | 杠铃地板卧推 | 杠铃 | 肱三头肌 · 胸大肌 · 三角肌 |  | `barbell-floor-press` |
| 518 | Barbell Skullcrusher | 杠铃仰卧臂屈伸（碎颅者） | 杠铃 | 肱三头肌 |  | `barbell-skullcrusher` |
| 519 | Close-Grip Barbell Curl | 窄距握杠铃弯举 | 杠铃 | 肱二头肌 · 前臂 |  | `close-grip-barbell-curl` |
| 520 | Wide-Grip Barbell Curl | 宽握杠铃弯举 | 杠铃 | 肱二头肌 · 前臂 |  | `wide-grip-barbell-curl` |
| 521 | Cable Bar Curl | 绳索直杆弯举 | 绳索 | 肱二头肌 · 前臂 |  | `cable-bar-curl` |
| 522 | Cable Bar Pushdown | 直杆三头下压 | 绳索 | 肱三头肌 · 前臂 |  | `cable-bar-pushdown` |
| 523 | Cable Overhead Straight Bar Extensions | 绳索过头直单杠伸展 | 绳索 | 肱三头肌 |  | `cable-overhead-straight-bar-extensions` |
| 524 | Cable Overhead Tricep Press | 绳索过头三头推举 | 绳索 | 肱三头肌 |  | `cable-overhead-tricep-press` |
| 525 | Cable Rope Hammer Curl | 绳索锤式弯举 | 绳索 | 肱二头肌 · 前臂 |  | `cable-rope-hammer-curl` |
| 526 | Cable Rope Overhead Tricep Extension | 绳索过头三头臂屈伸 | 绳索 | 肱三头肌 |  | `cable-rope-overhead-tricep-extension` |
| 527 | Cable Rope Pushdown | 绳索三头下压 | 绳索 | 肱三头肌 · 前臂 |  | `cable-rope-pushdown` |
| 528 | Cable Single Arm Rope Pushdown | 单臂绳索三头下压 | 绳索 | 肱三头肌 · 前臂 |  | `cable-single-arm-rope-pushdown` |
| 529 | Cable Tricep Kickback | 绳索三头俯身臂屈伸 | 绳索 | 肱三头肌 · 三角肌后束 |  | `cable-tricep-kickback` |
| 530 | Cross Body Cable Tricep Extension | 交叉自重绳索三头臂屈伸 | 绳索 | 肱三头肌 |  | `cross-body-cable-tricep-extension` |
| 531 | Machine Cable V Bar Push Downs | 器械绳索V柄单杠下压 | 绳索 | 肱三头肌 · 前臂 |  | `machine-cable-v-bar-push-downs` |
| 532 | Reverse-Grip Tricep Pushdown | 反握绳索下压 | 绳索 | 肱三头肌 · 前臂 |  | `reverse-grip-tricep-pushdown` |
| 533 | Single-Arm Overhead Cable Extension | 单侧臂过头绳索伸展 | 绳索 | 肱三头肌 |  | `single-arm-overhead-cable-extension` |
| 534 | Alternating Hammer Curl | 交替锤式弯举 | 自重 | 肱二头肌 · 前臂 |  | `alternating-hammer-curl` |
| 535 | Backpack Curls | 背包负重弯举 | 自重 | 肱二头肌 · 前臂 |  | `backpack-curls` |
| 536 | Bayesian Curl | 贝叶斯弯举 | 自重 | 肱二头肌 · 前臂 |  | `bayesian-curl` |
| 537 | Bench Dips | 凳上臂屈伸 | 自重 | 肱三头肌 · 三角肌 · 胸大肌 |  | `bench-dips` |
| 538 | Close Grip Incline Push-Up | 窄距握上斜俯卧撑 | 自重 | 肱三头肌 · 胸大肌 · 三角肌 |  | `close-grip-incline-push-up` |
| 539 | Cross-Body Hammer Curl | 交叉自重锤式弯举 | 自重 | 肱二头肌 · 前臂 |  | `cross-body-hammer-curl` |
| 540 | Diamond Push Ups | 钻石推向上 | 自重 | 肱三头肌 · 胸大肌 · 三角肌 · 腹肌 |  | `diamond-push-ups` |
| 541 | Floor Press | 哑铃地板卧推 | 自重 | 肱三头肌 · 胸大肌 · 三角肌 |  | `floor-press` |
| 542 | JM Press | JM推举 | 自重 | 肱三头肌 · 胸大肌 · 三角肌 |  | `jm-press` |
| 543 | Parallel Bar Support Hold | 双杠单杠支撑静力保持 | 自重 | 肱三头肌 · 三角肌 · 背阔肌 · 腹肌 |  | `parallel-bar-support-hold` |
| 544 | Single-Arm Tricep Extension | 单侧臂三头臂屈伸 | 自重 | 肱三头肌 |  | `single-arm-tricep-extension` |
| 545 | Spider Curl | 蜘蛛弯举 | 自重 | 肱二头肌 · 前臂 |  | `spider-curl` |
| 546 | Tate Press | 泰特推举 | 自重 | 肱三头肌 · 胸大肌 |  | `tate-press` |
| 547 | Towel Isometric Curls | 毛巾等长静力弯举 | 自重 | 肱二头肌 · 前臂 |  | `towel-isometric-curls` |
| 548 | Zottman Curl | 佐特曼弯举 | 自重 | 肱二头肌 · 前臂 |  | `zottman-curl` |

## 前臂（20）
| 序号 | 英文原名 | 当前中文译名 | 器械 | 目标肌群 | 标记 | clip_id |
|---:|---|---|---|---|---|---|
| 549 | EZ Bar Reverse Preacher Curl | EZ曲杆反握牧师凳弯举 | EZ杠铃 | 前臂 · 肱二头肌 |  | `ez-bar-reverse-preacher-curl` |
| 550 | Suspension Reverse Biceps Curl | TRX吊带反握二头弯举 | TRX/悬吊带 | 前臂 · 肱二头肌 · 腹肌 |  | `suspension-reverse-biceps-curl` |
| 551 | Trap Bar Carry | 六角杠单杠负重行走 | 六角杠铃 | 前臂 · 斜方肌 · 腹肌 · 臀肌 · 股四头肌 |  | `trap-bar-carry` |
| 552 | Dumbbell Farmer Carry | 哑铃农夫行走 | 哑铃 | 前臂 · 斜方肌 · 腹肌 · 臀肌 · 股四头肌 |  | `dumbbell-farmer-carry` |
| 553 | Dumbbell Wrist Curl | 哑铃腕弯举 | 哑铃 | 前臂 |  | `dumbbell-wrist-curl` |
| 554 | Dumbbell Wrist Extension | 哑铃腕伸展 | 哑铃 | 前臂 |  | `dumbbell-wrist-extension` |
| 555 | Kettlebell Farmers Carry | 壶铃农夫负重行走 | 壶铃 | 前臂 · 斜方肌 · 腹肌 · 臀肌 · 股四头肌 |  | `kettlebell-farmers-carry` |
| 556 | Barbell Wrist Curl | 杠铃 手腕 弯举 | 杠铃 | 前臂 |  | `barbell-wrist-curl` |
| 557 | Reverse Grip Barbell Curl | 反握握杠铃弯举 | 杠铃 | 前臂 · 肱二头肌 |  | `reverse-grip-barbell-curl` |
| 558 | Cable Bar Reverse Grip Curl | 绳索单杠反握握弯举 | 绳索 | 前臂 · 肱二头肌 |  | `cable-bar-reverse-grip-curl` |
| 559 | Cable Wrist Curl | 绳索 手腕 弯举 | 绳索 | 前臂 |  | `cable-wrist-curl` |
| 560 | Controlled Forearm Pronation Supination | 控制前臂旋前旋后 | 自重 | 前臂 |  | `controlled-forearm-pronation-supination` |
| 561 | Dead Hang | 悬垂静力悬垂 | 自重 | 前臂 · 背阔肌 |  | `dead-hang` |
| 562 | Loaded Wrist Extensor Eccentric | 负重腕伸肌离心 | 自重 | 前臂 |  | `loaded-wrist-extensor-eccentric` |
| 563 | Loaded Wrist Flexor Eccentric | 负重腕屈肌离心 | 自重 | 前臂 |  | `loaded-wrist-flexor-eccentric` |
| 564 | Seated Wrist Extensor Stretch | 坐姿腕伸肌拉伸 | 自重 | 前臂 |  | `seated-wrist-extensor-stretch` |
| 565 | Seated Wrist Flexor Stretch | 坐姿腕屈肌拉伸 | 自重 | 前臂 |  | `seated-wrist-flexor-stretch` |
| 566 | Towel Hang | 毛巾悬垂 | 自重 | 前臂 · 背阔肌 |  | `towel-hang` |
| 567 | Wrist Roller | 腕滚轴 | 自重 | 前臂 · 三角肌 |  | `wrist-roller` |
| 568 | Plate Pinch | 杠铃片指捏 | 负重 | 前臂 · 斜方肌 |  | `plate-pinch` |

## 核心与腰腹（73）
| 序号 | 英文原名 | 当前中文译名 | 器械 | 目标肌群 | 标记 | clip_id |
|---:|---|---|---|---|---|---|
| 569 | Suspension Atomic Push-Up | TRX吊带原子式俯卧撑 | TRX/悬吊带 | 腹肌 · 胸大肌 · 肱三头肌 · 三角肌 |  | `suspension-atomic-push-up` |
| 570 | Suspension Body Saw | TRX吊带自重锯式 | TRX/悬吊带 | 腹肌 · 三角肌 · 背阔肌 · 臀肌 |  | `suspension-body-saw` |
| 571 | Suspension Half Kneeling Hip Flexor Stretch | TRX吊带半跪姿屈髋拉伸 | TRX/悬吊带 | 腹肌 · 股四头肌 |  | `suspension-half-kneeling-hip-flexor-stretch` |
| 572 | Suspension High Plank | TRX吊带高位平板支撑 | TRX/悬吊带 | 腹肌 · 三角肌 · 肱三头肌 · 臀肌 |  | `suspension-high-plank` |
| 573 | Suspension Knee Tuck | TRX吊带收膝 | TRX/悬吊带 | 腹肌 · 三角肌 |  | `suspension-knee-tuck` |
| 574 | Suspension Kneeling Rollout | TRX吊带跪姿滚轮伸展 | TRX/悬吊带 | 腹肌 · 背阔肌 · 肱三头肌 · 三角肌 |  | `suspension-kneeling-rollout` |
| 575 | Suspension Mountain Climber | TRX吊带登山跑 | TRX/悬吊带 | 腹肌 · 三角肌 |  | `suspension-mountain-climber` |
| 576 | Suspension Pike | TRX吊带倒V | TRX/悬吊带 | 腹肌 · 三角肌 |  | `suspension-pike` |
| 577 | Suspension Resisted Rotation | TRX吊带抗阻旋转 | TRX/悬吊带 | 腹斜肌 · 腹肌 · 三角肌 · 背阔肌 |  | `suspension-resisted-rotation` |
| 578 | Suspension Side Plank | TRX吊带侧平板支撑 | TRX/悬吊带 | 腹斜肌 · 腹肌 · 髋外展肌 · 臀肌 |  | `suspension-side-plank` |
| 579 | Dumbbell Decline Crunch Behind Head | 哑铃下斜卷腹颈后头部 | 哑铃 | 腹肌 · 腹斜肌 |  | `dumbbell-decline-crunch-behind-head` |
| 580 | Dumbbell Russian Twist | 哑铃俄罗斯转体 | 哑铃 | 腹斜肌 · 腹肌 |  | `dumbbell-russian-twist` |
| 581 | Dumbbell Side Bend | 哑铃 侧向 侧屈 | 哑铃 | 腹斜肌 · 腹肌 · 下背部 |  | `dumbbell-side-bend` |
| 582 | Dumbbell Side Plank | 哑铃侧平板支撑 | 哑铃 | 腹斜肌 · 腹肌 · 髋外展肌 · 三角肌 · 臀肌 |  | `dumbbell-side-plank` |
| 583 | Dumbbell Situp | 哑铃仰卧起坐 | 哑铃 | 腹肌 · 腹斜肌 |  | `dumbbell-situp` |
| 584 | Dumbbell Suitcase Carry | 哑铃单侧提箱行走 | 哑铃 | 腹斜肌 · 前臂 · 腹肌 · 斜方肌 |  | `dumbbell-suitcase-carry` |
| 585 | Dumbbell Windmill | 哑铃风车 | 哑铃 | 腹斜肌 · 臀肌 · 腘绳肌 · 腹肌 · 三角肌 |  | `dumbbell-windmill` |
| 586 | Kettlebell Suitcase Carry | 壶铃单侧提箱行走 | 壶铃 | 腹斜肌 · 前臂 · 腹肌 · 斜方肌 |  | `kettlebell-suitcase-carry` |
| 587 | Kettlebell Windmill | 壶铃 变式 | 壶铃 | 腹斜肌 · 臀肌 · 腘绳肌 · 腹肌 · 三角肌 |  | `kettlebell-windmill` |
| 588 | Band Wood Chopper | 弹力带伐木转体 | 弹力带 | 腹斜肌 · 腹肌 · 三角肌 · 背阔肌 |  | `band-wood-chopper` |
| 589 | Machine Crunch | 固定器械坐姿卷腹 | 杠杆器械 | 腹肌 · 腹斜肌 |  | `machine-crunch` |
| 590 | Selectorized Torso Rotation Machine | 固定器械躯干旋转 | 杠杆器械 | 腹斜肌 · 腹肌 |  | `selectorized-torso-rotation-machine` |
| 591 | Cable Pallof Press | 绳索帕洛夫抗旋转推举 | 绳索 | 腹斜肌 · 腹肌 · 三角肌 |  | `cable-pallof-press` |
| 592 | Cable Side Bend | 绳索 侧向 侧屈 | 绳索 | 腹斜肌 · 腹肌 · 下背部 |  | `cable-side-bend` |
| 593 | Cable Standing Low To High Wood Chopper | 站姿低位绳索斜上伐木转体 | 绳索 | 腹斜肌 · 腹肌 · 三角肌 · 背阔肌 |  | `cable-standing-low-to-high-wood-chopper` |
| 594 | Cable Wood Chopper | 绳索伐木转体 | 绳索 | 腹斜肌 · 腹肌 · 三角肌 · 背阔肌 |  | `cable-wood-chopper` |
| 595 | Kneeling Cable Crunch | 跪姿绳索卷腹 | 绳索 | 腹肌 · 腹斜肌 |  | `kneeling-cable-crunch` |
| 596 | Pallof Press | 帕洛夫抗旋转推举 | 绳索 | 腹斜肌 · 腹肌 · 三角肌 |  | `pallof-press` |
| 597 | Standing High-to-Low Cable Chop | 站姿高位至低位绳索斜拉 | 绳索 | 腹斜肌 · 腹肌 · 三角肌 · 背阔肌 |  | `standing-high-to-low-cable-chop` |
| 598 | Abdominals Stretch Variation Four | 腹部拉伸变式四 | 自重 | 腹肌 · 背阔肌 |  | `abdominals-stretch-variation-four` |
| 599 | Abdominals Stretch Variation One | 腹部拉伸变式单 | 自重 | 腹肌 |  | `abdominals-stretch-variation-one` |
| 600 | Abdominals Stretch Variation Three | 腹部拉伸变式三 | 自重 | 腹肌 |  | `abdominals-stretch-variation-three` |
| 601 | Abdominals Stretch Variation Two | 腹部拉伸变式双 | 自重 | 腹肌 · 三角肌 |  | `abdominals-stretch-variation-two` |
| 602 | Bear Crawl | 熊爬 爬行 | 自重 | 腹肌 · 三角肌 · 股四头肌 · 肱三头肌 · 臀肌 |  | `bear-crawl` |
| 603 | Bench Dragon Flag | 凳上龙旗旗帜 | 自重 | 腹肌 · 背阔肌 |  | `bench-dragon-flag` |
| 604 | Bicycle Crunches | 空中单车卷腹 | 自重 | 腹肌 · 腹斜肌 |  | `bicycle-crunches` |
| 605 | Bird Dog | 鸟狗式 | 自重 | 腹肌 · 臀肌 · 下背部 · 三角肌 |  | `bird-dog` |
| 606 | Body Saw | 自重锯式 | 自重 | 腹肌 · 三角肌 · 背阔肌 · 臀肌 |  | `body-saw` |
| 607 | Bodyweight Russian Twist | 徒手俄罗斯转体 | 自重 | 腹斜肌 · 腹肌 |  | `bodyweight-russian-twist` |
| 608 | Captain's Chair Knee Raise | 罗马椅S椅上提膝 | 自重 | 腹肌 |  | `captains-chair-knee-raise` |
| 609 | Cat Camel | 猫式骆驼式 | 自重 | 腹肌 · 下背部 · 背阔肌 |  | `cat-camel` |
| 610 | Crunches | 仰卧卷腹 | 自重 | 腹肌 · 腹斜肌 |  | `crunches` |
| 611 | Dead Bug | 死重 死虫 | 自重 | 腹肌 · 三角肌 |  | `dead-bug` |
| 612 | Dead Bug Weighted | 死虫式负重 | 自重 | 腹肌 · 三角肌 |  | `dead-bug-weighted` |
| 613 | Decline Crunch | 下斜 卷腹 | 自重 | 腹肌 · 腹斜肌 |  | `decline-crunch` |
| 614 | Decline Sit-Up | 下斜 仰卧起坐 | 自重 | 腹肌 · 腹斜肌 |  | `decline-sit-up` |
| 615 | Dip Bar Knee Raise | 臂屈伸单杠提膝 | 自重 | 腹肌 · 肱三头肌 |  | `dip-bar-knee-raise` |
| 616 | Elbow Side Plank | 屈肘侧平板支撑 | 自重 | 腹斜肌 · 腹肌 · 髋外展肌 · 臀肌 |  | `elbow-side-plank` |
| 617 | Front Plank on Elbows | 前置平板支撑肘部 | 自重 | 腹肌 · 三角肌 · 臀肌 · 股四头肌 |  | `front-plank-on-elbows` |
| 618 | Half Kneeling Hip Flexor Rock | 半跪姿屈髋摇摆 | 自重 | 腹肌 · 股四头肌 · 臀肌 |  | `half-kneeling-hip-flexor-rock` |
| 619 | Hand Plank | 手平板支撑 | 自重 | 腹肌 · 三角肌 · 肱三头肌 · 臀肌 · 股四头肌 |  | `hand-plank` |
| 620 | Hanging Knee Raises | 悬垂膝平举 | 自重 | 腹肌 · 前臂 |  | `hanging-knee-raises` |
| 621 | Hanging Leg Raise | 悬垂举腿 | 自重 | 腹肌 · 前臂 |  | `hanging-leg-raise` |
| 622 | Hollow Body Hold | 空心支撑静力保持 | 自重 | 腹肌 · 腹斜肌 |  | `hollow-body-hold` |
| 623 | L-Sit Hold Parallel Bars | L坐静力保持双杠 | 自重 | 腹肌 · 股四头肌 · 肱三头肌 |  | `l-sit-hold-parallel-bars` |
| 624 | Leg Swings (Front to Back) | 腿摇摆前置至背 | 自重 | 腹肌 · 腘绳肌 · 臀肌 |  | `leg-swings-front-to-back` |
| 625 | Lying Straight Leg Raise | 仰卧直举腿 | 自重 | 腹肌 |  | `lying-straight-leg-raise` |
| 626 | Mountain Climber | 登山跑 | 自重 | 腹肌 · 三角肌 · 股四头肌 |  | `mountain-climber` |
| 627 | Open Book Rotation | 开放翻书式旋转 | 自重 | 腹斜肌 · 背阔肌 · 胸大肌 |  | `open-book-rotation` |
| 628 | Pilates Mermaid | 普拉提美人鱼侧伸展 | 自重 | 腹斜肌 · 背阔肌 · 腹肌 |  | `pilates-mermaid` |
| 629 | Press Sit-Up | 推举仰卧起坐 | 自重 | 腹肌 · 胸大肌 · 肱三头肌 · 三角肌 · 腹斜肌 |  | `press-sit-up` |
| 630 | Quadruped Thoracic Rotation | 四足跪姿胸椎旋转 | 自重 | 腹斜肌 · 背阔肌 · 三角肌后束 |  | `quadruped-thoracic-rotation` |
| 631 | Reverse Crunch | 反向卷腹 | 自重 | 腹肌 |  | `reverse-crunch` |
| 632 | RKC Plank | RKC强力平板支撑 | 自重 | 腹肌 · 臀肌 · 股四头肌 · 三角肌 · 腹斜肌 | 含英文 | `rkc-plank` |
| 633 | Roman Chair 45 Degree Side Bend | 罗马椅椅上45度体侧屈 | 自重 | 腹斜肌 · 腹肌 · 下背部 |  | `roman-chair-45-degree-side-bend` |
| 634 | Side Plank Lateral Raise | 侧平板支撑侧平举 | 自重 | 腹斜肌 · 腹肌 · 三角肌 · 髋外展肌 |  | `side-plank-lateral-raise` |
| 635 | Sit-Up | 仰卧起坐 | 自重 | 腹肌 · 腹斜肌 |  | `sit-up` |
| 636 | Spiderman Stretch | 蜘蛛侠拉伸 | 自重 | 腹肌 · 髋内收肌 · 臀肌 |  | `spiderman-stretch` |
| 637 | Thomas Test Hip Extension | 托马斯测试髋伸展 | 自重 | 腹肌 · 股四头肌 |  | `thomas-test-hip-extension` |
| 638 | Toes-to-Bar | 双脚尖至单杠 | 自重 | 腹肌 · 背阔肌 · 前臂 |  | `toes-to-bar` |
| 639 | V-Up | 两头起 | 自重 | 腹肌 · 腹斜肌 |  | `v-up` |
| 640 | Weighted Parallel Bar Straight Leg Raise | 负重双杠单杠直举腿 | 自重 | 腹肌 · 股四头肌 · 肱三头肌 |  | `weighted-parallel-bar-straight-leg-raise` |
| 641 | World’s Greatest Stretch | 世界最伟大拉伸 | 自重 | 腹肌 · 髋内收肌 · 腹斜肌 · 臀肌 · 背阔肌 |  | `worlds-greatest-stretch` |

## 有氧与体能（39）
| 序号 | 英文原名 | 当前中文译名 | 器械 | 目标肌群 | 标记 | clip_id |
|---:|---|---|---|---|---|---|
| 642 | Arc Trainer | 弧步训练机 | 有氧器械 | 臀肌 · 股四头肌 · 腘绳肌 · 小腿 · 背阔肌 |  | `arc-trainer` |
| 643 | Assault Bike | 风阻单车 | 有氧器械 | 股四头肌 · 臀肌 · 腘绳肌 · 胸大肌 · 背阔肌 · 肱三头肌 · 小腿 · 肱二头肌 |  | `assault-bike` |
| 644 | Backstroke Swim | 仰泳游泳 | 有氧器械 | 背阔肌 · 三角肌后束 · 三角肌 · 腹肌 · 股四头肌 |  | `backstroke-swim` |
| 645 | Battle Ropes | 战绳绳索 | 有氧器械 | 三角肌 · 前臂 · 腹肌 · 肱三头肌 · 背阔肌 · 股四头肌 |  | `battle-ropes` |
| 646 | Bounds | 跨步跳 | 有氧器械 | 臀肌 · 小腿 · 腘绳肌 · 股四头肌 |  | `bounds` |
| 647 | Breaststroke Swim | 蛙泳游泳 | 有氧器械 | 胸大肌 · 背阔肌 · 髋内收肌 · 股四头肌 · 臀肌 · 肱三头肌 · 腹肌 |  | `breaststroke-swim` |
| 648 | Butterfly Swim | 蝶泳 | 有氧器械 | 背阔肌 · 三角肌 · 胸大肌 · 腹肌 · 肱三头肌 · 下背部 · 臀肌 · 股四头肌 |  | `butterfly-swim` |
| 649 | Cycling Cooldown | 骑行冷身 | 有氧器械 | 股四头肌 · 臀肌 · 腘绳肌 · 小腿 · 腹肌 |  | `cycling-cooldown` |
| 650 | Cycling Intervals | 骑行间歇 | 有氧器械 | 股四头肌 · 臀肌 · 腘绳肌 · 小腿 · 腹肌 |  | `cycling-intervals` |
| 651 | Cycling Sprint | 骑行冲刺 | 有氧器械 | 股四头肌 · 臀肌 · 腘绳肌 · 小腿 · 腹肌 |  | `cycling-sprint` |
| 652 | Cycling Warmup | 骑行热身 | 有氧器械 | 股四头肌 · 臀肌 · 腘绳肌 · 小腿 · 腹肌 |  | `cycling-warmup` |
| 653 | Elliptical | 椭圆机 | 有氧器械 | 股四头肌 · 臀肌 · 腘绳肌 · 小腿 · 背阔肌 · 胸大肌 |  | `elliptical` |
| 654 | Freestyle Swim | 自由泳 | 有氧器械 | 背阔肌 · 三角肌 · 肱三头肌 · 腹肌 · 股四头肌 · 臀肌 |  | `freestyle-swim` |
| 655 | High Knees Running | 高位双膝跑步 | 有氧器械 | 腹肌 · 股四头肌 · 小腿 · 臀肌 |  | `high-knees-running` |
| 656 | Hiking | 徒步登山 | 有氧器械 | 小腿 · 股四头肌 · 臀肌 · 腘绳肌 · 肱三头肌 |  | `hiking` |
| 657 | Hill Climb Repeats | 坡度攀爬重复冲刺 | 有氧器械 | 股四头肌 · 臀肌 · 小腿 · 腘绳肌 |  | `hill-climb-repeats` |
| 658 | Incline Treadmill Walk | 爬坡快走 | 有氧器械 | 小腿 · 股四头肌 · 臀肌 · 腘绳肌 |  | `incline-treadmill-walk` |
| 659 | Indoor Cycling (Spin Bike) | 室内骑行动感单车 | 有氧器械 | 股四头肌 · 臀肌 · 腘绳肌 · 小腿 · 腹肌 |  | `indoor-cycling-spin-bike` |
| 660 | Long Run | 长慢跑 | 有氧器械 | 股四头肌 · 腘绳肌 · 小腿 · 臀肌 · 腹肌 |  | `long-run` |
| 661 | Lunge Sprint | 弓步蹲冲刺 | 有氧器械 | 股四头肌 · 臀肌 · 小腿 · 腘绳肌 · 腹肌 |  | `lunge-sprint` |
| 662 | Rowing Intervals | 划船间歇 | 有氧器械 | 股四头肌 · 背阔肌 · 腘绳肌 · 臀肌 · 肱二头肌 · 下背部 · 腹肌 |  | `rowing-intervals` |
| 663 | Rowing Sprint | 划船冲刺 | 有氧器械 | 股四头肌 · 背阔肌 · 腘绳肌 · 臀肌 · 肱二头肌 · 下背部 · 腹肌 |  | `rowing-sprint` |
| 664 | Running Cooldown | 跑步冷身 | 有氧器械 | 股四头肌 · 腘绳肌 · 小腿 · 臀肌 · 腹肌 |  | `running-cooldown` |
| 665 | Running Intervals | 跑步间歇 | 有氧器械 | 股四头肌 · 腘绳肌 · 小腿 · 臀肌 · 腹肌 |  | `running-intervals` |
| 666 | Shadow Boxing | 空击拳击 | 有氧器械 | 三角肌 · 腹肌 · 肱三头肌 · 腹斜肌 · 小腿 |  | `shadow-boxing` |
| 667 | Single Leg Bound | 单侧腿跨步跳 | 有氧器械 | 臀肌 · 小腿 · 股四头肌 · 腘绳肌 · 髋外展肌 |  | `single-leg-bound` |
| 668 | Ski Erg | 滑雪机 | 有氧器械 | 背阔肌 · 肱三头肌 · 腹肌 · 腘绳肌 · 臀肌 · 下背部 |  | `ski-erg` |
| 669 | Stair Climber | 爬楼机 | 有氧器械 | 臀肌 · 股四头肌 · 小腿 · 腘绳肌 |  | `stair-climber` |
| 670 | Steady State Ride | 恒速稳态骑行 | 有氧器械 | 股四头肌 · 臀肌 · 腘绳肌 · 小腿 · 腹肌 |  | `steady-state-ride` |
| 671 | Swim Kick Drill | 游泳踢专项练习 | 有氧器械 | 股四头肌 · 臀肌 · 腘绳肌 · 腹肌 · 小腿 |  | `swim-kick-drill` |
| 672 | Swim Pull Drill | 游泳拉专项练习 | 有氧器械 | 背阔肌 · 肱三头肌 · 三角肌 · 腹肌 |  | `swim-pull-drill` |
| 673 | Swim Sprint Intervals | 游泳冲刺间歇 | 有氧器械 | 背阔肌 · 三角肌 · 肱三头肌 · 腹肌 · 股四头肌 · 臀肌 |  | `swim-sprint-intervals` |
| 674 | Tempo Run | 慢速控制慢跑 | 有氧器械 | 股四头肌 · 腘绳肌 · 小腿 · 臀肌 · 腹肌 |  | `tempo-run` |
| 675 | Trail Run | 越野慢跑 | 有氧器械 | 股四头肌 · 腘绳肌 · 小腿 · 臀肌 · 腹肌 · 髋外展肌 |  | `trail-run` |
| 676 | Treadmill Run | 跑步机慢跑 | 有氧器械 | 股四头肌 · 腘绳肌 · 小腿 · 臀肌 · 腹肌 |  | `treadmill-run` |
| 677 | VersaClimber | 攀爬机 | 有氧器械 | 股四头肌 · 臀肌 · 背阔肌 · 三角肌 · 小腿 · 腹肌 |  | `versaclimber` |
| 678 | Steady-State Rowing Machine | 划船机有氧 | 杠杆器械 | 股四头肌 · 背阔肌 · 腘绳肌 · 臀肌 · 肱二头肌 · 下背部 · 腹肌 |  | `steady-state-rowing-machine` |
| 679 | Sled Pull | 拉雪橇 | 雪橇机 | 股四头肌 · 臀肌 · 背阔肌 · 小腿 · 前臂 · 肱二头肌 |  | `sled-pull` |
| 680 | Sled Push/Pull | 推雪橇拉 | 雪橇机 | 股四头肌 · 臀肌 · 小腿 · 腘绳肌 · 腹肌 · 肱三头肌 |  | `sled-push-pull` |
