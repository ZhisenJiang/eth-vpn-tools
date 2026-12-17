# 在 Mac 上使用现有 Google Authenticator 配置自动连接 ETH VPN

## 原理与流程图说明（2026-12-17）

已经完成配置、希望回顾工具原理时，阅读同目录的 [ETH_VPN_automation_guide_zh.html](ETH_VPN_automation_guide_zh.html)。这是一份离线阅读版，包含首次配置与日常连接两张流程图，可直接用浏览器打开。可编辑的 Markdown 版本是 [ETH_VPN_automation_guide_zh.md](ETH_VPN_automation_guide_zh.md)。说明涵盖各模块、TOTP 算法、钥匙串与 iCloud、密钥副本和停用方式；说明文件不参与登录，也不保存真实凭据。

## 连接脚本 v1.3：识别 Cisco 客户端控制权冲突

如果 Cisco 显示 `Another Cisco Secure Client application acquired it.`，含义是另一个客户端正在占用连接控制权。请先在顶部菜单选择 **Cisco Secure Client → Quit Cisco Secure Client**（或在该应用中按 `⌘Q`），再运行脚本。仅关闭窗口可能没有退出应用。如果另一个终端停在 `VPN>`，在那个会话中输入 `quit` 并回车。退出普通图形界面即可，不需要停止 Cisco 后台 VPN 服务。

v1.3 会直接识别这个错误，不再将它笼统归为密码或 OTP 问题；检查状态时只采用 Cisco 最后报告的状态。连接过程的原始输出仅临时保留在内存中用于识别错误，不写入日志或原样显示，以免客户端在异常路径回显未消费的凭据。每次运行仍只发起一次连接，不自动重试，也不自动结束其他应用。

已经完成 setup 的用户只需替换连接脚本，无需重新导出二维码、保存密码或配置钥匙串。二维码解析页仍为 v1.1。

## 连接脚本 v1.2 起：Homebrew 可选

连接脚本只依赖 `oathtool` 可执行程序。v1.2 会查找 MacPorts 的 `/opt/local/bin/oathtool`、Homebrew 常见的两个路径，以及 `~/bin/oathtool` 和 `~/.local/bin/oathtool`。找不到工具时不再要求必须安装 Homebrew。二维码解析页仍为 v1.1。

## 解析页 v1.1 修复说明

旧解析页错误地要求 Google Authenticator 迁移数据的版本号必须为 1。这会让其他版本标记下、账号字段仍可读取的导出码报“此 Google Authenticator 迁移版本尚未受支持”。v1.1 删除了这一过严的版本判断，将版本号作为提示信息显示。密钥、字段格式、算法、验证码位数和类型检查继续保留；配套脚本中的手机验证码本地核对也继续执行。页面顶部的“本地工具 v1.1”可以用于确认打开的是修复版。

已安装其他文件的用户只需替换 HTML 页面。未读取用户二维码，实际导出码仍需用户在本机核对。

这套文件用于你自己的 ETH 账号。保留现有 Google Authenticator 条目和 Cisco Secure Client，先在本机从导出二维码中提取 OTP secret，再通过 macOS 钥匙串保存密码和密钥。无需重置 ETH MFA。

本工具仍向 ETH 提交 network password 和新生成的 OTP。它没有关闭服务器的 MFA，也没有实现 Touch ID 登录。首次或后续读取钥匙串时，macOS 仍可能要求本机授权。

## 文件

`eth-otp-local.html` 是独立的本地二维码解析页。二维码识别代码已经内置，无需安装额外软件或在使用时下载脚本。它只允许从 `file://` 打开；在网页或聊天预览中打开时会禁止读取二维码。

`eth-vpn.command` 是 macOS 配置和连接脚本。第一次运行会询问你的现有 Cisco 连接设置，并将密钥及网络密码保存到本机钥匙串。以后双击即可发起连接；也可从终端连接、断开、查看状态。

`jsQR-LICENSE.txt` 是内置二维码识别库的开源许可证。

## 第一步：在手机上只导出 ETH 条目

在 Google Authenticator 中进入“菜单 → 转移账号 → 导出账号”，通过手机解锁验证后，只勾选你平时用于 ETH VPN 的条目，点击“下一步”。

将这个二维码截图通过 AirDrop 或 USB 等本机传输方式保存到自己的 Mac。二维码包含长期凭据，不要上传到聊天、在线二维码解析器或公共网盘。如果你的手机禁止截图，可以用另一台自己的设备拍摄屏幕，再将照片传到 Mac；不需要为此关闭手机安全设置。若照片是 HEIC 格式，可用 Mac 的“预览”导出为 PNG 或 JPEG。

单纯显示或读取导出二维码不会向 ETH 申请更换密钥。保留手机上原来的 ETH 条目。

## 第二步：在 Mac 本地读取二维码

下载并解压工具包。用 Safari、Chrome 或其他现代桌面浏览器打开本地 `eth-otp-local.html`。务必打开下载到 Mac 的文件；不要在 ChatGPT 的文件预览中选择包含凭据的图片。

选择刚才保存的二维码图片。核对识别出的账号名称；如果识别出多个账号，明确选择 ETH 条目。点击页面的显示密钥按钮，然后在本机复制 Base32 OTP secret。不要把它发到聊天里。

Google Authenticator 的迁移二维码通常是 `otpauth-migration://` 格式。解析页会读取其中的迁移数据，并提取密钥；不能把整个链接或六位验证码当成 OTP secret。

该页仅接受适合这套连接脚本的 TOTP / SHA1 / 6 位配置。迁移二维码没有周期字段，30 秒是按 ETH 的登录流程采用的设置；下一步会用手机验证码核对。若页面提示算法或类型不同，先核对是否选错条目，不要强行修改参数。

## 第三步：安装 OTP 命令行工具

这里需要的是 `oathtool`，Homebrew 只是安装途径之一。原教程的“Homebrew (not yet tested)”表示作者当时没有测试这一安装方式，不表示必须使用 Homebrew，也不表示 OATH Toolkit 是测试版。下面按自己的现有环境选一种安装方式。

### 已有 MacPorts

在“终端”执行：

```bash
sudo port install oath-toolkit
```

连接脚本 v1.2 会自动查找 MacPorts 的 `/opt/local/bin/oathtool`。如果没有 MacPorts，单独为这个工具安装另一个包管理器未必更省事，可以采用下面的源码方式。

### 不安装 Homebrew 或 MacPorts：使用官方源码

先检查 Apple Command Line Tools：

```bash
xcode-select -p
```

如果系统提示未找到开发工具，执行 `xcode-select --install` 并完成 Apple 的安装窗口；完成后再运行下面的命令。如果已经返回开发工具目录，可以直接继续。

下面使用官方发布压缩包，并安装到你自己的 `~/.local` 目录。该安装步骤不需要 sudo。括号内的命令会在出错时停止。

```bash
(
  set -e
  ETH_OATH_BUILD_DIR="$(mktemp -d)"
  cd "$ETH_OATH_BUILD_DIR"
  curl -fL -o oath-toolkit.tar.gz \
    https://download.savannah.nongnu.org/releases/oath-toolkit/oath-toolkit-2.6.15.tar.gz
  tar -xzf oath-toolkit.tar.gz
  cd oath-toolkit-2.6.15
  ./configure --prefix="$HOME/.local" --disable-pskc --disable-pam
  make
  make install
  "$HOME/.local/bin/oathtool" --version
)
```

`--disable-pskc` 和 `--disable-pam` 省去当前 VPN 自动连接不需要的 XML/PSKC 功能和 PAM 模块。这些参数已经从官方 2.6.15 发布包的 configure 文件核对；仍需在各自的 Mac 上完成编译。

最后能显示 `oathtool` 版本号，就可以继续第四步。连接脚本 v1.2 会自动查找 `~/.local/bin/oathtool`，不需要另外修改 shell 的 PATH。如果你采用原教程的方法把程序放在 `~/bin`，脚本也会查找该位置。

### 已有 Homebrew

如果你原本就在使用 Homebrew，也可以继续使用这一安装方式：

```bash
brew install oath-toolkit
```

二维码解析这一步不依赖任何包管理器；连接脚本只要求在上述常见位置存在可运行的 `oathtool`。

你原有的 Cisco 客户端需要能正常手动连接。脚本会查找 `/opt/cisco/secureclient/bin/vpn`，也兼容旧版安装位置 `/opt/cisco/anyconnect/bin/vpn`。

## 第四步：一次性配置

假设解压后的文件夹位于下载目录，在终端执行：

```bash
bash "$HOME/Downloads/eth-vpn-tools/eth-vpn.command" setup
```

如果文件夹在别处，可以先在终端输入 `bash `，从 Finder 将 `eth-vpn.command` 拖入终端，再输入 ` setup` 并回车。此处命令中没有密码和密钥。

脚本首先询问 ETH username、当前 Cisco 连接地址和 realm。username 填不含 `@` 后缀的 ETH 账号；连接地址沿用你现在能用的设置，例如 `sslvpn.ethz.ch/staff-net`。请根据自己已有的可用连接设置选择连接组。

realm 是登录名中 `@` 后面、`.ethz.ch` 前面的部分。如果现有登录名为 `username@staff-net.ethz.ch`，realm 就是 `staff-net`。多数情况下 realm 与连接地址最后一段相同，可以在提示时直接回车。

随后 macOS 的 `security` 工具会要求输入 OTP secret。粘贴离线解析页中的 Base32 密钥，按提示重复输入。输入不会显示字符，这是正常的。

接着输入手机 Google Authenticator 当前显示的六位 ETH 验证码。脚本仅在本机比较，允许相邻一个时间窗口以减少换码瞬间的误判，不会把此核对请求发送到 ETH。若不匹配，脚本停止；检查条目和系统时间后再执行 setup。

核对通过后，按相同方式输入并重复输入 ETH network password，也就是你平时用于 Wi-Fi / VPN 的密码。脚本最后显示“配置已保存”；setup 本身不会尝试登录 VPN。

密钥和密码输入都由本机钥匙串工具接收，不作为命令行参数写进终端历史。复制过密钥后，可以在本机复制一小段普通文字覆盖当前剪贴板；若你使用剪贴板历史软件，其保存规则仍由该软件控制。

## 第五步：日常连接

通过脚本发起连接前，先完整退出 Cisco 图形界面。若此前打开过该界面，请使用应用菜单中的 **Quit Cisco Secure Client** 或 `⌘Q`；无需停止后台 VPN 服务。不要同时运行多个连接脚本或 Cisco 命令行会话。

运行：

```bash
bash "$HOME/Downloads/eth-vpn-tools/eth-vpn.command" connect
```

或者给脚本执行权限后，直接双击 Finder 中的文件。下面的权限命令只需执行一次：

```bash
chmod u+x "$HOME/Downloads/eth-vpn-tools/eth-vpn.command"
```

首次无参数运行会进入配置；已有配置时，无参数运行会连接。双击后会打开终端窗口，最后按回车关闭。文件可以放到你自己的固定文件夹或 Dock；配置保存在用户目录中，不依赖脚本的位置。

查看状态和断开连接分别使用：

```bash
bash "$HOME/Downloads/eth-vpn-tools/eth-vpn.command" status
bash "$HOME/Downloads/eth-vpn-tools/eth-vpn.command" disconnect
```

连接后也可以打开原 Cisco 界面查看状态或断开。下次通过脚本重新连接前，再完整退出该界面。

macOS 可能要求允许 `security` 读取钥匙串。单次允许和持续允许的区别由系统提示说明。持续授权的对象可能是通用的 `/usr/bin/security` 工具，并非只授权这一份 shell 脚本；本工具没有把钥匙串权限改为“允许所有应用”。

## 出现问题时

如果本地验证码核对失败，确认选中的是你用于 ETH VPN 的同一条目，密钥是 Base32 字符串，手机和 Mac 的时间同步正确。此时脚本没有向 ETH 发起失败登录。

若配置成功后想重新做本地核对，可运行：

```bash
bash "$HOME/Downloads/eth-vpn-tools/eth-vpn.command" verify
```

如果显示 `Another Cisco Secure Client application acquired it.`，按本文开头的步骤完整退出图形界面和其他 Cisco 命令行会话后再试。这条报错本身不表示密码或 OTP 错误。

如果显示其他连接失败，先用原 Cisco 界面查看具体提示，并确认网络密码、realm 和 OTP 能正常登录；通过脚本再试之前，完整退出图形界面。本工具只尝试一次，不会自动反复尝试。Cisco 客户端版本、服务器登录提示或部门 VPN 规则发生变化时，脚本可能需要调整。

如果你更换了 ETH 网络密码或重置了 MFA，重新运行 setup 更新本工具的钥匙串条目。首次配置中途退出时，可能已经保存了 OTP 密钥；再次运行 setup 可以更新该条目。

## 本地保存位置与移除

非敏感配置保存于 `~/Library/Application Support/ETH-VPN-Local/settings`，仅包含 username、realm 和连接组。配置目录权限为 700，文件权限为 600。

钥匙串条目的 service 名称分别是 `ch.ethz.vpn.local-helper.password` 和 `ch.ethz.vpn.local-helper.otp-secret`，名称包含 `ETH VPN local helper`。不再使用时，可以在“钥匙串访问”里搜索并删除这些条目，然后删除配置文件夹和工具文件。

密码与 OTP 种子放在同一台 Mac 上，意味着本机凭据保护更重要。这个方式不能提供与“OTP 只保留在独立手机上”完全相同的隔离。工具只帮助自动输入凭据，不更改 ETH 的认证要求。

## 实现与验证范围

解析页内置 jsQR 1.4.0，保留 Apache-2.0 许可证；Google 迁移数据结构参考已有开源实现。页面在浏览器内处理所选图片，不进行网络请求，不把内容写入浏览器持久存储。清除按钮和关闭页面会移除页面当前引用的数据，但不保证操作系统、浏览器内存或剪贴板历史的安全擦除。

连接脚本沿用原 ETH 教程的 Cisco CLI 登录流程，改用 `printf` 传递凭据，通过标准输入向 `oathtool` 提供密钥；它不使用 sudo，不跳过证书验证，也不修改 Cisco 防火墙规则。它不会安装开机自动登录任务。

这些文件在隔离环境中以虚构二维码数据和模拟系统命令检查。制作解析页时尚未完成 Safari / Chrome 的实际界面验证；已有使用者反馈在 Mac 上成功完成配置和连接。这些反馈不等于开发侧已审计使用者的真实钥匙串权限、系统记录或 Cisco 内部实现。请保留原 Cisco 手动连接方式。

## 参考资料

Google Authenticator 导出说明：https://support.google.com/accounts/answer/1066447?co=GENIE.Platform%3DiOS&hl=zh-Hans

ETH VPN 官方说明：https://unlimited.ethz.ch/en/help/network/vpn

原始自动连接教程：https://people.math.ethz.ch/~mmarcio/vpn-mfa-without-pw

Cisco 官方关于 GUI 与 CLI 连接冲突的说明（Linux / AnyConnect 示例）：https://www.cisco.com/c/en/us/support/docs/security/anyconnect-secure-mobility-client/214612-configure-anyconnect-secure-mobility-cli.html

macOS Cisco Secure Client 相同报错的工具作者记录：https://github.com/fkurz/vpnctl#troubleshooting

OATH Toolkit 手册：https://oath-toolkit.codeberg.page/oathtool.1.html

Homebrew 安装项：https://formulae.brew.sh/formula/oath-toolkit

MacPorts 安装项：https://ports.macports.org/port/oath-toolkit/

OATH Toolkit 官方源码下载：https://oath-toolkit.codeberg.page/download.html

Apple Command Line Tools：https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/

Apple security 源码：https://github.com/apple-oss-distributions/Security/blob/main/SecurityTool/macOS/security.c

jsQR：https://github.com/cozmo/jsQR

Google 迁移格式说明：https://alexbakker.me/post/parsing-google-auth-export-qr-code.html

日期：2026-12-15。
