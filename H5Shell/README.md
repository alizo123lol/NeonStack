# 网页播放器（H5 壳）

一个极简的 iOS 网页壳子：输入网址，全屏打开，专门为在线视频站点优化。

## 构建

```bash
brew install xcodegen
cd H5Shell
xcodegen generate
open H5Shell.xcodeproj
```

Xcode 里：

1. Target → Signing & Capabilities → Team 选自己的 Apple ID
2. Bundle Identifier 改成唯一值，例如 `com.yourname.h5shell`
3. 连上 iPhone 真机 ⌘R

免费 Apple ID 签名 7 天有效，过期重签。装到手机可以用 Sideloadly。

## 功能

- 首次启动输入网址，之后自动记住（已预填 https://9jhfb13kj.fzce44pz.work）
- 全屏 WebView，隐藏多余界面，只留一条顶部栏
- **视频自动播放、支持内联播放和全屏**（网页里的视频不再被系统拦）
- **广告拦截**：
  - 内容规则挡掉常见广告/统计域名（doubleclick、umeng、cnzz 等）
  - JS 定时清扫固定定位浮层、角标广告、外部 iframe
  - 吞掉 `window.open`，`target=_blank` 强制当前页打开
  - 主框架的“自动跳转站外”直接取消（用户点的不拦）
- 站外协议（电话、微信、支付宝等）自动交给系统
- 手势返回、前进后退、刷新、清除缓存、用 Safari 打开
- 横竖屏都支持，看视频可以横过来

## 代码结构

```
Sources/
  App/
    H5App.swift          入口
    AppOrientation.swift 方向控制
  Web/
    WebController.swift  WKWebView 封装 + 导航拦截
  UI/
    BrowserScreen.swift  浏览器界面
    SetupView.swift      首次输入网址
```

## 换网址

右上角 ⋯ → 更换网址。或者删除 App 重装。

## 常见问题

**视频放不了 / 黑屏**
站点可能要求特定的 UA 或 Referer。`WebController` 里可以改 `customUserAgent`。

**白屏**
先看是不是 http 站点：工程的 ATS 已经放开（`NSAllowsArbitraryLoads`），如果是证书问题，用 Safari 打开对比一下。

**保存不了登录状态**
WKWebView 默认持久化 Cookie，如果站点用 localStorage 且被清过，重新登录一次即可。
