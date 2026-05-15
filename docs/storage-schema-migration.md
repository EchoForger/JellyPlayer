# Storage Schema Migration

## 当前约定

- 每个本地存储入口单独维护自己的 key 和 `schemaVersion`。
- `schemaVersion` 跟随 payload 一起存储，不依赖全局单例版本号。
- 读取时先按当前 envelope 解码；失败后再尝试旧格式或 legacy key。
- 一旦成功读到旧格式，下一次保存时立即回写为当前 schema。

## 当前存储入口

- `jellyplayer.storage.session`
- `jellyplayer.storage.login-draft`
- `jellyplayer.storage.preferences`
- `jellyplayer.storage.servers`
- `jellyplayer.storage.recent-users`

## 升级时机

- 应用启动恢复会话时，优先触发 `session` 的升级与完整性校验。
- 登录成功后，顺手补齐服务器、最近用户和用户偏好默认值。
- 任何 store 在 `load()` 里读到旧结构时，都应该返回升级后的内存模型。

## 兼容策略

- 能映射的字段直接迁移，例如旧 `StoredSession` 自动补出 `serverID`。
- 无法保证完整性的 payload 不做“猜测性修复”，直接清理并回到登录页。
- token 继续单独存 Keychain，不并入 `StoredSession` payload。

## 后续规则

- 新增字段时优先给默认值，尽量保持向后兼容。
- 发生破坏性结构调整时，为对应 store 单独提升 `schemaVersion`。
- 不同 store 的迁移互不阻塞，避免一个偏好项损坏拖垮整个启动流程。
