# IronLog Flutter App (`v2.0.0`)

本目录包含 **IronLog v2.0.0** 的 Flutter 客户端代码与 Android 原生服务模块。完整产品介绍与特性说明请参阅根目录 [README.md](../README.md)。

## 常用开发命令

在 `flutter_app/` 目录下执行：

```bash
# 获取依赖
flutter pub get

# 如有修改 @freezed / @JsonSerializable 模型，重新生成代码
dart run build_runner build --delete-conflicting-outputs

# 静态分析与全量测试
flutter analyze
flutter test --concurrency=1

# 构建 Android Release APK
flutter build apk --release
```

## 本地资源说明

以下大型离线动作资产目录已加入 `.gitignore`，未包含在 Git 源码仓库中：
- `assets/exercises/data/exercises.json`
- `assets/exercises/images/`
- `assets/exercises/videos/`

直接体验完整离线动作库与演示，建议从 [GitHub Releases](https://github.com/LERNEN814/ironlog/releases/latest) 下载已打包好的 Release APK。

## 第三方许可声明

见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) 与根目录 [`../NOTICE`](../NOTICE)。
