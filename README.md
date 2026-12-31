# xrdp-mac — 真 RDP 服务端 for macOS (Intel)

PlankHot 出品。前端协议是 **RDP（3389）**，任何 RDP 客户端（Windows 远程桌面 / Microsoft Remote Desktop / 手机 RDP）直接连。
后端接 macOS 自带屏幕共享，那只是实现细节，你连的是 RDP。

基于开源 [xrdp 0.9.19](https://github.com/neutrinolabs/xrdp)（Mac 上验证过的版本），
在 GitHub Actions `macos-26-intel` 上源码编译，预编译包在 Releases，不用自己编。

## 一键使用

```bash
curl -fsSL -o xrdp-mac.tar.gz https://github.com/plank-bbbl/xrdp-mac/releases/download/v0.9.19-mac/xrdp-mac-0.9.19-macos-intel.tar.gz
tar xf xrdp-mac.tar.gz
./xrdp-mac/start-xrdp.sh
```

脚本会：安装到 `/usr/local`、生成 RSA 密钥和自签证书、让你设一个 RDP 登录密码、
开启屏幕共享后端、启动 xrdp 听 **3389**。

然后 RDP 客户端连这台 Mac 的 IP:3389，登录屏输入刚才设的密码。
配合 plank 内网穿透 rdp 模式可从公网连。

## 说明

- 仅 Intel Mac（x86_64）；Apple Silicon 未出包。
- xrdp 在 macOS 上非官方支持，0.9.19 是社区验证过的版本。
- 许可：xrdp 本体 Apache-2.0（见上游 COPYING）；本仓库脚本 MIT © 2026 鈴木。
