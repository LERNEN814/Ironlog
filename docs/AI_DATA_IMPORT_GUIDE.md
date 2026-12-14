# IronLog 数据迁移与 AI 整理指南（兼容 v2.0.0）

本文档用于指导用户或 AI 助手，将其他健身 App（如 Strong、Hevy、GymMane、FitNotes、OpenGym 或自建 Excel/CSV 表格）的历史训练记录与身体数据，清洗并转换为 **100% 兼容 IronLog 的本地 `.json` 备份文件**，随后在 IronLog「设置 -> 提醒与备份 -> 导入 JSON 备份」中直接选择该本地文件完成导入。

---

## 一、给 AI 助手的任务指令（使用前必读）

> **重要警告（原子全量替换）**：IronLog 的「导入 JSON 备份」会校验数据结构后，**全量覆盖**本机现有的自定义动作、训练记录、分化模板与身体数据（写入失败时会自动回滚，不会损坏原数据）。
> - 如果你在 IronLog 中**还没有数据**：直接将旧 App 数据转换为本文档规定的 JSON 即可。
> - 如果你在 IronLog 中**已经有新记录**：请先从 IronLog 导出当前的 `.json` 备份，交给 AI **合并去重后**再导入。

### 推荐给 AI 的提示词模板

```text
请严格阅读附件（或下文）的 IronLog 数据导入规范（docs/AI_DATA_IMPORT_GUIDE.md），
将我提供的旧健身 App 导出数据整理为一个合法、UTF-8 编码、可直接导入 IronLog 的 `.json` 文件。
要求：
1. 尽量把常见动作映射到内置动作库 ID（`exercise-dataset:XXXX`），确实没有匹配的动作才在 `exerciseTemplates` 中新建自定义动作并标注准确的 `bodyPart`、`equipment` 与 `targetMuscleIds`；
2. 所有训练重量与体重数值必须统一换算为千克（kg，若原数据为 lb 则除以 2.2046226218）；
3. `backupVersion` 设为 2，已完成训练的 `status` 设为 `"completed"`，每组 `completed` 设为 `true`，`setIndex` 按同动作从 0 递增；
4. 若不需要覆盖本机设置，`settings` 输出 `{}`；
5. 输出前按文档末尾自检清单核对所有字段类型与必填项。
```

---

## 二、顶层 JSON 结构（`BackupBundle`）

导出的文件必须是一个合法的 JSON 对象（UTF-8 无 BOM 或标准 UTF-8 均可，不要包含注释或尾随逗号）：

```json
{
  "backupVersion": 2,
  "exportedAt": "2026-12-14T10:00:00Z",
  "settings": {},
  "exerciseTemplates": [],
  "workoutSessions": [],
  "bodyMetrics": [],
  "workoutRoutineTemplates": []
}
```

| 顶层字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| `backupVersion` | `int` | 是 | **必须为 `2`（或 `1`）**，否则校验会报错 |
| `exportedAt` | `string` | 是 | ISO-8601 时间戳（推荐 UTC，如 `"2026-12-14T10:00:00Z"`） |
| `settings` | `object` | 否 | 应用偏好设置；跨 App 迁移建议设为 `{}` 以保留本机当前设置 |
| `exerciseTemplates` | `array` | 否 | 自定义动作模板列表（已匹配内置动作库 ID 的动作**无需**重复写入此数组） |
| `workoutSessions` | `array` | 否 | 历史训练记录列表 |
| `bodyMetrics` | `array` | 否 | 体重、体脂、围度等身体数据列表 |
| `workoutRoutineTemplates` | `array` | 否 | 分化训练模板列表 |

---

## 三、动作库与动作类型规范

### 3.1 内置动作库匹配规则（优先使用）

IronLog 已内置 **1,324** 个离线动作与动态演示，ID 格式统一为 `exercise-dataset:<4位数字>`。只要训练组（`WorkoutSession.sets[*].exerciseId`）或 `exerciseOrder` 引用了内置 ID，应用会自动关联中文化名称、动态演示和目标肌群热力图，**不需要**将其放进 `exerciseTemplates`。

以下是高频力量训练动作的已验证内置 ID 速查表：

#### 胸部（`chest`）
| 中文动作名 | 英文原名 | 内置 `exerciseId` | 器械 |
|---|---|---|---|
| 杠铃卧推 | barbell bench press | `exercise-dataset:0025` | `barbell` |
| 杠铃上斜卧推 | barbell incline bench press | `exercise-dataset:0047` | `barbell` |
| 杠铃下斜卧推 | barbell decline bench press | `exercise-dataset:0033` | `barbell` |
| 哑铃卧推 | dumbbell bench press | `exercise-dataset:0289` | `dumbbell` |
| 哑铃上斜卧推 | dumbbell incline bench press | `exercise-dataset:0314` | `dumbbell` |
| 哑铃飞鸟 | dumbbell fly | `exercise-dataset:0308` | `dumbbell` |
| 绳索站姿夹胸/飞鸟 | cable standing fly | `exercise-dataset:0227` | `cable` |
| 固定器械推胸 | lever chest press | `exercise-dataset:0576` | `leverage machine` |
| 双杠臂屈伸（胸） | chest dip | `exercise-dataset:0251` | `body weight` |
| 俯卧撑 | push-up | `exercise-dataset:0662` | `body weight` |

#### 背部（`back`）
| 中文动作名 | 英文原名 | 内置 `exerciseId` | 器械 |
|---|---|---|---|
| 杠铃硬拉（传统） | barbell deadlift | `exercise-dataset:0032` | `barbell` |
| 杠铃俯身划船 | barbell bent over row | `exercise-dataset:0027` | `barbell` |
| 杠铃潘德雷划船 | barbell pendlay row | `exercise-dataset:3017` | `barbell` |
| 引体向上（正握） | pull-up | `exercise-dataset:0652` | `body weight` |
| 反握引体向上 | chin-up | `exercise-dataset:1326` | `body weight` |
| 辅助引体向上 | assisted pull-up | `exercise-dataset:0017` | `leverage machine` |
| 高位下拉 | cable pulldown | `exercise-dataset:0198` | `cable` |
| 绳索宽距高位下拉 | cable lat pulldown full range of motion | `exercise-dataset:2330` | `cable` |
| 绳索坐姿划船 | cable seated row | `exercise-dataset:0861` | `cable` |
| 杠铃耸肩 | barbell shrug | `exercise-dataset:0095` | `barbell` |

#### 肩部（`shoulders`）
| 中文动作名 | 英文原名 | 内置 `exerciseId` | 器械 |
|---|---|---|---|
| 杠铃坐姿推举 | barbell seated overhead press | `exercise-dataset:0091` | `barbell` |
| 哑铃坐姿推肩 | dumbbell seated shoulder press | `exercise-dataset:0405` | `dumbbell` |
| 哑铃单臂推肩 | dumbbell one arm shoulder press | `exercise-dataset:0361` | `dumbbell` |
| 哑铃侧平举 | dumbbell lateral raise | `exercise-dataset:0334` | `dumbbell` |
| 哑铃前平举 | dumbbell front raise | `exercise-dataset:0310` | `dumbbell` |
| 哑铃俯身飞鸟（后束） | dumbbell rear fly | `exercise-dataset:0378` | `dumbbell` |
| 杠铃后束划船 | barbell rear delt row | `exercise-dataset:0076` | `barbell` |

#### 下肢（`upper legs` / `lower legs`）
| 中文动作名 | 英文原名 | 内置 `exerciseId` | 器械 |
|---|---|---|---|
| 杠铃深蹲（全蹲） | barbell full squat | `exercise-dataset:0043` | `barbell` |
| 杠铃颈前深蹲 | barbell front squat | `exercise-dataset:0042` | `barbell` |
| 杠铃高杠深蹲 | barbell high bar squat | `exercise-dataset:1436` | `barbell` |
| 杠铃低杠深蹲 | barbell low bar squat | `exercise-dataset:1435` | `barbell` |
| 杠铃罗马尼亚硬拉 (RDL) | barbell romanian deadlift | `exercise-dataset:0085` | `barbell` |
| 杠铃臀桥 | barbell glute bridge | `exercise-dataset:1409` | `barbell` |
| 倒蹬机腿举 | sled 45° leg press (side pov) | `exercise-dataset:1463` | `sled machine` |
| 器械腿屈伸 | lever leg extension | `exercise-dataset:0585` | `leverage machine` |
| 器械俯卧腿弯举 | lever lying leg curl | `exercise-dataset:0586` | `leverage machine` |
| 哑铃弓箭步 | dumbbell lunge | `exercise-dataset:0336` | `dumbbell` |
| 杠铃站姿提踵 | barbell standing calf raise | `exercise-dataset:1372` | `barbell` |
| 自重站姿提踵 | bodyweight standing calf raise | `exercise-dataset:1373` | `body weight` |

#### 手臂（`upper arms`）与腰腹（`waist`）
| 中文动作名 | 英文原名 | 内置 `exerciseId` | 器械 |
|---|---|---|---|
| 杠铃二头弯举 | barbell curl | `exercise-dataset:0031` | `barbell` |
| 曲杆杠铃弯举 | ez barbell curl | `exercise-dataset:0447` | `ez barbell` |
| 哑铃二头弯举 | dumbbell biceps curl | `exercise-dataset:0294` | `dumbbell` |
| 哑铃锤式弯举 | dumbbell hammer curl | `exercise-dataset:0313` | `dumbbell` |
| 杠铃仰卧臂屈伸 | barbell lying triceps extension | `exercise-dataset:0061` | `barbell` |
| 绳索下压（三头） | cable pushdown | `exercise-dataset:0201` | `cable` |
| V杆绳索下压 | cable triceps pushdown (v-bar) | `exercise-dataset:0241` | `cable` |
| 哑铃坐姿颈后臂屈伸 | dumbbell seated triceps extension | `exercise-dataset:2188` | `dumbbell` |
| 悬垂抬腿 | hanging leg raise | `exercise-dataset:0472` | `body weight` |
| 绳索跪姿卷腹 | cable kneeling crunch | `exercise-dataset:0175` | `cable` |
| 地面卷腹 | crunch floor | `exercise-dataset:0274` | `body weight` |

> 若旧 App 中的动作不在上述简表内：如无法确认准确的 4 位编号，**请不要猜测 `exercise-dataset:XXXX` 编号**，直接在 `exerciseTemplates` 中为它创建一个自定义动作条目即可。

---

### 3.2 自定义动作结构（`ExerciseTemplate`）

```json
{
  "id": "custom-hip-thrust",
  "name": "杠铃臀推",
  "category": "strength",
  "bodyPart": "upper legs",
  "equipment": "barbell",
  "targetMuscleIds": ["glutes", "hamstrings", "quadriceps"],
  "mediaImagePath": null,
  "mediaGifPath": null,
  "instructionSteps": [],
  "attribution": null,
  "source": "local",
  "defaultSets": 4,
  "defaultReps": 10,
  "createdAt": "2026-12-14T10:00:00Z",
  "updatedAt": "2026-12-14T10:00:00Z",
  "schemaVersion": 1
}
```

| 字段 | 类型 | 必填 | 默认/说明 |
|---|---|---|---|
| `id` | `string` | 是 | 全局唯一 ID（自定义建议使用 `"custom-..."` 或 UUID，避免与 `exercise-dataset:` 冲突） |
| `name` | `string` | 是 | 动作名称，非空，直接支持中文 |
| `category` | `string` | 否 | 动作类型：`"strength"`（力量，默认）、`"cardio"`（有氧）、`"mobility"`（柔韧/拉伸） |
| `bodyPart` | `string?` | 否 | 所属大部位，见下方 3.3 合法值表 |
| `equipment` | `string?` | 否 | 使用器械，见下方 3.4 合法值表 |
| `targetMuscleIds` | `string[]` | **强烈建议填写** | 目标肌群数组（第 1 项视为主肌群，其余为协同肌群）。**首页与统计页热力图完全依赖此字段计算分数** |
| `defaultSets` | `int` | 否 | 默认组数，必须 `> 0`，默认 `3` |
| `defaultReps` | `int` | 否 | 默认每组次数，必须 `> 0`，默认 `10` |
| `createdAt` | `string` | 是 | ISO-8601 时间戳 |
| `updatedAt` | `string` | 是 | ISO-8601 时间戳 |
| `schemaVersion` | `int` | 否 | 默认 `1` |

### 3.3 `bodyPart` 合法枚举（10 种）

| 枚举值 | 中文显示 | 枚举值 | 中文显示 |
|---|---|---|---|
| `"chest"` | 胸部 | `"back"` | 背部 |
| `"shoulders"` | 肩部 | `"upper arms"` | 上臂 |
| `"lower arms"` | 前臂 | `"upper legs"` | 大腿 |
| `"lower legs"` | 小腿 | `"waist"` | 腰腹 |
| `"neck"` | 颈部 | `"cardio"` | 有氧 |

### 3.4 `equipment` 合法枚举（28 种）

| 枚举值 | 中文显示 | 枚举值 | 中文显示 |
|---|---|---|---|
| `"barbell"` | 杠铃 | `"olympic barbell"` | 奥林匹克杠铃 |
| `"ez barbell"` | EZ 杠铃（曲杆） | `"trap bar"` | 六角杠铃 |
| `"dumbbell"` | 哑铃 | `"kettlebell"` | 壶铃 |
| `"cable"` | 绳索（龙门架） | `"rope"` | 绳索 |
| `"leverage machine"` | 杠杆/固定器械 | `"smith machine"` | 史密斯机 |
| `"sled machine"` | 雪橇/倒蹬机 | `"hammer"` | 锤式器械 |
| `"assisted"` | 辅助器械 | `"body weight"` | 自重 |
| `"weighted"` | 负重（腰带/背心） | `"band"` | 弹力带 |
| `"resistance band"` | 阻力带 | `"medicine ball"` | 药球 |
| `"stability ball"` | 瑜伽球 | `"bosu ball"` | BOSU 球 |
| `"wheel roller"` | 腹肌轮 | `"roller"` | 滚轮 |
| `"stationary bike"` | 固定自行车 | `"elliptical machine"` | 椭圆机 |
| `"stepmill machine"` | 登阶机 | `"skierg machine"` | 滑雪机 |
| `"upper body ergometer"` | 上肢功率车 | `"tire"` | 轮胎 |

### 3.5 `targetMuscleIds` 标准肌群 ID（14 个解剖热力图区域）

| 标准 ID | 中文部位 | 可识别兼容别名（导入热力图均支持） |
|---|---|---|
| `"pectorals"` | 胸大肌 | `"chest"` |
| `"deltoids"` | 三角肌 | `"delts"`, `"shoulders"`, `"rear_deltoids"` |
| `"biceps"` | 肱二头肌 | — |
| `"triceps"` | 肱三头肌 | — |
| `"forearms"` | 前臂 | `"forearm"` |
| `"abs"` | 腹肌 | `"abdomen"`, `"waist"`, `"core"` |
| `"obliques"` | 腹外斜肌 | — |
| `"trapezius"` | 斜方肌 | `"traps"` |
| `"lats"` | 背阔肌 | `"back"`, `"upper back"`, `"upper_back"` |
| `"lower_back"` | 下背部 | `"lower back"`, `"lowerback"`, `"spine"` |
| `"glutes"` | 臀肌 | `"abductors"` |
| `"quadriceps"` | 股四头肌 | `"quads"`, `"adductors"` |
| `"hamstrings"` | 腘绳肌 | — |
| `"calves"` | 小腿 | `"legs"` |

---

## 四、训练记录与训练组规范（`workoutSessions`）

### 4.1 `WorkoutSession` 字段

```json
{
  "id": "session-20261210-push",
  "startedAt": "2026-12-10T10:30:00Z",
  "endedAt": "2026-12-10T11:25:00Z",
  "templateId": null,
  "notes": "推日状态不错，卧推最后一组微弱力竭",
  "exerciseOrder": ["exercise-dataset:0025", "exercise-dataset:0314"],
  "sets": [],
  "status": "completed",
  "sleepQuality": 4,
  "energyLevel": 5,
  "schemaVersion": 2
}
```

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| `id` | `string` | 是 | 全局唯一训练 ID |
| `startedAt` | `string` | 是 | 训练开始时间（ISO-8601） |
| `endedAt` | `string?` | 建议填写 | 训练结束时间（ISO-8601） |
| `templateId` | `string?` | 否 | 关联的分化计划模板 ID（`workoutRoutineTemplates[*].id`）或 `null` |
| `notes` | `string?` | 否 | 训练备注 |
| `exerciseOrder` | `string[]` | **建议填写** | 本次训练各动作的有序 `exerciseId` 列表（去重后按顺序排列） |
| `sets` | `ExerciseSet[]` | 是 | 训练组列表 |
| `status` | `string` | 是 | 历史记录**必须填 `"completed"`**（仅正在进行/暂停中记录为 `"active"` / `"paused"`） |
| `sleepQuality` | `int?` | 否 | 训练后睡眠质量自评：**`1..5` 整数**（1=很差，5=极佳）或 `null` |
| `energyLevel` | `int?` | 否 | 训练后精力状态自评：**`1..5` 整数**（1=疲惫，5=爆棚）或 `null` |
| `schemaVersion` | `int` | 否 | 推荐 `2` |

### 4.2 `ExerciseSet` 字段（极其关键）

```json
{
  "id": "set-20261210-1",
  "exerciseId": "exercise-dataset:0025",
  "setIndex": 0,
  "reps": 8,
  "weight": 80.0,
  "unit": "kg",
  "rpe": 8.5,
  "setType": "working",
  "completed": true,
  "note": null
}
```

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| `id` | `string` | 是 | 全局唯一组 ID |
| `exerciseId` | `string` | 是 | 对应内置动作 ID（`exercise-dataset:XXXX`）或 `exerciseTemplates[*].id` |
| `setIndex` | `int` | 是 | **每个动作内部从 `0` 开始连续递增**（第 1 组为 `0`，第 2 组为 `1`……） |
| `reps` | `int` | 是 | 次数，必须 `> 0` |
| `weight` | `number` | 是 | **必须统一以千克（kg）存储！**即使旧数据按磅（lb）记录，也必须先除以 `2.2046226218` 写入此字段（自重无负重动作填 `0.0`） |
| `unit` | `string` | 否 | 录入来源单位标签：`"kg"`（推荐统一填 `"kg"`）或 `"lb"`。**注意**：IronLog 的总容量、热力图负荷、PR 和 1RM 引擎均直接将 `weight` 视为千克数值 |
| `rpe` | `number?` | 否 | 主观疲劳度 `0.0 ~ 10.0`（或 `null`）。填写 `rpe` 后，1RM 引擎会结合隐含保留次数（`RIR = 10 - RPE`）修正估测上限 |
| `setType` | `string` | 否 | 组类型枚举：`"working"`（正式组，默认）、`"warmup"`（热身组）、`"drop"`（递减组）、`"failure"`（力竭组） |
| `completed` | `bool` | **必须 `true`** | 历史导入组**必须为 `true`**；`completed: false` 的组不会被热力图、容量、1RM 和 PR 统计 |
| `note` | `string?` | 否 | 单组备注 |

> **1RM 与热力图统计提示**：
> - 1RM 中心仅统计 `completed == true`、`setType != "warmup"`、`weight > 0` 且 `reps > 0` 的组。
> - 热力图仅统计 `completed == true` 的组，并按 `weight * reps`（每组容量）均分到动作的 `targetMuscleIds`。对于**纯自重无负重动作**（`weight == 0`），其 1RM 与负荷权重为 0，仍会正常出现在训练历史与日历中；若需要体现自重刺激强度（例如引体向上或加负重臂屈伸），仅在用户确实填了负重或用户明确指示折算体重时写入 `weight`。

---

## 五、身体数据规范（`bodyMetrics`）

```json
{
  "id": "metric-20261214-w",
  "measuredAt": "2026-12-14T00:00:00Z",
  "type": "weight",
  "value": 74.6,
  "unit": "kg",
  "note": "晨起空腹体重",
  "schemaVersion": 1
}
```

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| `id` | `string` | 是 | 全局唯一 ID |
| `measuredAt` | `string` | 是 | 测量时间（ISO-8601） |
| `type` | `string` | 是 | 仅允许以下 4 种之一：`"weight"`（体重）、`"bodyFat"`（体脂率）、`"waist"`（腰围）、`"custom"`（自定义指标） |
| `value` | `number` | 是 | 有限非负浮点数（`>= 0`）。**当 `type` 为 `"weight"` 时，必须换算为千克（kg）存储！** |
| `unit` | `string` | 是 | 非空字符串：体重填 `"kg"`，体脂率填 `"%"`，腰围填 `"cm"`，`custom` 填实际单位（如 `"cm"`） |
| `note` | `string?` | 否 | 备注（当 `type` 为 `"custom"` 时建议在此写明指标名，如 `"胸围"`、`"臂围"`） |
| `schemaVersion` | `int` | 否 | 默认 `1` |

---

## 六、分化计划模板（`workoutRoutineTemplates`）与设置（`settings`）

### 6.1 `WorkoutRoutineTemplate`（可选）

如果旧 App 里有“推/拉/腿”或“胸肩日”等保存好的分化计划，可导入到 `workoutRoutineTemplates`：

```json
{
  "id": "routine-push",
  "name": "推胸肩三头日",
  "sourceSessionId": null,
  "exercises": [
    {
      "exerciseSnapshot": {
        "id": "exercise-dataset:0025",
        "name": "barbell bench press",
        "category": "strength",
        "bodyPart": "chest",
        "equipment": "barbell",
        "targetMuscleIds": ["pectorals", "triceps", "delts"],
        "defaultSets": 4,
        "defaultReps": 8,
        "createdAt": "2026-12-14T10:00:00Z",
        "updatedAt": "2026-12-14T10:00:00Z",
        "schemaVersion": 1
      },
      "defaultSets": 4,
      "defaultReps": 8,
      "defaultWeight": 80.0
    }
  ],
  "createdAt": "2026-12-14T10:00:00Z",
  "updatedAt": "2026-12-14T10:00:00Z",
  "schemaVersion": 1
}
```
> 注意：`defaultWeight` 同样以 **kg** 为单位。

### 6.2 `AppSettings` 合法字段（跨 App 迁移建议留 `{}`）

| 字段 | 合法取值 | 默认值 |
|---|---|---|
| `weightUnit` | `"kg"` \| `"lb"` | `"kg"` |
| `themeMode` | `"system"` \| `"light"` \| `"dark"` | `"system"` |
| `defaultRestSeconds` | `30` ~ `600`（整数秒） | `90` |
| `restAlertMode` | `"headphoneOnly"` \| `"mediaAuto"` \| `"vibrateOnly"` \| `"silent"` | `"headphoneOnly"` |
| `restVibrationEnabled` | `bool` | `true` |
| `remindersEnabled` | `bool` | `false` |
| `bodyArtSex` | `"male"` \| `"female"` | `"male"` |
| `heatmapTone` | `"ember"` \| `"green"` \| `"blue"` \| `"mono"` | `"ember"` |
| `pinnedExerciseIds` | `string[]` | `[]` |
| `templateOrder` | `string[]` | `[]` |
| `exerciseRestSeconds` | `Map<string, int>`（`30..600`） | `{}` |

---

## 七、常见其他健身 App 迁移映射建议

| 来源 App | 导出格式 | AI 清洗重点 |
|---|---|---|
| **Strong / Hevy** | CSV | 按 `Date` + `Workout Name` 聚合为 `WorkoutSession`；注意 Strong/Hevy 常按磅 `lbs` 导出，务必检查表头 `Weight` 单位并换算为 `kg`；`Set Order` 如果是 `W` 则映射 `setType: "warmup"`、`D` 映射 `"drop"`、`F` 映射 `"failure"` |
| **FitNotes** | CSV / SQLite | `Category` 映射到 `bodyPart`；原数据若缺失秒数，时间戳补全为 `T12:00:00Z`；体脂/体重表拆分为 `bodyMetrics` |
| **GymMane / OpenGym** | JSON / SQLite | 两者的肌肉命名与本文 3.5 表高度接近，注意保留每次训练的动作顺序到 `exerciseOrder` |
| **Excel / 备忘录** | 文本 / 表格 | 将如 `"卧推 80x10x4"` 拆解为 4 条 `ExerciseSet`（`setIndex: 0..3`, `weight: 80.0`, `reps: 10`, `completed: true`） |

---

## 八、完整可直接导入的 JSON 示例

以下完整 JSON 已通过 IronLog 严格校验测试，AI 可直接作为结构模板使用：

```json
{
  "backupVersion": 2,
  "exportedAt": "2026-12-14T10:00:00Z",
  "settings": {},
  "exerciseTemplates": [
    {
      "id": "custom-barbell-hip-thrust",
      "name": "杠铃臀推",
      "category": "strength",
      "bodyPart": "upper legs",
      "equipment": "barbell",
      "targetMuscleIds": ["glutes", "hamstrings", "quadriceps"],
      "instructionSteps": [],
      "source": "local",
      "defaultSets": 4,
      "defaultReps": 10,
      "createdAt": "2026-12-14T10:00:00Z",
      "updatedAt": "2026-12-14T10:00:00Z",
      "schemaVersion": 1
    }
  ],
  "workoutSessions": [
    {
      "id": "session-20261212-push",
      "startedAt": "2026-12-12T10:30:00Z",
      "endedAt": "2026-12-12T11:25:00Z",
      "templateId": "routine-upper-push",
      "notes": "上肢推日，状态良好",
      "exerciseOrder": [
        "exercise-dataset:0025",
        "exercise-dataset:0405",
        "custom-barbell-hip-thrust"
      ],
      "sets": [
        {
          "id": "set-1",
          "exerciseId": "exercise-dataset:0025",
          "setIndex": 0,
          "reps": 10,
          "weight": 60.0,
          "unit": "kg",
          "rpe": 6.0,
          "setType": "warmup",
          "completed": true,
          "note": "热身组"
        },
        {
          "id": "set-2",
          "exerciseId": "exercise-dataset:0025",
          "setIndex": 1,
          "reps": 8,
          "weight": 85.0,
          "unit": "kg",
          "rpe": 8.5,
          "setType": "working",
          "completed": true,
          "note": null
        },
        {
          "id": "set-3",
          "exerciseId": "exercise-dataset:0405",
          "setIndex": 0,
          "reps": 10,
          "weight": 44.0,
          "unit": "kg",
          "rpe": 8.0,
          "setType": "working",
          "completed": true,
          "note": "哑铃双侧总重或单侧请保持前后一致"
        },
        {
          "id": "set-4",
          "exerciseId": "custom-barbell-hip-thrust",
          "setIndex": 0,
          "reps": 10,
          "weight": 100.0,
          "unit": "kg",
          "rpe": 8.5,
          "setType": "working",
          "completed": true,
          "note": null
        }
      ],
      "status": "completed",
      "sleepQuality": 4,
      "energyLevel": 5,
      "schemaVersion": 2
    }
  ],
  "bodyMetrics": [
    {
      "id": "metric-20261212-weight",
      "measuredAt": "2026-12-12T00:00:00Z",
      "type": "weight",
      "value": 74.5,
      "unit": "kg",
      "note": "晨起空腹",
      "schemaVersion": 1
    },
    {
      "id": "metric-20261212-bf",
      "measuredAt": "2026-12-12T00:00:00Z",
      "type": "bodyFat",
      "value": 15.2,
      "unit": "%",
      "note": null,
      "schemaVersion": 1
    }
  ],
  "workoutRoutineTemplates": [
    {
      "id": "routine-upper-push",
      "name": "上肢推日模板",
      "sourceSessionId": null,
      "exercises": [
        {
          "exerciseSnapshot": {
            "id": "exercise-dataset:0025",
            "name": "barbell bench press",
            "category": "strength",
            "bodyPart": "chest",
            "equipment": "barbell",
            "targetMuscleIds": ["pectorals"],
            "defaultSets": 4,
            "defaultReps": 8,
            "createdAt": "2026-12-14T10:00:00Z",
            "updatedAt": "2026-12-14T10:00:00Z",
            "schemaVersion": 1
          },
          "defaultSets": 4,
          "defaultReps": 8,
          "defaultWeight": 85.0
        }
      ],
      "createdAt": "2026-12-14T10:00:00Z",
      "updatedAt": "2026-12-14T10:00:00Z",
      "schemaVersion": 1
    }
  ]
}
```

---

## 九、AI 输出前自检清单

- [ ] **JSON 语法严格合法**：UTF-8 编码，无 `//` 注释、无多余尾随逗号，可通过 `json.loads()` / `JSON.parse()`。
- [ ] **版本与时间戳**：`backupVersion` 为 `2`，`exportedAt` / `startedAt` / `measuredAt` / `createdAt` / `updatedAt` 均为合法 ISO-8601 字符串。
- [ ] **ID 唯一且一致**：所有 `sets[*].exerciseId` 都能匹配到内置 `exercise-dataset:XXXX` 或 `exerciseTemplates[*].id`；`session.id`、`set.id`、`metric.id` 均无重复。
- [ ] **重量已转 kg**：`ExerciseSet.weight`、`BodyMetric(type="weight").value`、`WorkoutRoutineExercise.defaultWeight` 均已完成 `lb -> kg` 换算。
- [ ] **完成态与序号**：历史训练 `status == "completed"`，每组 `completed == true`，每个动作的 `setIndex` 从 `0` 起连续编号，`reps > 0`、`weight >= 0`。
- [ ] **肌群完整**：每个自定义动作都有非空 `targetMuscleIds`（使用 3.5 标准 ID），以保证热力图正常渲染。
