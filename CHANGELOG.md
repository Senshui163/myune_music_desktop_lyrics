# 改动记录

## v0.9.8-lyrics.1 · Windows x64 测试版

基于 [xiaobaimc/myune_music，提交 267c611](https://github.com/xiaobaimc/myune_music/commit/267c611ea44f7efff7b692a77b82f9a8f9d83867)。

- 新增独立 WPF 透明置顶窗口，支持原文和简体中文译文按行显示。
- 新增拖动、字号、换色、复位和鼠标穿透，记忆位置、字号和颜色。
- 在常规设置、歌曲详情页及托盘菜单增加控制入口。
- 主窗口隐藏时保留歌词，主进程退出时关闭歌词窗口。
- 新增 Windows 构建规则及双语选择、切歌和跳转测试。

### 构建记录

本次便携包沿用上游 v0.9.8 Windows x64 发布包的启动器、原生库及资源。使用 Flutter 3.50.3 重新编译应用层 `data/app.so`，并加入由 .NET Framework 编译的 `MyuneLyrics.exe`、说明及许可。仓库提供了从源码构建的脚本。

上游原包 SHA-256 为 `270a6ca8aa6275fd11bdcfd1f60b740ebc0b06b6a3a7fcc5f862248c37e97e33`。

本次测试包 `MyuneMusic-v0.9.8-lyrics.1-windows-x64.zip` 的 SHA-256 为 `1e8656cd002c1908b2f402cf59980fc736947d2adc7268b9a1e68b22bc04d244`。

### 已知限制

- Windows 专用，仅按行更新。纯文本 LRC 的译文依靠字符判断，可能误判。
- 不包含自动翻译。初次发布未经数字签名。
- 仍沿用上游的更新检查和本地数据目录。部分全局快捷键在一轮本机测试中未注册成功。
