# 霓虹叠塔 · Neon Stack

一款为 iPhone / iPad 打造的极简霓虹叠塔小游戏。**完全离线**：没有网络请求、没有账号、没有广告、没有内购，也不需要任何系统权限。

## 玩法

- 轻点屏幕，把左右移动的发光方块叠到塔顶。
- 几乎完全对齐会触发「完美」，方块宽度不会缩小，并累计连击。
- 没接住就结束，本机最高层数自动保存。
- 连击时会有光环扩散与更强的触感反馈，越叠越快。

## 特性

- SwiftUI + Canvas 实时绘制，霓虹渐变、星空、地面光晕全部为代码绘制。
- 使用 `TimelineView(.animation)` 驱动，自动适配 120Hz ProMotion，暂停时零耗电。
- 完全离线、零权限、无追踪，安装包体积约 1–3 MB。
- 竖屏、隐藏状态栏，适配 iPhone 与 iPad。
- 纯 Swift 源码，只有一个 `Assets.xcassets` 图标资源，方便二次修改。

## 项目结构

```
NeonStack/
├── .github/workflows/build-ipa.yml # GitHub Actions：macOS 云端构建未签名 ipa
├── NeonStack.xcodeproj/            # 可直接用 Xcode 打开，含共享 Scheme
├── NeonStack/
│   ├── NeonStackApp.swift          # App 入口
│   ├── GameEngine.swift            # 叠塔逻辑：移动、对齐判定、完美连击、最高分
│   ├── GameView.swift              # 界面、HUD、Canvas 渲染器
│   └── Assets.xcassets/            # App 图标（1024×1024 无透明）与强调色
└── README.md
```

- Bundle ID：`com.qoder.neonstack`（可在 Xcode 中修改）
- 显示名称：霓虹叠塔
- 最低系统：iOS 16.0
- 图标源文件：`NeonStack/Assets.xcassets/AppIcon.appiconset/AppIcon.png`

## 如何生成 .ipa

### 方式一：在 macOS 上直接打包

1. 安装 **Xcode 15 或更新版本**。
2. 双击打开 `NeonStack.xcodeproj`。
3. 选中 `NeonStack` Target → **Signing & Capabilities** → 勾选 *Automatically manage signing*，选择你的 Apple ID Team（免费个人账号即可真机调试）。
4. 连接 iPhone，选择该设备，点击 Run 先验证游戏可以正常运行。
5. 菜单 **Product → Archive**，归档完成后在 Organizer 中选择 **Distribute App**。
6. 选择 **Development**（或 Ad Hoc / Release Testing），按向导导出即可得到 `NeonStack.ipa`。
7. 使用 Sideloadly、AltStore 等工具侧载安装到 iPhone。免费签名通常 7 天有效，重新签名即可续用。

> 若要上架 App Store，需要付费 Apple Developer Program 账号，并在 App Store Connect 中创建 App 记录。

### 方式二：Windows + GitHub Actions（无需 Mac）

仓库已附带 `.github/workflows/build-ipa.yml`，可借用 GitHub 的 macOS 构建机自动编译出**未签名 ipa**，再回到 Windows 用 Sideloadly 签名安装。

1. 注册 GitHub，新建一个仓库。建议选 **Public**：公开仓库的 macOS 构建机免费；Private 仓库会消耗月度额度，且 macOS 按 10 倍时长计算。
2. 把 `NeonStack` 文件夹里的**全部内容**上传到仓库根目录，注意保留 `.github` 文件夹（Windows 资源管理器默认不显示点开头的文件夹，建议用 GitHub Desktop 或 `git` 命令上传）。
3. 推送到 `main` 或 `master` 分支；也可以之后在 Actions 页面手动点击 **Run workflow**。
4. 打开仓库的 **Actions → Build unsigned IPA**，等待约 2–4 分钟。
5. 在本次运行页面底部的 **Artifacts** 下载 `NeonStack-unsigned-ipa`，解压即得到 `.ipa`。
6. 在 Windows 上安装 iTunes（或 Apple Devices 应用）和 **Sideloadly**，用 USB 连接 iPhone；把 ipa 拖进 Sideloadly，输入 Apple ID 并 Start。
7. 首次安装后，在 iPhone 的「设置 → 通用 → VPN 与设备管理」中信任对应开发者证书，即可打开游戏。

注意事项：

- 工作流会自动在仓库中查找 `NeonStack.xcodeproj`，即使放在子文件夹里也能构建。
- 免费 Apple ID 签名 7 天有效，到期后重复第 6 步重新签名即可；一个免费账号同时最多安装 3 个自签应用。
- 未签名 ipa 不能直接双击安装，必须经过 Sideloadly / AltStore 等工具签名。

## 可以自由修改的地方

- 配色：`GameView.swift` 中的背景渐变、HUD 渐变、`SceneRenderer.color(for:)`。
- 难度：`GameEngine.update(delta:)` 中的 `speed` 公式。
- 完美判定：`GameEngine.placeBlock()` 中的 `tolerance`。
- 图标：替换 `AppIcon.png`（保持 1024×1024、无透明通道）。
