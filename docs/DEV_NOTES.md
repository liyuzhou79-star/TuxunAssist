# 开发说明

## 语言分工
- Dart / Flutter：界面与会话逻辑（主语言）。
- Kotlin：薄系统桥——MediaProjection 投屏授权与前台采集服务（帧转 JPEG）、无障碍服务状态与手势、NSD（mDNS）局域网发现、打开系统设置页。通过 MethodChannel `com.tuxunassist/bridge` 与 EventChannel `com.tuxunassist/nsd` 与 Flutter 通信。
- Rust：安全核心（`rust/` 目录），负责配对码、输错锁定、X25519 密钥协商、会话消息加密（ChaCha20-Poly1305，AEAD 自带完整性校验；crate 内的 HMAC 签名函数未导出到 FFI、未接入链路）。
- Go：预留给将来的互联网牵线服务器，当前版本不用。

## 局域网会话协议（v0.1 起，`lib/lan_session.dart` 有完整注释）
- 传输：单条 TCP 连接，端口 47810，4 字节大端长度前缀分帧。
- 发现：NSD 服务类型 `_tuxunassist._tcp.`；也支持手填 IP 与二维码（二维码内容为 {ip, port, code} 的 JSON）。
- 握手：协助方发 hello（设备名、X25519 公钥、配对码）→ 被协助方按配对规则校验（单次使用、5 分钟过期、输错 5 次锁定；规则与 Rust `PairingSession` 一致，Dart 侧 `HostPairing` 执行并有单元测试）→ 界面显示协助方设备名，用户点“同意”后才回 accept 并协商会话密钥。
- 加密：accept 之后所有消息都是 ChaCha20-Poly1305 密文（nonce 前缀），经 Rust FFI `tux_encrypt`/`tux_decrypt`；Rust 不可用时走 Dart 的 cryptography 包同算法实现（同一 `SessionCrypto` 接口，主机单元测试覆盖回退路径）。
- 画面：采集服务每 15 帧转一张 JPEG，宽度按设置里的清晰度档位（480/540/720，默认 540），被协助方每 250ms 取最新帧、内容没变不重发，约 2–4 fps。控制消息为归一化坐标的 tap/swipe，被协助方按真实屏幕尺寸换算后交给当前可用的注入通道执行（Root > Shizuku > 无障碍，按机主事先开启的档位自动回落）。

## Rust 绑定方式（选择说明）
用最朴素可靠的路线：Rust 编译为 `libtuxunassist_core.so`（cdylib），导出 C ABI 函数，Dart 用 `dart:ffi` 直接调用，不引入代码生成工具链。
- 导出的函数：`tux_generate_code`（生成 6 位配对码，返回过期时间戳）、`tux_test_fingerprint`（做一次测试密钥协商，返回会话密钥指纹）、`tux_generate_keypair` / `tux_derive_key` / `tux_encrypt` / `tux_decrypt`（v0.1 起的真实会话密钥协商与消息加密）。
- CI 在打包 APK 前用 cargo-ndk 把 .so 放进 `android/app/src/main/jniLibs/arm64-v8a/`（该目录不进仓库，见 .gitignore）。
- 如果某台设备上 .so 加载失败，`SecurityCore` 会自动退回 Dart 实现（同一接口），界面上会如实标注当前用的是哪种实现。

## 签名
验证版 APK 使用仓库内固定的测试签名（throwaway keystore，口令写在构建脚本里，仅供测试安装之间互相覆盖升级），不是正式发布签名。正式版签名方式另行决定，不在此版范围内。

## 历史边界
v0.0.1 验证版只验证了三条通路（投屏、无障碍点击、Rust 配对码与密钥协商）；v0.1.0 起局域网发现、配对握手、加密画面传输与远程手势已全部接入真实会话（调用点：`lib/session_pages.dart` 的 HostPage/JoinPage/HostSessionPage/ControllerSessionPage）。仍待真机验证的是两台手机之间的完整会话（CI 无法替代）。
