# 给 Qoder 的任务（直接粘）

SwiftUI 写的 iOS 网页壳子，用 XcodeGen 生成工程，零第三方依赖，最低 iOS 15。

## 第一步：编译

```bash
brew install xcodegen
cd H5Shell
xcodegen generate
xcodebuild -project H5Shell.xcodeproj -scheme H5Shell \
  -sdk iphoneos -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

**只做编译和打包，不要改源码。** 有报错把完整信息发我。

## 第二步：真机

1. Xcode 打开 `H5Shell.xcodeproj`
2. Signing → Team 选自己的 Apple ID
3. Bundle Identifier 改成唯一值
4. 选真机 ⌘R，或 Product → Archive 出 ipa

## 约束

- 不引入第三方库
- 保持 `WKWebViewConfiguration` 里这几个配置（视频播放靠它）：
  - `allowsInlineMediaPlayback = true`
  - `mediaTypesRequiringUserActionForPlayback = []`
- 不要动 `WebController` 里的导航拦截逻辑
