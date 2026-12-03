# VideoClient

一个 SwiftUI 的视频客户端，演示：游客登录 → 首页列表 → 详情 → HLS 播放。

零第三方依赖，纯 Foundation + SwiftUI + AVKit，最低 iOS 15。

## 构建

```bash
brew install xcodegen
cd VideoClient
xcodegen generate
open VideoClient.xcodeproj
```

Xcode 里：

1. 选中 target → Signing & Capabilities → Team 选自己的 Apple ID
2. Bundle Identifier 改成唯一的，例如 `com.yourname.videoclient`
3. 连上 iPhone 真机，⌘R

免费 Apple ID 签名 7 天有效，到期重签。

命令行只验证能否编译：

```bash
make build
```

## 运行逻辑

1. 启动 → 「以游客身份进入」
2. `POST {base}/v1/api/user/traveler` 用本地生成的设备号换一个 token
3. 首页拉取推荐列表
4. 点视频 → 取播放地址 → `AVPlayer` 播放 HLS

域名由服务端动态下发且会轮换，如果请求失败，点「调试」页把 `apiBase` 换成当前可用的域名即可，不用重新编译。

## 功能

- 游客登录（设备号换 token，无需注册）
- 推荐流：双列瀑布流、滑到底自动翻页、下拉刷新、换一批
- 分类：17 个分类横滑切换，各分类独立翻页
- 搜索：关键词搜索，结果无限加载
- 播放：HLS、全屏、横竖屏自适应、铺满/留边切换、倍速 0.75x~2x、画中画
- 只看可播放：自动过滤掉无法播放的内容（右上角菜单可切换）

## 代码结构

```
Sources/
  App/
    AppMain.swift        入口
    SessionStore.swift   游客登录、token 管理、Tab 根视图
  Net/
    Config.swift         ★ 域名、请求头、接口路径
    APIClient.swift      URLSession 封装
    JSON.swift           宽松 JSON 取值
    FeedService.swift    ★ 列表 / 分类 / 搜索 / 播放签名
  UI/
    LoginView.swift      登录 + 调试页
    FeedView.swift       推荐瀑布流
    CategoryView.swift   分类
    SearchView.swift     搜索
    PlayerView.swift     播放器
    CoverImage.swift     封面加载（自写，带缓存和错误上报）
docs/
  API.md                 接口与签名规则说明
```

## 说明

- 播放地址带时效签名（`ts` + `nonce` + `HMAC-SHA256`），每次播放前重新取，代码里已经处理。
- 分片地址是绝对地址且自带鉴权参数，`AVPlayer` 可直接播放。
- 调试页会显示最后一次接口返回，出问题先看那里。
