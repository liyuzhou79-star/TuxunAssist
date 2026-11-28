# 开发说明（验证版 0.0.1）

## 语言分工
- Dart / Flutter：界面与会话逻辑（主语言）。
- Kotlin：薄系统桥，只做三件事——MediaProjection 投屏授权与前台采集服务、无障碍服务状态与手势、打开系统设置页。通过 MethodChannel `com.tuxunassist/bridge` 与 Flutter 通信。
- Rust：安全核心（`rust/` 目录），负责配对码、输错锁定、X25519 密钥协商、控制消息的加密与签名。
- Go：预留给将来的互联网牵线服务器，本版不用。

## Rust 绑定方式（选择说明）
用最朴素可靠的路线：Rust 编译为 `libtuxunassist_core.so`（cdylib），导出 C ABI 函数，Dart 用 `dart:ffi` 直接调用，不引入代码生成工具链。
- 导出的函数：`tux_generate_code`（生成 6 位配对码，返回过期时间戳）、`tux_test_fingerprint`（做一次测试密钥协商，返回会话密钥指纹）。
- CI 在打包 APK 前用 cargo-ndk 把 .so 放进 `android/app/src/main/jniLibs/arm64-v8a/`（该目录不进仓库，见 .gitignore）。
- 如果某台设备上 .so 加载失败，`SecurityCore` 会自动退回 Dart 实现（同一接口），界面上会如实标注当前用的是哪种实现。

## 签名
验证版 APK 使用仓库内固定的测试签名（throwaway keystore，口令写在构建脚本里，仅供测试安装之间互相覆盖升级），不是正式发布签名。正式版签名方式另行决定，不在此版范围内。

## 验证版边界
本版只验证三条通路：Flutter 调 Kotlin 投屏、Flutter 调 Kotlin 无障碍点击、Flutter 调 Rust 生成配对码与协商密钥。真实的局域网画面传输与远程会话在后续版本实现。
