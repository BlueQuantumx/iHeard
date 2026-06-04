# iHeard 开发指南

## 项目结构

```
iHeard/
├── iHeardApp.swift                          App 入口，SwiftData 初始化
├── iHeard.entitlements                      沙箱权限（读写用户选定文件）
│
├── Models/
│   ├── Recording.swift                     SwiftData 模型，录音记录持久化
│   └── CaptureSource.swift                 捕获源配置（系统全局/指定 App）
│
├── Services/
│   ├── NowPlayingMonitor.swift             播放信息监听
│   ├── AudioCaptureEngine.swift            系统音频捕获
│   ├── AudioEncoder.swift                  ALAC 无损编码
│   └── RecordingSession.swift              录制会话协调器
│
├── ViewModels/
│   └── RecordingViewModel.swift            UI 状态管理，连接 View 和 Service
│
├── Views/
│   ├── ContentView.swift                   主界面三栏布局
│   ├── RecordingControls.swift             录制控制面板
│   ├── NowPlayingDisplay.swift             当前曲目信息展示
│   ├── RecordingsList.swift                录音历史列表
│   └── SettingsView.swift                  输出文件夹设置
│
├── Utilities/
│   ├── FileNameGenerator.swift             元数据 → 文件名生成
│   └── RecordedTracksStore.swift           已录制曲目去重存储
│
Vendor/
├── mediaremote-adapter.pl                  Perl 适配器脚本
├── MediaRemoteAdapter.framework            绕过 macOS 15.4+ MediaRemote 限制的 helper
```

## 数据流

```
系统音频输出
    │
    ▼
Core Audio Process Tap ─── private aggregate device ─── CMSampleBuffer
    │
    ▼
AVAssetWriterInput ─── ALAC .m4a 文件
    │
    │  ← mediaremote-adapter 检测到曲目切换
    ▼
finalizeCurrentTrack()
    ├── 录制时长 ≥ 预期时长 × 85% → 保存到 SwiftData
    └── 否则 → 删除部分文件
```

## 核心模块

### NowPlayingMonitor

-   通过 `Process` 启动 `/usr/bin/perl` 执行 `mediaremote-adapter.pl stream`
-   解析 stdout 输出的 JSON，获取曲目元数据（标题/艺人/专辑/时长/进度）
-   通过 `contentItemIdentifier` 检测曲目切换
-   `hasInitialTrack` 标志确保首次检测不触发 `onTrackChanged`
-   曲目变更回调 → `RecordingSession.handleTrackChange()`

**依赖**: Vendor/mediaremote-adapter.pl, Vendor/MediaRemoteAdapter.framework

### AudioCaptureEngine

-   使用 `AudioHardwareCreateProcessTap` 创建全局系统音频 tap
-   将 tap 挂到 private aggregate device，并通过 `AudioDeviceIOProcID` 接收音频
-   将 `AudioBufferList` 转换为音频 `CMSampleBuffer`
-   音频 `CMSampleBuffer` → `RecordingSession.handleAudioSample()`

**权限**: 系统音频录制，TCC 控制，通过 `NSAudioCaptureUsageDescription` 说明

### AudioEncoder

-   基于 `AVAssetWriter` + `kAudioFormatAppleLossless`
-   **必需**: `AVEncoderBitDepthHintKey`（ALAC 编码器要求）
-   `open(sampleRate:channels:)` → 创建 `.m4a` 文件
-   `write(_ sampleBuffer:)` → 追加音频帧
-   `close()` → `async`，使用 `withCheckedContinuation` 避免阻塞主线程

### RecordingSession

录制会话的核心协调器，状态机：

```
Idle
  └─ startRecording() → WaitingForFreshTrack
                              │
                         onInfoUpdated (elapsedTime < 3s)
                              │
                              ▼
                    Recording (文件写入中)
                              │
                         onTrackChanged
                              │
                              ▼
                    Finalizing
                      ├── 完整 → 保存到 SwiftData + 标记已录制
                      └── 部分 → 删除文件
                              │
                         新曲目新鲜？
                      ├── 是 → Recording
                      └── 否 → WaitingForFreshTrack
```

**关键规则**:
-   只录制 `elapsedTime < 3` 的新鲜曲目（从开头开始）
-   录制时长 ≥ 预期时长 × 85% 才保存（有 duration 元数据）
-   无 duration 元数据 → 至少录制 30 秒才算完整
-   `RecordedTracksStore` 去重，已录曲目跳过

### RecordingViewModel

-   `ObservableObject`，通过 `@Published` 驱动 UI
-   管理 `NSOpenPanel` 选择输出文件夹
-   管理安全范围书签（`NSURL.bookmarkData`）
-   定时轮询 `RecordingSession` 状态更新 UI

## 构建与调试

### 环境

-   Xcode 26.4+
-   macOS 26.4 (SDK)
-   Swift 5.0
-   CMake（用于构建 MediaRemoteAdapter.framework）

### 构建步骤

```bash
# 1. 构建 mediaremote-adapter framework（首次）
git clone https://github.com/ungive/mediaremote-adapter.git /tmp/ma
cd /tmp/ma && mkdir build && cd build
cmake .. && cmake --build .

# 2. 拷贝到 Vendor/
cp -R build/MediaRemoteAdapter.framework /path/to/iHeard/Vendor/
cp bin/mediaremote-adapter.pl /path/to/iHeard/Vendor/

# 3. 构建 App
xcodebuild -project iHeard.xcodeproj -scheme iHeard -configuration Debug build
```

### 构建配置要点

-   `ENABLE_USER_SCRIPT_SANDBOXING = NO`（允许脚本阶段拷贝 framework）
-   `CODE_SIGN_ENTITLEMENTS = iHeard/iHeard.entitlements`
-   `ENABLE_USER_SELECTED_FILES = readwrite`（允许写入用户选定文件夹）
-   `INFOPLIST_KEY_NSAudioCaptureUsageDescription`（系统音频录制权限说明）

### 关键日志标签

```
top.zeluyix.iHeard:
  ├── NowPlaying  — mediaremote-adapter 流解析
  ├── Capture     — Core Audio tap 状态
  ├── Encoder     — ALAC 编码
  ├── Session     — 录制会话状态
  └── RecordedTracks — 去重存储
```

在 Console.app 中按 `subsystem:top.zeluyix.iHeard` 过滤。

### 调试技巧

1. **mediaremote-adapter 不工作** — 手动运行测试:
   ```bash
   /usr/bin/perl Vendor/mediaremote-adapter.pl Vendor/MediaRemoteAdapter.framework get
   ```
   应输出当前播放曲目的 JSON。

2. **音频流启动失败** — 检查系统设置 → 隐私与安全性 → 屏幕与系统音频录制，确认 iHeard 已授权。

3. **ALAC 编码错误** — 确保 `AVEncoderBitDepthHintKey` 已设置。

4. **曲目不自动切分** — 检查 `mediaremote-adapter.pl stream --no-diff` 输出是否正常包含 `contentItemIdentifier`。

## 常见修改指南

### 修改输出格式

编辑 `AudioEncoder.swift:25`，将 `kAudioFormatAppleLossless` 改为：
-   `kAudioFormatFLAC` — FLAC（需第三方编码器）
-   `kAudioFormatLinearPCM` — 无压缩 WAV
-   `kAudioFormatMPEG4AAC` — AAC 有损

### 修改曲目完整性阈值

编辑 `RecordingSession.swift`，搜索 `0.85`，改为所需比例。

### 添加新的播放源过滤

编辑 `CaptureSource.swift` 添加新的 `CaptureSourceType`，在 UI 中实现过滤选择器。

### 支持更多音频格式

在 `AVAssetWriter` 的 `outputSettings` 中调整 `AVFormatIDKey` 和对应参数。
