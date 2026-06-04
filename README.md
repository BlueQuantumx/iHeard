# iHeard

macOS 原生应用，自动捕获系统音频输出并录制为 ALAC 无损音频文件，根据当前播放信息自动切分与命名。

## 功能

-   **系统音频捕获** — 基于 Core Audio Process Tap 捕获 macOS 系统音频输出
-   **无损录制** — Apple Lossless (ALAC) 编码，输出 `.m4a` 文件
-   **自动切分** — 读取其他 App 的播放信息，曲目切换时自动分文件
-   **智能命名** — 按"艺人 - 曲名.m4a"格式化文件名
-   **元数据写入** — 写入标题/艺人/专辑等可用元数据
-   **专辑归档** — 按专辑名分目录保存，未知专辑归入同一目录
-   **完整曲目保存** — 只保存从头开始的完整歌曲，跳过中途片段
-   **去重录制** — 记录已录制曲目，避免重复录音

## 系统要求

-   macOS 14.2+
-   系统音频录制权限

## 使用说明

1. 启动 iHeard
2. 在 Settings 中选择录音输出文件夹
3. 点击 **Start Recording**，授权系统音频录制权限
4. 播放音乐（Apple Music / Spotify / 浏览器等）
5. iHeard 自动检测曲目切换，生成独立无损文件
6. 点击 **Stop Recording** 结束

## 技术架构

| 模块 | 技术 |
|------|------|
| 音频捕获 | Core Audio Process Tap + private aggregate device |
| 无损编码 | AVAssetWriter + kAudioFormatAppleLossless |
| 播放信息 | mediaremote-adapter (Perl + CoreFoundation) |
| 数据存储 | SwiftData |
| 去重 | JSON 序列化 (`.heard_recorded.json`) |
| UI | SwiftUI + AppKit (NSOpenPanel) |

## 项目结构

```
iHeard/
├── Models/           数据模型
├── Services/         核心服务（捕获/编码/监听/会话）
├── ViewModels/       UI 状态管理
├── Views/            SwiftUI 界面
├── Utilities/        工具类（文件名生成/去重存储）
├── iHeardApp.swift    App 入口
├── iHeard.entitlements 沙箱权限
Vendor/
├── mediaremote-adapter.pl  播放信息适配器
├── MediaRemoteAdapter.framework
docs/
├── dev.md            开发指南
```

## 构建

```bash
xcodebuild -project iHeard.xcodeproj -scheme iHeard -configuration Debug build
open ~/Library/Developer/Xcode/DerivedData/iHeard-*/Build/Products/Debug/iHeard.app
```

## 许可

MIT
