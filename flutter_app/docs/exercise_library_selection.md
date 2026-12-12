# 动作库选型

本版本选用 [hasaneyldrm/exercises-dataset](https://github.com/hasaneyldrm/exercises-dataset)，锁定提交 `7455efae41b330c265e7cd4b78dfa848e7ce5ebd`。

该数据集包含 1,324 个动作、动作分类、器械、目标肌群、次要肌群、十种语言的步骤说明、180x180 缩略图和 GIF 动图。数据与动作图片分开审查：仓库代码、数据结构和文字说明为 MIT；`images/` 与 `videos/` 中的媒体属于 Gym visual，要求保留 `© Gym visual - https://gymvisual.com/`，且其复用受 Gym visual 条款约束。根据本项目当前非商用授权范围，媒体已经随本地开发包接入；发布任何对外分发版本前仍应复核该媒体授权条款。当前资源约 155 MB，已知会明显增加 APK/安装体积。

对比候选：`yuhonas/free-exercise-db` 使用 Unlicense，数据和图片结构清晰，但约 800+ 动作，主要是静态图片，没有本需求所需的 GIF；`mohamedatef90/exercise-library` 声称有 GIF 和肌群数据，但缺少可确认的许可证信息。因此当前主选数据集最符合“动图 + 文字 + 肌群”需求。

导入层只把上游记录转换为 IronLog 自己的 `ExerciseTemplate`，并通过稳定的 `exerciseMuscleAliases` 映射到既有肌群 ID。历史训练记录保存自己的动作 ID 和动作快照，不依赖远程 URL；上游名称或分类改变时不应重写历史数据。
