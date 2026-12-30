# Myune Music v0.9.8 · Windows 桌面歌词

1. **窗口**　Dart 用 `Process.start` 启动独立的 C# WPF 子进程 `MyuneLyrics.exe`，由它创建无边框顶层窗。Flutter 主窗口保持原样。
2. **绘制**　WPF 用 `FormattedText.BuildGeometry` 生成字形，双层 `Path` 绘制描边和渐变填充。透明靠 `AllowsTransparency` 和透明背景，置顶靠 `Topmost`。锁定时通过 Win32 `SetWindowLongW` 切换 `WS_EX_TRANSPARENT`。
3. **同步**　主进程按播放进度计算行号，监听 `lyricLineIndexStream` 和播放状态变化。去重后经标准输入管道逐行发送 UTF-8 JSON `[原文, 译文, 锁定]`。只按行更新，不传进度或逐字时间戳。
4. **改动**　无新增 pub、Cargo 或 NuGet 包。新增 [Dart 控制器](lib/window/desktop_lyrics.dart)、[WPF 窗口](windows/lyrics/MyuneLyrics.cs)、[构建规则](windows/lyrics/CMakeLists.txt)和[测试](test/desktop_lyrics_test.dart)。[接入补丁](integration.patch)修改入口和托盘、设置页、详情页标题栏、歌词模型与解析器、Windows CMake 及说明。
5. **局限**　仅 Windows，需随播放器分发辅助程序。实测主窗隐藏后歌词窗仍可见并置顶，主进程退出后自动关闭。依赖已有中文译文，支持繁转简。纯文本 LRC 按字符推断译文，可能误判。测试中出现过上一首、下一首及音量增减快捷键注册失败，原因未确认。

![鼠标移入歌词后显示工具栏](../docs/images/controls.png)

## 复现

在仓库根目录运行 `.\build.ps1 -Target Prepare`，脚本会获取 [Myune v0.9.8](https://github.com/xiaobaimc/myune_music/tree/267c611ea44f7efff7b692a77b82f9a8f9d83867)，核对提交、应用补丁并复制四个新增文件。完整源码位于 `build/myune_music/`。使用本地上游仓库时，可传入 `-Upstream` 和带有该标签的仓库绝对路径。

构建使用 `.\build.ps1 -Target Player`。需 Git、Flutter 3.50.3、Rust、Visual Studio 的 C++ 桌面开发工具、Windows SDK 及 .NET Framework 4.8。发布时保留 `Release` 整个目录，两个 EXE 需在同一目录。测试使用 `flutter test test/desktop_lyrics_test.dart`。

在「设置 → 常规」或歌曲详情页的「词」按钮开关桌面歌词。拖动文字移动窗口，滚轮改字号，悬停可换色和复位，锁定后可从托盘菜单解锁。

上游的 [Apache 2.0 许可](LICENSE)和应用内第三方声明保持原样。这是第三方扩展。
