# snapfifo-router

把 Owntone 的原始采样率 FIFO 分流到 Snapserver 的固定采样率流。

```text
/tmp/snapfifo
      │  读取 Owntone 原始 PCM
      ▼
snapfifo-router
      ├─ 44100 → /tmp/snapfifo44 → camilla44
      ├─ 48000 → /tmp/snapfifo48 → camilla48
      └─ 96000 → /tmp/snapfifo96 → camilla96
```

`snapfifo-router` 通过 Owntone API 读取当前曲目的 `samplerate`：

```text
/api/player         → item_id
/api/queue          → item_id 对应的 samplerate
```

采样率变化时：

1. 切换到对应输出 FIFO；
2. 调用 `snap-stream-switch.sh`；
3. 脚本通过 `Group.SetStream` 把所有 Snapcast 组切到对应流。

## 文件

- `snapfifo-router.c`：路由器源码
- `snapfifo-router`：ARMv7 静态二进制，给主路由用
- `snap-stream-switch.sh`：按采样率切 Snapcast 流
- `snapfifo-router.init`：procd 启动脚本
- `snapserver-dual.conf`：Snapserver 多流配置示例

## 注意

- 这是“按采样率分流”，不是重采样；每条流内部固定，切流时客户端会自动重新打开 ALSA。
- 只处理 44100 / 48000 / 96000；其他采样率不会自动建流。
- 需要 Owntone 的 FIFO 输出为原始采样率。
