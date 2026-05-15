# JellyPlayer

![JellyPlayer 设计稿](design/ChatGPT%20Image%20May%2015,%202026,%2001_38_06%20PM.png)

JellyPlayer 是一个面向 `Jellyfin` 的原生客户端原型，目标是在 `macOS`、`iOS` 以及后续更多 Apple 平台上，提供更现代、更沉浸的媒体浏览与播放体验。

这份仓库当前聚焦两件事：
- 做一个能真正连上 Jellyfin、浏览媒体库并播放内容的跨平台 App
- 往更接近 `Infuse` 的桌面与大屏体验推进，包括首页信息架构、独立播放器窗口和更自然的浏览流

## 愿景

JellyPlayer 希望成为一个“你的媒体，处处可看”的客户端：
- 连接私有 Jellyfin 服务器
- 在首页继续观看、查看最近新增内容
- 浏览电影、剧集和媒体库
- 搜索服务器中的媒体
- 在 Apple 平台上用统一但不失平台感的交互方式播放内容

## 当前功能

- Jellyfin 账号登录
- 自动恢复登录态
- 首页聚合：
  - 继续观看
  - 最近添加的电影
  - 最近添加的剧集
  - 媒体库入口
- 媒体库浏览
- 关键词搜索
- 详情页展示基础元数据
- 电影与单集播放
- macOS 独立播放窗口

## 设计方向

这个项目的界面方向参考了现代媒体客户端的产品路线：
- 首页优先，而不是文件夹优先
- 大卡片、强封面和继续观看优先级更高
- 播放体验独立于内容浏览，尤其在 macOS 上优先考虑新窗口播放
- 尽量保留 Apple 平台自己的交互气质，而不是简单把移动端界面硬搬到桌面端

当前设计稿见上图，位于：

`design/ChatGPT Image May 15, 2026, 01_38_06 PM.png`

## 技术栈

- `Swift`
- `SwiftUI`
- `AVKit`
- `AppKit`（用于 macOS 启动与独立播放器窗口等桌面能力）
- `URLSession`（Jellyfin API 通信）

## 项目结构

```text
Shared/
  ContentView.swift
  JellyPlayerApp.swift
  Networking/
  Models/
  ViewModels/
  SharedUI/
  Features/
    Auth/
    Main/
    Media/
iOS/
macOS/
Tests macOS/
design/
```

说明：
- `Shared/` 放跨平台共享代码
- `iOS/` 与 `macOS/` 放各平台配置
- `Shared/Features/Auth` 是登录流程
- `Shared/Features/Main` 是首页、搜索、设置
- `Shared/Features/Media` 是详情页与播放相关逻辑
- `Shared/SharedUI` 放平台兼容层和公共组件

## 平台状态

- `macOS`：当前是主要推进平台，已支持 `macOS 10.15+`
- `iOS`：工程已包含对应 target，共享大部分业务与界面代码
- `tvOS / iPadOS`：当前主要还处于设计方向与产品目标阶段，尚未在本仓库内完整落地

## 本地运行

### 用 Xcode

打开：

`JellyPlayer.xcodeproj`

然后选择对应 scheme 运行：
- `JellyPlayer (macOS)`
- `JellyPlayer (iOS)`

### 用命令行构建 macOS

```bash
xcodebuild -project JellyPlayer.xcodeproj -scheme 'JellyPlayer (macOS)' -configuration Debug -derivedDataPath .deriveddata CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES build
open .deriveddata/Build/Products/Debug/JellyPlayer.app
```

如果你本地的 Xcode 没有触发 entitlements 的瞬时检查问题，也可以去掉：

`CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES`

## 连接 Jellyfin

登录页需要填写：
- 服务器地址
- 用户名
- 密码

服务器地址示例：

```text
http://localhost:8096
http://192.168.1.10:8096
https://media.example.com
```

如果浏览器能打开 Jellyfin Web，但 App 无法连接，优先检查：
- Jellyfin 服务是否真的在运行
- 端口是否正确
- 当前账号密码是否正确
- 服务器地址是否应填写局域网 IP，而不是 `localhost`

## 开发重点

目前仓库最值得继续投入的方向：
- 完善 macOS 独立播放器窗口体验
- 优化首页与详情页的信息密度
- 增强媒体库分类、筛选与排序
- 补全播放队列、字幕、音轨和进度同步
- 对齐更多 Jellyfin API 能力
- 为 iPad / tvOS 做更明确的界面分化

## 状态说明

JellyPlayer 目前仍处在快速迭代阶段，README 中展示的视觉方向和仓库中的实际功能并不是一比一完全对齐的。可以把它理解为：

- 设计目标已经比较清楚
- 核心链路已经打通
- 正在从“能跑”逐步走向“好用”

## License

暂未指定。若准备公开发布，建议尽快补充开源协议。
