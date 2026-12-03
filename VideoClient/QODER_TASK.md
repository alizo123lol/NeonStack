# 给 Qoder 的任务（直接粘）

仓库是一个 SwiftUI iOS 工程，用 XcodeGen 生成 `.xcodeproj`，零第三方依赖（纯 Foundation + SwiftUI + AVKit），最低 iOS 15。

## 第一步：编译通过

```bash
brew install xcodegen
cd VideoClient
xcodegen generate
xcodebuild -project VideoClient.xcodeproj -scheme VideoClient \
  -sdk iphoneos -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

有编译错误就修，不要改架构，不要引入第三方库。

## 第二步：真机打包

1. Xcode 打开 `VideoClient.xcodeproj`
2. Target → Signing & Capabilities → Team 选自己的 Apple ID
3. Bundle Identifier 改成唯一值
4. 选真机 ⌘R（或 Product → Archive 出 ipa）

## 第三步：验证

真机上点「以游客身份进入」→ 首页出列表 → 点视频能播放。

如果请求失败，点右上「调试」，把 `apiBase` 改成当前可用的域名（服务端域名会轮换），再试一次——不需要重新编译。

## 约束

- 不引入 Alamofire / Moya / SwiftyJSON 等库
- iOS 最低 15.0
- 保持 `AVURLAssetHTTPHeaderFieldsKey` 的方式注入请求头（播放需要）
- 接口和签名规则见 `docs/API.md`，已按实际行为校准，不要擅改
