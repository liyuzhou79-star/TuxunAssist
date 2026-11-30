# 开发说明

## 语言分工
- Dart / Flutter：界面与会话逻辑（主语言），局域网会话协议、配对规则的执行、协助记录与设置都在这一层。
- Kotlin：薄系统桥，共四个组件——MainActivity（桥的宿主：投屏同意流程、NSD 发现与广播、系统设置页跳转、Shizuku / Root 状态与授权、语音朗读、系统分享、接收文件落盘）、CaptureService（MediaProjection 前台采集服务：帧转 JPEG、常驻通知与悬浮停止条）、AssistAccessibilityService（无障碍手势与全局键；不读取窗口内容）、ShizukuInputService（Shizuku 用户服务，系统级输入注入）。通过 MethodChannel `com.tuxunassist/bridge`（43 个方法）与 EventChannel `com.tuxunassist/nsd`（发现事件）与 Flutter 通信。手势注入按 Root > Shizuku > 无障碍的档位在桥内路由回落。
- Rust：安全核心（`rust/` 目录），负责配对码生成、X25519 密钥协商、会话密钥派生、会话消息加密（ChaCha20-Poly1305，AEAD 自带完整性校验）。配对校验规则（单次使用、5 分钟过期、输错 5 次锁定）在 crate 的 `PairingSession` 里有权威实现与单元测试，线上由 Dart 侧 `HostPairing` 按同一规则执行（FFI 没有暴露校验状态）。crate 内的 HMAC 签名函数未导出到 FFI、未接入链路。
- Go：预留给将来的互联网牵线服务器，当前版本不用。

## 局域网会话协议（实现在 `lib/lan_session.dart`，文件头有逐消息注释；调用方是 `lib/session_pages.dart`）
- 传输：单条 TCP 连接，端口 47810，4 字节大端长度前缀分帧，单帧上限 8 MiB（超限立即断开）。
- 发现：NSD 服务类型 `_tuxunassist._tcp.`；也支持手填 IP 与二维码（二维码内容为 {ip, port, code} 的 JSON；扫到的外来码会被拒绝且不改动已填的表单）。
- 握手（明文 JSON，只出现在 accept 之前）：
  - 协助方发 hello（设备名、X25519 公钥、配对码）。连接超时 10 秒；发出后等对方决定最长 120 秒，超时如实提示对方没有回应。
  - 被协助方先按配对规则校验码，校验不过回 reject，why 取值 code / locked / expired / used。
  - 同一时刻只处理一个请求：已有待决请求或会话进行中时，后来的合格请求当场回 reject（why=user），不排队、不顶替先到的；请求方在等决定期间断开，待决请求自动作废。
  - 界面显示协助方设备名，用户点“同意”后才协商会话密钥并回 accept（对方公钥、a11y、被协助方设备名）。a11y 表示被协助方当前有任一可用输入通道（无障碍已开，或 Root / Shizuku 已授权），不只是无障碍本身。点“拒绝”回 reject（why=user）。
  - 各种 reject 发出后，被协助方主动关闭该 socket；连上后 30 秒不发 hello / resume 的静默 socket 会被回收。
- 加密：accept 之后所有消息都是 ChaCha20-Poly1305 密文（12 字节 nonce 前缀 ‖ 密文 ‖ 标签），经 Rust FFI `tux_encrypt` / `tux_decrypt`；会话密钥 = X25519 共享秘密经 SHA-256 派生。Rust 不可用时走 Dart 的 cryptography 包同算法实现（同一 `SessionCrypto` 接口，两条路径的字节格式由同一组固定测试向量钉住，混搭也能互通）。双方会话页都显示密钥指纹（密钥 SHA-256 的前 8 位大写十六进制）供口头核对。
- 消息目录（accept 之后，加密通道内，共 19 类）：
  - 画面 frame（被协助方 → 协助方）：采集服务每 15 帧转一张 JPEG，宽度按设置里的清晰度档位（480 / 540 / 720，默认 540）；会话页每 250 ms 取最新帧、内容没变不重发、通道积压时跳帧只发最新，约 2–4 fps。
  - 操作 tap / swipe（协助方 → 被协助方）：归一化坐标，被协助方按真实屏幕尺寸换算后交给当前注入档位执行；坐标缺失或类型不对直接丢弃，绝不补默认坐标。key（back / home / recents）与 keyResult 是协助方的快捷键通道。
  - 保活 ping / pong：心跳 3 秒一轮；任一方超过 10 秒没收到对方任何消息（帧与心跳都算）即判定对端失联并收尾。bye 任一方可发，表示主动结束。
  - 状态 stats（协助方 → 被协助方）：回報实测帧率，协助记录也用它。sensitive（被协助方 → 协助方）：敏感应用暂停的开关通知，见下。capturePaused（被协助方 → 协助方）：采集被系统撤销时置真（会话保持，可重新同意恢复），恢复出帧时置假；机主自己停止共享则直接结束会话，不用这个信号。
  - 文字 text：双向，上限 500 字（发送端限制、接收端再截断一道）。
  - 文件 fileOffer → fileAnswer → fileData：双向三步——先发要约（文件名、大小），对方在确认框点“接收”才回 ok，然后整文件 base64 单条发送，不分块；上限 4 MiB；发送方等答复 60 秒超时，接收方同意后 60 秒没等到数据自动取消；同一时刻只允许一个待确认要约；断线重连换腿时两边的传输状态清零，要重新发起。收到的文件经桥保存到应用专属的 received/ 目录（文件名去路径、大小在原生侧复核）。
- 断线重连（resume）：会话掉线后 30 秒内，协助方可以用 resume（会话密钥指纹）作为新连接的第一条消息接回：指纹与刚结束的会话一致，被协助方才回 accept（带 resume 标记，a11y 每腿现读现报），双方沿用同一会话密钥，不用新配对码。窗口锚定在第一次掉线（再次掉线不续期），最多接 3 次；resume 到达时若已有新会话在跑，当场 reject（why=busy）且不消耗重连次数。配对码本身始终单次有效，会话结束后被协助方立即换新码。
- 敏感应用暂停：被协助方每 2 秒查一次前台应用（需机主事先开启使用情况访问；没开时查不到、功能不生效，会话中途开启约 2 秒内生效）。前台是支付 / 银行类应用时：停发画面、丢弃协助方在此期间发来的全部输入，并以 sensitive 通知协助方显示暂停状态；切走后自动恢复。密码、支付等带 FLAG_SECURE 的界面由系统保证采集为黑屏。

## Rust 绑定方式（选择说明）
用最朴素可靠的路线：Rust 编译为 `libtuxunassist_core.so`（cdylib），导出 C ABI 函数，Dart 用 `dart:ffi` 直接调用，不引入代码生成工具链。
- 导出的函数恰好 6 个：`tux_generate_code`（生成 6 位配对码，返回过期时间戳）、`tux_test_fingerprint`（做一次测试密钥协商，返回会话密钥指纹）、`tux_generate_keypair` / `tux_derive_key` / `tux_encrypt` / `tux_decrypt`（真实会话密钥协商与消息加密）。Dart 侧的查找与之一一对应（`SecurityCore` 查前两个，`SessionCrypto` 的原生路径查后四个）。crate 内的 HMAC 签名函数（`sign_message`）不是 extern "C"，不导出。
- CI 在打包 APK 前用 cargo-ndk 把 .so 放进 `android/app/src/main/jniLibs/arm64-v8a/`（该目录不进仓库，见 .gitignore）；只打 arm64-v8a，安装包也只含这一种架构。
- 如果某台设备上 .so 加载失败，`SecurityCore` / `SessionCrypto` 会自动退回 Dart 实现（同一接口），界面上会如实标注当前用的是哪种实现。

## 签名
验证版 APK 使用仓库内固定的测试签名（throwaway keystore，口令写在构建脚本里，仅供测试安装之间互相覆盖升级），不是正式发布签名。正式版签名方式另行决定，不在此版范围内。

## 历史与设计文档
本文只描述当前实现。每个版本改了什么、为什么改，看仓库的发布说明（GitHub Releases 与 `release-notes/` 目录）；界面、交互与动效的设计约定和逐版落地对照在 `docs/INTERACTION.md`。
