# 接口说明

一个 HLS 视频客户端的接口约定。所有请求带统一请求头。

## 基础

- 前缀：`https://<domain>/v1`
- 鉴权：`authorization: Bearer <JWT>`

请求头：

```
x-client-kind: android
x-app-id: fanqie-android
x-app-version: 2.3.6
user-mark: android
x-device-id: <32位hex>
x-anon-sid: <随机字符串>
authorization: Bearer <token>
```

## 1. 游客登录

```http
POST /v1/api/user/traveler
Content-Type: application/json

{"deviceId": "<32位hex>"}
```

返回 `data.token`。

## 2. 列表

```http
GET /v1/api/video/guessLike?videoId=822929&page=1&pageSize=20
```

列表在 `data.data[]`，封面 `authCoverImg[]` 已带鉴权参数，可直接加载。

## 3. 详情与可播放性

```http
GET /v1/api/video/getVideoById?videoId=<id>
GET /v1/api/video/can/watch?videoId=<id>
```

`can/watch` 返回：

```json
{"canWatch": true, "videoUrl": "jpd/.../xxx.m3u8", "authKey": "...", "expiresIn": 1800}
```

## 4. 播放

### 4.1 取时间与密钥

```http
GET /v1/api/v2/m3u8/play/time      → data.timestamp
GET /v1/api/v2/m3u8/play/signKey   → data.signKey
```

### 4.2 计算签名

```
msg  = path + token + ts + nonce + "domain=" + domain
sign = HMAC-SHA256(key: signKey, msg)   → 小写 hex
```

- `path`：`can/watch` 的 `videoUrl`
- `ts`：服务器时间戳
- `nonce`：随机 UUID（小写带横线）
- `domain`：CDN 域名

### 4.3 请求播放列表

```http
GET /v1/api/v2/m3u8/play?path=<urlencode>&token=<jwt>&ts=<ts>&nonce=<uuid>
    &sign=<sign>&domain=<cdn>&authKey=<authKey>&version=2.3.6
```

返回标准 m3u8，分片为绝对地址且自带参数，AES-128 加密，`AVPlayer` 可直接播放。
