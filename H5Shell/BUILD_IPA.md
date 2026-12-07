# 怎么把它变成 ipa

你拿到的是**源码工程**（zip），不是 ipa。ipa 必须用 macOS + Xcode 编译出来。
下面两条路，选一条：

---

## 路线 A：GitHub Actions 自动编（不用 Mac，推荐）

仓库里已经放了 `.github/workflows/build-ipa.yml`，推到 GitHub 上它会自动帮你编出**未签名 ipa**。

### 步骤

1. 新建一个 GitHub 仓库（私有即可）
2. 把整个 `H5Shell` 目录推上去（注意是目录内容，让 `.github` 在仓库根目录）
3. 打开仓库的 **Actions** 标签页
4. 等 `build-ipa` 跑完（约 5~8 分钟）
5. 点进这次运行 → 底部 **Artifacts** → 下载 `H5Shell-ipa`
6. 解压得到 `H5Shell-unsigned.ipa`

### 然后签名安装

未签名 ipa 手机装不了，用 **Sideloadly**：

1. 电脑装 [Sideloadly](https://sideloadly.io/)
2. 手机连电脑，信任
3. Sideloadly 里拖入 `H5Shell-unsigned.ipa`
4. Apple ID 填自己的（免费账号就行）
5. Start → 等它签完自动装到手机

免费 Apple ID 签名 **7 天有效**，到期重复第 3~5 步即可。

> 如果 Sideloadly 报 "无法验证应用"，去 设置 → 通用 → VPN与设备管理 → 信任你的开发者证书。

---

## 路线 B：有 Mac / 用 Qoder 的机器

```bash
brew install xcodegen
cd H5Shell
xcodegen generate
open H5Shell.xcodeproj
```

Xcode 里：

1. 选中 target → Signing & Capabilities → Team 选自己的 Apple ID
2. Bundle Identifier 改成唯一值（比如 `com.你的名字.h5shell`）
3. 连上 iPhone，选真机，⌘R 直接跑

要出 ipa：菜单 **Product → Archive → Distribute App → Ad Hoc / Development** 导出。

---

## 常见问题

**Actions 报 `xcodebuild: error: scheme not found`**
仓库根目录不对。确保 `H5Shell/project.yml` 在仓库里的相对路径是 `H5Shell/project.yml`，并且 workflow 里的 `cd H5Shell` 与你实际的目录名一致。

**装上去闪退**
多半是签名/IPA 结构问题，用 Sideloadly 重新签一次；还不行就把 Xcode 的编译日志发我。

**App 图标是白的**
Xcode 缓存问题，`xcodegen generate` 之后重新 Archive 一次。
