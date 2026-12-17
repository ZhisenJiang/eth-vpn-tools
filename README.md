# ETH VPN Local Helper for macOS

使用现有 Cisco Secure Client、macOS 钥匙串和本地 TOTP 计算，自动输入 ETH VPN 的网络密码与一次性验证码。连接脚本版本为 v1.3，本地二维码解析页版本为 v1.1。

每位使用者应在自己的 Mac 上为自己的 ETH 账号执行一次配置。仓库保存程序与说明；网络密码、OTP 密钥及二维码不应放入仓库。

## 阅读入口

| 内容 | 文件 |
| --- | --- |
| 安装、首次配置、日常连接与常见问题 | [中文使用说明](README_zh.md) |
| 原理、安全说明及两张流程图 | [自动登录原理与流程图](ETH_VPN_automation_guide_zh.md) |
| 下载后可直接打开的离线阅读版 | [HTML 阅读版](ETH_VPN_automation_guide_zh.html) |
| macOS 配置与连接脚本 | [eth-vpn.command](eth-vpn.command) |
| 本地 Google Authenticator 二维码解析工具 | [eth-otp-local.html](eth-otp-local.html) |

GitHub 可直接阅读 Markdown 说明中的 Mermaid 流程图。HTML 阅读版应下载到自己的 Mac 后打开；它不需要联网加载图形或公式。

## 使用方法

需要 macOS、已经能够手动连接 ETH VPN 的 Cisco Secure Client，以及 `oathtool`。Homebrew 只是安装 `oathtool` 的一种方式，也可以使用 MacPorts 或源码安装；完整步骤见中文使用说明。

下载或克隆仓库后，在仓库目录中执行：

```bash
chmod u+x ./eth-vpn.command
bash ./eth-vpn.command setup
```

按照提示输入自己的账号、连接组、OTP 密钥和网络密码。配置中的凭据输入由 macOS 钥匙串工具接收。首次配置只在本机核对验证码，不会发起 VPN 登录。

配置完成后，双击 `eth-vpn.command`，或执行：

```bash
bash ./eth-vpn.command connect
```

通过脚本连接之前，应完整退出占用连接控制权的 Cisco 图形界面或其他 CLI 会话；无需停止后台 VPN 服务。查看状态和断开连接分别使用：

```bash
bash ./eth-vpn.command status
bash ./eth-vpn.command disconnect
```

## 数据如何保存和使用

OTP 密钥与网络密码分别存入钥匙串。普通 `settings` 文件只保存用户名、realm 和连接组。日常连接时，密钥在本机用于生成六位 OTP；提交给 Cisco 的是用户名、网络密码和 OTP。

二维码解析页只在本地文件模式工作。显示密钥和复制操作会涉及页面内存与系统剪贴板，清空页面不会删除原始截图或剪贴板历史。密码与 OTP 密钥集中在同一台 Mac，会减少原先由独立手机提供的设备隔离；详细说明见原理文档。

## 仓库文件管理

`.gitignore` 使用明确的文件允许列表，默认忽略未列出的文件和目录，以减少二维码截图、本地配置、密钥导出或备份被误提交的机会。新增源码、说明或示意图时，应先检查内容，再更新允许列表。忽略规则不会检查已允许文件的内容，也不能阻止强制添加文件。

朋友使用时应下载代码，在自己的电脑上自行配置自己的账号。共享仓库不需要共享任何人的验证码密钥或网络密码。

## 第三方代码与来源

二维码解析页面内置 jsQR 1.4.0。其 Apache-2.0 许可证保存在 [jsQR-LICENSE.txt](jsQR-LICENSE.txt)，页面内也保留了许可说明。其他实现依据与官方资料链接见中文使用说明和原理文档。
