# xrdp-mac — 真 RDP 服务端 for macOS (Intel)

PlankHot 出品。前端协议是 **RDP（3389）**，任何 RDP 客户端（Windows 远程桌面 / Microsoft Remote Desktop / 手机 RDP）直接连。
后端接 macOS 自带屏幕共享，那只是实现细节，你连的是 RDP。

## v2.0 修复

v1 卡在「正在配置远程电脑」：新版 macOS 已废弃旧式 VNC 密码，
`kickstart -setvnclegacy` 静默接受但服务端仍要求 Apple Remote Desktop
认证（RFB security type 30，Diffie-Hellman + AES 加密凭据），
而 xrdp 0.9.19 只会 RFB 3.3 / 旧 VNC 密码，协商直接卡死。

v2.0 改用带 ARD 认证支持的 xrdp（neutrinolabs/xrdp PR #3702 的提交，
基于 0.10.80 开发版），启动脚本同时补齐 ARD 必需的 `naprivs` 权限
和屏幕共享的 TCC 录屏/控制授权（SIP 关闭时自动写入，如 GitHub runner；
普通 Mac 黑屏时去系统设置里给屏幕共享开录屏权限）。

登录方式变了：**不再自己设密码**，RDP 登录填你的 Mac 用户名 +
Mac 登录密码。

CI 在 `macos-26-intel` 上真验证：后端 ARD 认证 + 桌面帧非黑、
FreeRDP 客户端经 3389 真连到桌面会话，过了才发版。

## 一键使用

```bash
curl -fsSL -o xrdp-mac.tar.gz https://github.com/plank-bbbl/xrdp-mac/releases/download/v2.0-mac/xrdp-mac-2.0-macos-intel.tar.gz
tar xf xrdp-mac.tar.gz
./xrdp-mac/start-xrdp.sh --background
```

脚本会：安装/升级到 `/usr/local`、生成 RSA 密钥和自签证书、
开启屏幕共享后端（ARD）、启动 xrdp 听 **3389**。

然后 RDP 客户端连这台 Mac 的 IP:3389，用户名填 Mac 用户名
（脚本会打印），密码填 Mac 登录密码。
配合 plank 内网穿透 rdp 模式可从公网连。

## 说明

- 仅 Intel Mac（x86_64）；Apple Silicon 未出包。
- xrdp 在 macOS 上非官方支持；ARD 补丁来自上游未合并 PR #3702。
- 许可：xrdp 本体 Apache-2.0（见上游 COPYING）；本仓库脚本 MIT © 2026 鈴木。
