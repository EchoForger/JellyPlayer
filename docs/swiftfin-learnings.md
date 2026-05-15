# Swiftfin 对 JellyPlayer 的可学习点

本文基于对 `examples/swiftfin` 目录的全量结构扫描，以及对核心模块的重点阅读整理而成。目标不是复述 Swiftfin 有多少功能，而是总结：**哪些设计最值得 JellyPlayer 学、为什么值得学、应该按什么顺序学。**

## 先说结论

Swiftfin 相比我们当前实现，最大的差异不是“页面更多”，而是它已经形成了比较完整的产品骨架：

1. 有清晰的应用状态流转：启动、恢复会话、选用户、主标签、播放器、设置都被拆成稳定的路由层。
2. 有成熟的播放能力建模：不是简单拼 URL，而是按播放器能力、设备能力、码率策略、字幕策略来决定播放方式。
3. 有可持续扩展的列表体系：分页、筛选、排序、布局记忆、不同媒体类型差异化展示都已经抽象出来。
4. 有面向长期维护的偏好和存储系统：区分 app 级、用户级、媒体库级设置，并且考虑了 schema 迁移。
5. 有较完整的工程化基础：日志、通知、图片缓存、设置体系、文档、平台差异处理都比较成熟。

对我们来说，最应该优先学习的不是把 UI 做得和 Swiftfin 一样复杂，而是先补齐下面三层：

1. **播放决策层**
2. **会话 / 存储层**
3. **分页 / 筛选 / 路由层**

## 和我们当前实现相比，最值得学的地方

### 1. 播放不是“拿到 URL 就播”，而是“按能力协商后再播”

Swiftfin 在播放器这块最值得学。

相关文件：

- `examples/swiftfin/Documentation/players.md`
- `examples/swiftfin/Shared/Objects/VideoPlayerType/VideoPlayerType+Native.swift`
- `examples/swiftfin/Shared/Objects/VideoPlayerType/VideoPlayerType+Swiftfin.swift`
- `examples/swiftfin/Shared/Objects/PlaybackBitrate/PlaybackBitrate.swift`

它的关键思想：

1. 把播放器分成 `Native (AVPlayer)` 和 `Swiftfin (VLCKit)` 两套能力模型。
2. 为每套播放器显式声明支持的 `DirectPlayProfile`、`TranscodingProfile`、`SubtitleProfile`、`CodecProfile`。
3. 码率不是写死，而是有 `auto / max / 多档位`，甚至支持测速后决定可用上限。
4. 字幕、音轨、HDR、容器、编解码器都被当成播放决策的一部分，而不是临时 if-else。

对我们当前项目的启发：

1. 现在 `JellyfinAPI.preparePlaybackURL` 仍然偏“轻量拼接 + 简单回退”，缺少明确的播放策略模型。
2. 我们应该把“默认播放原始清晰度”“何时转码”“是否允许某类字幕触发转码”“未来是否支持 VLC/第三方播放器”抽成独立策略，而不是散在 API 方法里。
3. 后续如果继续做播放器功能，建议先引入一个 `PlaybackPolicy` / `PlaybackDecision` 层，再继续堆 UI。

建议优先级：`P0`

### 2. 会话与持久化不是“存一个 session”，而是“多服务器 / 多用户 / 多层设置”

相关文件：

- `examples/swiftfin/Shared/Services/UserSession.swift`
- `examples/swiftfin/Shared/Services/SwiftfinDefaults.swift`
- `examples/swiftfin/Shared/SwiftfinStore/StoredValue/StoredValues+User.swift`
- `examples/swiftfin/Shared/SwiftfinStore/SwiftfinStore.swift`
- `examples/swiftfin/Shared/Coordinators/Root/RootCoordinator.swift`

Swiftfin 的做法有几个明显优点：

1. `UserSession` 只是当前运行态会话，不把所有状态都塞进去。
2. `Defaults` 和 `StoredValues` 分层使用：
   app 级设置放一层，用户级设置放一层，媒体库级偏好再放一层。
3. 数据存储考虑了 schema 版本迁移，已经不是一次性原型结构。
4. 登录恢复不是简单“有 token 就进首页”，而是要结合当前用户、当前服务器、根路由状态一起判断。

对我们当前项目的启发：

1. 我们现在的 `SessionStore + KeychainStore + LoginDraftStore` 足够轻，但还只支持非常单一的会话模型。
2. 如果接下来要做多服务器管理、最近登录账号、每个库独立布局偏好、播放器偏好，这套存储结构会很快到上限。
3. 现在就可以先不引入 CoreStore 这么重的东西，但至少要先把“会话”“用户偏好”“页面偏好”拆开。

建议优先级：`P0`

### 3. 页面导航是“协调器 + 路由”，不是页面之间直接硬连

相关文件：

- `examples/swiftfin/Shared/Coordinators/Root/RootCoordinator.swift`
- `examples/swiftfin/Shared/Coordinators/Tabs/MainTabView.swift`
- `examples/swiftfin/Swiftfin/Views/ItemView/ItemView.swift`
- `examples/swiftfin/Swiftfin/Views/SearchView.swift`

Swiftfin 的价值不在于“用了 Coordinator 这个词”，而在于它把几个层次分开了：

1. 根状态：启动中、选用户、主界面、服务器检查。
2. Tab 状态：每个 tab 自己有导航上下文。
3. 页面跳转：列表点进详情、详情点进播放器、搜索点进 See All 都通过路由统一处理。

对我们当前项目的启发：

1. 我们现在导航关系还比较浅，所以直接 `NavigationLink` 没问题。
2. 但只要后面加上“播放器从多个入口唤起”“多级媒体库”“设置页再跳若干子设置”，路由会逐渐分散。
3. 可以先不完全照搬 Swiftfin，但应该逐步收敛出 `AppRoute` / `PlayerRoute` 一类的路由定义。

建议优先级：`P1`

### 4. 列表体系做到了分页、布局、筛选、记忆，而不是单一静态网格

相关文件：

- `examples/swiftfin/Swiftfin/Views/PagingLibraryView/PagingLibraryView.swift`
- `examples/swiftfin/Shared/ViewModels/LibraryViewModel/PagingLibraryViewModel.swift`
- `examples/swiftfin/Swiftfin/Views/HomeView/HomeView.swift`
- `examples/swiftfin/Swiftfin/Views/SearchView.swift`

Swiftfin 在列表页最值得学的不是 UI，而是抽象：

1. `PagingLibraryViewModel` 明确区分 `initial / refreshing / content / error / gettingNextPage`。
2. 支持分页加载，不要求一次把所有内容打满。
3. 同一个库可以切换 grid / list、不同海报比例、不同列数。
4. 搜索结果按媒体类型分段展示，并能继续进入“查看全部”。
5. 布局和排序可以按用户或按媒体库记忆。

对我们当前项目的启发：

1. 我们现在首页、搜索、媒体库还是“轻量展示”思路，适合起步，但不适合规模化。
2. 如果服务器内容一多，当前 `PosterGrid` 和一次性拉全量的方式会越来越吃力。
3. 下一阶段值得先做的是：分页、排序、过滤，再考虑更复杂的 UI。

建议优先级：`P1`

### 5. ViewModel 有明确状态机，而不只是几个 `isLoading` 和数组

相关文件：

- `examples/swiftfin/Shared/ViewModels/ViewModel.swift`
- `examples/swiftfin/Shared/ViewModels/LibraryViewModel/PagingLibraryViewModel.swift`

Swiftfin 的 ViewModel 普遍有几个特点：

1. 用 `State` 表示主状态。
2. 用 `BackgroundState` 表示并行中的后台动作。
3. 用 `Action` / `send` 驱动行为。
4. 用 `Event` 把一次性事件从持久状态里分离出来。

对我们当前项目的启发：

1. 我们现在的 ViewModel 比较直观，小项目很好维护。
2. 但随着刷新、分页、局部更新、后台同步变多，仅靠 `isLoading + errorMessage + items` 会开始混乱。
3. 建议先在复杂一点的页面试点，比如媒体库页或播放器页，引入小型状态机，而不是全项目一次性重构。

建议优先级：`P1`

### 6. 设置系统不是装饰，而是支撑产品迭代的底盘

相关文件：

- `examples/swiftfin/Shared/Services/SwiftfinDefaults.swift`
- `examples/swiftfin/Shared/Views/SettingsView/PlaybackQualitySettingsView.swift`
- `examples/swiftfin/Swiftfin/Views/SettingsView/VideoPlayerSettingsView/VideoPlayerSettingsView.swift`

Swiftfin 把大量体验差异做成了设置项：

1. 播放器类型
2. 码率策略
3. 手势行为
4. 列表布局
5. 海报样式
6. 指示器显示规则
7. 用户级 / app 级外观偏好

对我们当前项目的启发：

1. 我们现在设置页信息量还很轻，更多是账号和应用信息。
2. 如果未来真要做“桌面端/移动端体验产品”，设置系统要尽早抽象，不然每个新开关都会变成散落逻辑。
3. 最先值得加入的是播放相关设置和媒体库布局设置。

建议优先级：`P1`

### 7. 通知、日志、缓存这些“非功能层”做得很完整

相关文件：

- `examples/swiftfin/Shared/Services/Notifications.swift`
- `examples/swiftfin/Shared/Logging/Logging.swift`
- `examples/swiftfin/Swiftfin/App/SwiftfinApp.swift`

Swiftfin 很成熟的一点是：它不是只把“页面做出来”，而是把运行中的基础设施也搭好了。

1. 有统一通知总线，处理登录、登出、媒体更新、播放状态变化。
2. 有持久日志和网络日志，便于排查复杂问题。
3. 有图片缓存和全局 image pipeline。
4. 有明确的启动初始化流程。

对我们当前项目的启发：

1. 这部分短期不一定提升用户感知，但会显著降低后续排障成本。
2. 尤其是播放器、搜索、图片加载开始复杂后，日志系统会非常值钱。

建议优先级：`P2`

## 哪些地方不建议现在直接照搬

### 1. 不建议马上引入和 Swiftfin 同等级的复杂度

Swiftfin 是产品级客户端，包含：

1. 多平台
2. 多用户
3. 多服务器
4. 多播放器策略
5. 大量设置项
6. 管理后台、下载、Quick Connect、图片编辑等额外能力

JellyPlayer 现在还在比较早的阶段，直接复制这套复杂度，收益不一定高。

### 2. 不建议先复制 UI 复杂度

像 `CinematicScrollView`、复杂的 `ItemView` 变体、播放器全手势系统都很强，但它们建立在前面的状态和能力系统已经稳定的前提上。  
对我们来说，应该先补“播放策略 / 分页 / 偏好 / 路由”，再补大 UI。

### 3. 不建议现在就引入过重的存储框架

Swiftfin 用到的存储与迁移体系很完整，但我们现在可以先做轻量版分层：

1. 会话存储
2. 用户偏好存储
3. 媒体库级偏好存储

等这些需求真的起来后，再决定是否上更重的持久化方案。

## 对 JellyPlayer 的建议落地顺序

### 第一阶段：最值得马上做

1. 抽 `PlaybackDecision` / `PlaybackPolicy`，把默认直连、转码兜底、码率策略、字幕策略收口。
2. 抽“播放器设置”和“媒体库布局设置”两类偏好存储。
3. 给媒体库和搜索结果加分页模型，不再默认一次性加载全部。

### 第二阶段：产品结构升级

1. 增加 `AppRoute` / `RootState`，把登录恢复、主界面、播放器入口整理清楚。
2. 给复杂页面引入更明确的状态机，而不是继续叠加布尔值。
3. 增加每个媒体库独立的布局 / 排序记忆。

### 第三阶段：体验与工程化补强

1. 播放器偏好页
2. 日志系统
3. 通知总线
4. 更细的搜索分组与“查看全部”
5. 多服务器 / 多用户管理

## 一句话总结

Swiftfin 最值得我们学的，不是“它功能多”，而是它已经把 **播放器能力、会话存储、列表抽象、设置系统、路由结构** 这些底层骨架搭稳了。  
JellyPlayer 下一步最有价值的方向，就是先把这些骨架补齐，再继续堆页面和视觉层。

## TODO 拆分

下面把上面的“可学习点”全部拆成可执行 TODO。  
约定：

- `[ ]` 未开始
- `[~]` 进行中
- `[x]` 已完成

---

## P0 TODO

### 播放决策层

- [ ] 新建 `PlaybackPolicy` 类型，统一定义默认播放策略入口。
- [ ] 新建 `PlaybackDecision` 结果模型，明确区分 `directPlay / directStream / transcode / fallback`。
- [ ] 把 `JellyfinAPI.preparePlaybackURL` 中的播放选择逻辑迁移到 `PlaybackPolicy`，避免 API 层继续堆判断。
- [ ] 为 `PlaybackDecision` 增加调试字段，记录最终为什么选中该播放方式。
- [ ] 把“默认原始清晰度优先”的规则写成显式策略，而不是隐含行为。
- [ ] 增加“允许转码兜底”的开关位，便于未来接设置页。
- [ ] 增加字幕参与播放决策的占位设计，至少先支持“字幕可能触发转码”这个判断入口。
- [ ] 增加音轨参与播放决策的占位设计，避免未来音轨切换时重写整套逻辑。
- [ ] 为播放链路增加日志输出，记录请求到的 `media source`、最终 URL 类型、是否转码。
- [ ] 为播放失败增加更细的错误分类，例如“无可用媒体源”“服务器只返回转码流”“AVPlayer 不支持该容器”。
- [ ] 给播放器准备流程补单元测试，覆盖直连优先、转码兜底、无媒体源失败三个基础场景。

### 会话 / 存储层

- [ ] 把当前“运行态会话”从“持久化数据”中分离，明确 `CurrentSession` 和 `StoredSession` 的边界。
- [ ] 设计多服务器数据模型，至少支持保存多个服务器地址和展示名。
- [ ] 设计最近登录用户数据模型，为后续多用户切换预留结构。
- [ ] 把登录草稿、会话、偏好拆成不同存储入口，不再都围绕 `SessionStore` 演进。
- [ ] 新建 `PreferencesStore`，专门负责偏好项读写。
- [ ] 先定义 app 级偏好命名空间，例如应用外观、默认播放器、全局播放行为。
- [ ] 先定义用户级偏好命名空间，例如默认码率、字幕行为、搜索习惯。
- [ ] 先定义页面/媒体库级偏好命名空间，例如某个库的布局、排序、海报样式。
- [ ] 为后续 schema 迁移写一份轻量约定文档，至少明确版本号存哪里、升级时机在哪里。
- [ ] 在启动恢复流程里显式校验“本地 session 是否仍然完整”，失败时安全回到登录页。

### 分页 / 筛选基础层

- [ ] 为媒体库列表设计分页请求模型，支持 `page / limit` 或 `startIndex / limit`。
- [ ] 为搜索结果设计分页请求模型，避免结果一多就全量拉取。
- [ ] 新建 `PagingState`，统一表示 `initial / loading / refreshing / loadingMore / content / error`。
- [ ] 为首页横向内容保留轻量模式，但为媒体库和搜索优先接入分页。
- [ ] 抽象列表页“加载下一页”的触发时机，避免每个页面单独写到底逻辑。

---

## P1 TODO

### 路由与页面结构

- [ ] 定义 `RootState`，显式区分启动中、未登录、已登录主界面。
- [ ] 定义 `AppRoute`，统一首页、搜索、设置、详情、播放器等主要跳转入口。
- [ ] 定义 `PlayerRoute`，统一播放器从首页、详情页、搜索页进入的方式。
- [ ] 把当前散落的 `NavigationLink` 中最复杂的几条路径先收口到路由层。
- [ ] 为 iOS 和 macOS 的播放器打开方式建立统一调用接口，减少条件编译散落。
- [ ] 为后续“设置页进入子设置页”预留二级 route 结构。

### 列表页体系

- [ ] 为媒体库增加排序模型，至少支持按名称、年份、最近添加排序。
- [ ] 为媒体库增加过滤模型，至少支持媒体类型过滤和基础筛选入口。
- [ ] 为媒体库列表增加 grid / list 两种展示模式。
- [ ] 为海报卡片增加可配置尺寸或比例，避免 `PosterGrid` 长期写死。
- [ ] 为搜索结果按媒体类型分组展示，而不是一份平铺结果。
- [ ] 为搜索页增加“查看全部”入口，进入对应类型的完整列表页。
- [ ] 为媒体库布局偏好增加“记住当前库布局”的能力。
- [ ] 为媒体库排序偏好增加“记住当前库排序”的能力。

### ViewModel 状态机

- [ ] 先在 `LibraryViewModel` 引入显式状态机，替代单纯 `isLoading + items + errorMessage`。
- [ ] 先在 `SearchViewModel` 引入显式状态机，处理空查询、搜索中、结果为空、结果成功、分页中。
- [ ] 为复杂 ViewModel 加 `Action` 入口，减少在 View 里直接拼行为。
- [ ] 为一次性事件增加单独出口，例如“播放已开始”“复制成功”“刷新完成”。
- [ ] 逐步减少页面里多个互相耦合的布尔状态。

### 设置系统

- [ ] 新建“播放设置”分组页。
- [ ] 增加“默认播放策略”设置项，例如原始清晰度优先、自动、节省流量。
- [ ] 增加“默认码率”设置项，先支持 `自动 / 原始 / 若干固定档位`。
- [ ] 增加“允许转码兜底”设置项。
- [ ] 新建“媒体库显示设置”分组页。
- [ ] 增加“媒体库布局”设置项，例如网格 / 列表。
- [ ] 增加“海报样式”设置项，例如竖版 / 横版。
- [ ] 增加“是否记住每个媒体库布局和排序”设置项。

---

## P2 TODO

### 日志与通知基础设施

- [ ] 新建统一日志入口，区分 `network / playback / auth / ui` 等模块。
- [ ] 为网络请求补基础日志，至少记录 path、状态码、失败原因。
- [ ] 为播放行为补基础日志，至少记录播放入口、媒体 ID、播放决策结果。
- [ ] 设计轻量通知总线，先覆盖登录成功、退出登录、播放器打开、播放器关闭。
- [ ] 为首页和详情页预留“数据发生变化后刷新”的通知入口。

### 图片与缓存

- [ ] 评估是否需要抽统一图片加载器，而不是每个 `RemoteArtworkView` 自己拉图。
- [ ] 为图片加载增加基础内存缓存，减少列表反复进入时的重复请求。
- [ ] 为图片失败态增加更细的占位和重试策略。

### 搜索体验增强

- [ ] 给搜索结果页增加更多类型分区，例如电影、剧集、视频、人物。
- [ ] 给每个类型分区增加“查看全部”后的分页列表。
- [ ] 评估是否增加搜索建议或最近搜索记录。

### 多服务器 / 多用户

- [ ] 设计服务器列表页。
- [ ] 支持保存多个服务器。
- [ ] 支持在服务器之间切换当前连接。
- [ ] 设计用户选择页，至少支持展示最近登录用户。
- [ ] 支持用户登出后保留服务器配置但清除访问令牌。

### 播放器体验补强

- [ ] 新建播放器偏好页。
- [ ] 评估是否支持未来引入第二播放器实现，例如 VLC 路线。
- [ ] 为字幕、音轨切换预留 UI 和状态接口。
- [ ] 为播放器错误态增加更明确的用户提示和重试入口。

---

## 建议执行顺序

如果按最稳妥的顺序推进，建议这样做：

1. 先完成播放决策层、偏好存储分层、分页状态层。
2. 再做路由收口、媒体库布局记忆、搜索结果分组与分页。
3. 最后补日志、通知、多服务器、多用户、播放器增强能力。

这样做的好处是：前两阶段主要在补骨架，第三阶段再补功能和体验，不容易返工。
