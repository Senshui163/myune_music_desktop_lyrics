# Myune Music 桌面歌词增强版

为 [Myune Music](https://github.com/xiaobaimc/myune_music) 增加一个独立的 Windows 桌面歌词窗口。原文在上，简体中文译文在下。把播放器收进托盘，歌词依然留在桌面上。

**Windows x64** · 基于上游 [v0.9.8](https://github.com/xiaobaimc/myune_music/releases/tag/v0.9.8) · 社区维护的测试版

![透明桌面歌词效果](docs/images/desktop.png)

## 下载与运行

1. 打开本仓库的 [**Releases**](https://github.com/Senshui163/myune_music_desktop_lyrics/releases)，在对应版本的 **Assets** 中下载文件名以 `windows-x64.zip` 结尾的压缩包。GitHub 自动生成的 `Source code` 只包含源码。
2. 先退出正在运行的原版，将 ZIP 完整解压到独立目录。两个版本会共用原有歌单和偏好设置。
3. 打开 `MyuneMusic` 里的 **`myune_music.exe`**。请保留同目录的 `MyuneLyrics.exe`、DLL 及 `data` 文件夹。

当前测试版未经数字签名。应用内检查更新指向上游，安装上游版本可能覆盖桌面歌词功能。请通过本仓库的 Releases 获取增强版更新。

## 使用

| 操作 | 方法 |
| --- | --- |
| 显示或隐藏 | 设置 → 常规 → 桌面歌词，或点击歌曲详情页左上角的「词」 |
| 移动位置 | 按住歌词文字拖动 |
| 调整字号 | 滚动鼠标滚轮，或在悬浮工具栏点击 A− / A+ |
| 换色或复位 | 将鼠标移到歌词文字上，再点击对应按钮 |
| 锁定鼠标穿透 | 在设置或托盘菜单中锁定，右键播放器托盘图标可解锁 |

![鼠标移入后显示工具栏](docs/images/controls.png)

## 如何显示双语

支持播放器原有的内嵌歌词和同名外置 LRC。把 UTF-8 编码的 `示例.lrc` 放在 `示例.mp3` 旁边，原文和译文共用时间戳，例如

```text
[00:05.00]風に揺れる小さな花
[00:05.00]在风中轻轻摇曳的小花
```

切到其他歌曲再切回来即可重新读取。如果内嵌歌词只有原文，可在「设置 → 个性化 → 歌词来源优先级」中将外置 LRC 调到前面。

桌面歌词目前按行同步。已有繁体中文译文会转成简体，没有译文时只显示原文。应用不会自动把外语翻译成中文。

## 参与开发

本仓库保存桌面歌词新增源码、测试及上游接入补丁。构建脚本会获取固定版本的上游源码，核对提交并应用改动。详见[实现与构建说明](player/README.md)。

- [Flutter 控制器](player/lib/window/desktop_lyrics.dart) 根据播放器当前行向子进程发送文字。
- [C# / WPF 歌词窗口](player/windows/lyrics/MyuneLyrics.cs) 负责绘制、拖动和鼠标穿透。
- [接入补丁](player/integration.patch) 包含播放器入口、歌词选择、设置、托盘与 Windows 构建改动。

本地测试曾出现切换歌曲、调节音量的全局快捷键注册失败。反馈问题时请说明 Windows 版本、缩放比例、歌词格式和复现步骤，避免附带私人文件或完整歌曲。

感谢 [xiaobaimc](https://github.com/xiaobaimc) 和原项目贡献者。本项目是社区衍生版，保留上游 [Apache License 2.0](LICENSE) 及第三方声明。参见[改动记录](CHANGELOG.md)。
