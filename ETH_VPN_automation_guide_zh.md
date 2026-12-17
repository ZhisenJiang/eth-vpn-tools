# ETH VPN 自动登录：原理、流程图与安全说明

整理日期：2026-12-17。对应版本：连接脚本 v1.3，二维码解析页面 v1.1。

这份文档用于回顾已经配置成功的 ETH VPN 自动登录工具。阅读方便时，打开同目录的 [离线 HTML 阅读版](ETH_VPN_automation_guide_zh.html)：流程图已绘制好，无需联网或安装 Markdown 插件。安装和具体操作命令仍见 [README_zh.md](README_zh.md)。

本文依据交付的脚本、解析页面及文末官方资料编写，不包含你的实际用户名、密码、OTP 密钥或二维码。已有使用者反馈配置和连接成功；这里的代码核对并不等于对你的 Mac、真实钥匙串权限或全部备份做过检查。

## 1. 这套工具到底自动化了什么？

原来，你打开 Cisco Secure Client，输入 ETH 网络密码，再查看手机 Google Authenticator 并输入六位验证码。现在，连接脚本从 macOS 钥匙串读取已保存的网络密码和 OTP 密钥，在 Mac 上计算当前验证码，再把登录信息交给已安装的 Cisco 客户端。

ETH 端仍然验证密码与 OTP。改变的是这些输入在你这边如何产生和提交，服务器端的 MFA 没有被关闭。[ETH VPN 说明](https://unlimited.ethz.ch/en/help/network/vpn)介绍了 network password 和 OTP 的登录方式。

理解全套流程，需要区分以下三个量。

| 符号 | 含义 | 在本工具中的作用 |
| --- | --- | --- |
| $P$ | ETH network password，网络密码 | 登录时由 Cisco 提交给 ETH 认证系统 |
| $K$ | OTP secret，长期共享密钥，也称种子 | 在本机生成随时间变化的验证码；不会作为本工具的登录输入提交给 Cisco |
| $\mathrm{OTP}(t)$ | 时刻 $t$ 对应的六位验证码 | 登录时与 $P$ 一起由 Cisco 提交 |

六位验证码只在短时间窗口内有效；掌握 $K$ 的设备则可以持续生成后续验证码。因此，保护 $K$ 比保护某一次已经过期的验证码更重要。这一机制来自 [TOTP 标准 RFC 6238](https://www.rfc-editor.org/rfc/rfc6238)。

## 2. 流程图一：首次配置

首次配置的目标是把已有的验证器密钥复制到 Mac，并确认它能算出与手机一致的验证码。这里不会更换 ETH 的 MFA 密钥，也不会删除手机上的条目。

```mermaid
flowchart TD
    A["Google Authenticator 导出 ETH 条目"] --> B["二维码截图保存到自己的 Mac"]
    B --> C["本地 HTML 解码并显示密钥 K"]
    C --> D["复制 K；在 setup 的隐藏输入提示中粘贴"]
    D --> E["security 先把 K 保存到钥匙串"]
    E --> F["oathtool 在 Mac 计算验证码"]
    G["手动输入手机当前的六位验证码"] --> H{"本地核对一致？"}
    F --> H
    H -->|一致| I["输入网络密码 P 并保存到钥匙串"]
    I --> J["写入用户名、realm 和连接组配置"]
    J --> L["配置完成；本次不连接 ETH"]
    H -->|不一致| N["停止配置；先前保存的 K 可能仍在钥匙串"]
```

图中的顺序与脚本一致：**先保存 $K$，再核对验证码；核对通过后才保存 $P$ 和普通配置。** 如果配置中途失败，不能据此判断钥匙串一定没有新增条目。再次执行 `setup` 会按相同的用户名和服务名更新条目。

二维码截图并不是一个无害的标签：它包含恢复 $K$ 所需的数据。解析页面只是把已经包含在二维码中的数据转换成适合输入的 Base32 字符串，并不创建新的 MFA 凭据。

## 3. 流程图二：以后每次双击连接

下面画的是日常连接。二维码解析页面和手机此时都不参与验证码计算。

```mermaid
flowchart TD
    A["双击 eth-vpn.command"] --> B["读取配置；定位 Cisco 和 oathtool"]
    B --> C{"Cisco 最后报告的状态？"}
    C -->|Connected| Z["已有连接；直接结束"]
    C -->|其他状态| Y["停止并提示检查当前状态"]
    C -->|Disconnected| D["从钥匙串读取 P 和 K"]
    D --> E["K 加当前时间 → oathtool 生成 OTP"]
    D -->|P| F["向 Cisco CLI 输入用户名、P、OTP"]
    E -->|OTP| F
    F --> G["Cisco 尝试连接 ETH 并处理认证"]
    G --> H{"是否发生客户端控制权冲突？"}
    H -->|是| I["提示退出 GUI 或其他 CLI；本次结束"]
    H -->|否| J["再次查询 Cisco 的最后状态"]
    J --> K{"最后状态为 Connected？"}
    K -->|是| L["报告连接成功"]
    K -->|否| M["报告连接未完成；不自动重试"]
```

**图中 $K$ 只用于本机生成 OTP；交给 Cisco 的是用户名、$P$ 和六位 OTP。** 在此登录过程中，脚本不会把长期密钥 $K$ 发送给 ETH，也不会从 Google 或手机请求验证码。ETH 的认证系统需要持有与该 MFA 注册对应的验证信息，但本文不假定其内部数据库或服务架构。

脚本在生成验证码前会检查当前 30 秒窗口的剩余时间。如果不足 5 秒，会等到下一个窗口再计算，减少输入过程中验证码恰好换码的情况。每次运行只尝试一次连接。[本地脚本](eth-vpn.command)

`Connected` 的提前结束分支只表示 Cisco 已报告有连接；当前脚本没有进一步核对这条已存在的连接是否一定属于 ETH。真正发起新连接时，脚本把目标限制在 `sslvpn.ethz.ch`。

## 4. 每个模块负责什么？

### 4.1 Google Authenticator：原有密钥和手机验证码

手机验证器原本就保存着 $K$。导出二维码相当于允许另一台设备得到相同的密钥。完成导出后，手机原有的 ETH 条目仍然存在。手机与 Mac 同时持有相同的 $K$，并采用相同的算法和时间，就能算出相同的验证码。[Google 官方说明](https://support.google.com/accounts/answer/1066447?co=GENIE.Platform%3DiOS&hl=zh-Hans)

Google Authenticator 自身可使用 Google 账号同步；这与 Apple 的 iCloud 钥匙串是两套不同的机制。删除已确认属于本工具的 Apple 钥匙串条目，不会因此自动删除手机验证器中的 ETH 条目。

### 4.2 本地 HTML：把二维码转换成可输入的密钥

`eth-otp-local.html` 内置二维码读取代码，在本地解析 Google Authenticator 的迁移数据。它只在 `file://` 本地文件模式启用输入，不需要在线解析服务。源码没有上传请求、浏览器持久存储、导出密钥文本或把密钥写回 HTML 文件的实现。[本地页面](eth-otp-local.html)

点击“显示密钥”会把 $K$ 的 Base32 表示放入当前页面的文本框；点击“复制密钥”会把它放入系统剪贴板。页面清空按钮会清理页面中的引用和可清理的数组，**不会删除原始截图，也不会清空系统剪贴板或剪贴板历史**。页面退出和变量清理也不构成对操作系统所有内存副本的安全擦除承诺。

### 4.3 macOS 钥匙串：保存两个长期凭据

配置脚本调用 `/usr/bin/security add-generic-password`，通过交互式隐藏输入分别接收 $K$ 和 $P$。它没有把真实值拼进你输入的 Shell 命令，也没有把它们写进脚本文件或普通配置文件。

| 保存对象 | 服务名 | 条目显示名称 |
| --- | --- | --- |
| OTP 密钥 $K$ | `ch.ethz.vpn.local-helper.otp-secret` | `ETH VPN local helper OTP - 你的ETH用户名` |
| 网络密码 $P$ | `ch.ethz.vpn.local-helper.password` | `ETH VPN local helper password - 你的ETH用户名` |

日常连接时，脚本再调用 `security find-generic-password`，在系统允许访问的条件下把凭据读入当前进程。钥匙串提供加密存储和访问控制；本工具没有实现专门的 Touch ID 验证或把 $K$ 变成不可导出的硬件密钥。

是否弹出授权窗口取决于钥匙串状态及条目权限。对通用 `security` 程序的持续授权，不等于只授权这一个脚本；本工具没有为自身建立独立应用身份的专用权限。不能从脚本源码反推出你实际条目的全部权限。[Apple 访问控制说明](https://developer.apple.com/documentation/security/access-control-lists)

### 4.4 oathtool：在 Mac 上计算验证码

这里使用 TOTP / HMAC-SHA1 / 六位数字 / 30 秒周期。令 $t$ 为当前 Unix 时间（秒），则当前时间计数器为

$$
C(t)=\left\lfloor\frac{t}{30}\right\rfloor.
$$

验证码的简化表示是

$$
\mathrm{OTP}(t)=\operatorname{DT}\!\left(\operatorname{HMAC\!\text{-}\!SHA1}(K,C(t))\right)\bmod 10^6.
$$

其中，计数器实际以规定的 8 字节大端序编码参与 HMAC；DT 表示 HOTP 的动态截断，结果补足为六位数字。这个公式解释了为什么不需要手机联网，也解释了为什么两台设备的时钟应当正确。[RFC 6238](https://www.rfc-editor.org/rfc/rfc6238)、[RFC 4226](https://www.rfc-editor.org/rfc/rfc4226)

脚本通过标准输入管道把 $K$ 交给 `oathtool`，没有把密钥作为它的命令行参数。Homebrew、MacPorts 或从源码编译都只是安装这个程序的方式，不参与验证算法；日常连接也不需要重新运行包管理器。[OATH Toolkit 手册](https://oath-toolkit.codeberg.page/oathtool.1.html)

### 4.5 Shell 脚本与 Cisco：组织登录并建立 VPN

`.command` 文件是可以由 macOS 终端执行的 Shell 脚本。`chmod u+x` 只是为文件所有者增加执行权限，不是把密码写入文件，也不是开启后台自动登录服务。

脚本负责读取配置、调用钥匙串、计算 OTP、提交输入和判断状态。Cisco Secure Client 负责与 ETH 网关通信及 VPN 连接。脚本没有替换 Cisco 的 VPN 协议实现，也没有主动修改证书验证或防火墙设置。[本地脚本](eth-vpn.command)

Cisco 图形界面、菜单栏图标和后台 VPN 组件不是同一件事。因此，菜单栏没有图标不能单独证明 VPN 未连接。图形界面或另一个 CLI 会话还可能占着连接控制权，此时应完整退出相应的前端，再运行脚本；不需要因此停止后台 VPN 服务。v1.3 会识别这种冲突并给出对应提示。

## 5. 哪些位置可能有密钥或相关副本？

| 位置 | 按本工具的实现，会有什么？ | 清理或判断要点 |
| --- | --- | --- |
| OTP 钥匙串条目 | 长期密钥 $K$ | 是脚本主动长期保存 $K$ 的位置；删除后当前脚本无法自动生成 OTP |
| 密码钥匙串条目 | 网络密码 $P$ | 与 OTP 密钥是两个独立条目 |
| `~/Library/Application Support/ETH-VPN-Local/settings` | `username`、`realm`、`vpz` | 没有 $P$ 或 $K$ |
| 原始二维码图片 | 足以恢复 $K$ 的数据 | 删除钥匙串条目不会自动删除图片、照片同步副本或独立备份 |
| 当前网页与运行中进程 | 暂时使用的密钥和验证码 | 清空页面、退出进程、`unset` 不能证明所有底层副本已安全擦除 |
| 系统剪贴板 | 点击“复制密钥”后得到的明文 $K$ | 页面不会替你清空；若启用历史记录，还需单独处理对应历史 |
| 原始工具 HTML、脚本、ZIP | 程序和说明文档 | 正常使用不会把真实凭据回写到这些文件 |
| 自己另存的文档或其他软件记录 | 取决于你的额外操作和软件设置 | 不能仅凭工具代码确认是否存在 |

**这套标准流程没有另外生成“密钥.txt”一类的明文密钥文件。** 隐藏输入是交给运行中的 `security` 程序，不是作为 Shell 命令输入；按说明操作时，不会以这种方式写入常规 Shell 命令历史。如果曾把密钥另行粘贴到命令提示符、备忘录或文本编辑器，则需要分别检查那些额外操作。

v1.3 把 Cisco 连接输出暂存在变量中用于判断错误，不主动保存为日志。这个结论只针对本脚本，不能扩大成已经检查了 Cisco 的所有内部日志或系统缓存。部分 Shell 实现可能用临时文件承载本地核对时的短期 OTP；因此本文也不声称“所有敏感数据从来不会接触磁盘”。

## 6. login 与 iCloud 应怎样理解？

`login` 通常是本机的文件式钥匙串。另一个数据保护钥匙串会根据用户是否启用 iCloud 钥匙串，在界面中显示成 `iCloud Keychain` 或 `Local Items`。**侧栏名称本身不足以证明其中每一条记录已经同步。** 是否同步还取决于条目的 `kSecAttrSynchronizable` 属性。[Apple TN3137](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains)、[同步属性说明](https://developer.apple.com/documentation/security/ksecattrsynchronizable)

对于真正参与同步的条目，iCloud 钥匙串在获准参与的设备之间进行端到端加密同步。Apple 说明自己无法解密这些同步条目。云同步会增加可能持有该数据的设备范围，但出现于 iCloud 并不等于已经泄露。[Apple 同步安全说明](https://support.apple.com/guide/security/secure-keychain-syncing-sec0a319b35f/web)

当前工具没有主动请求 iCloud 同步。如果在多个钥匙串位置看到相关条目，仍需分别确认其来源、同步状态和对应账号。因此，适合保留的结论是“目前找到了这些保存位置”；还不能把它写成“已经证明只有这些副本”。二维码、剪贴板历史、备份和其他同步设备是否还有副本，需要结合实际使用情况判断。

## 7. 怎样评价这套方法的安全性？

这套实现减少了几类直接风险：二维码在本机处理；长期凭据存入钥匙串；普通配置文件不含密码和密钥；密钥通过管道提供给 OTP 工具；连接仍由 Cisco 完成。没有证据表明仅仅使用了这个本地工具或 iCloud 钥匙串就已经导致泄露。[本地页面](eth-otp-local.html)、[本地脚本](eth-vpn.command)

需要保留的安全边界是：**密码 $P$ 与 OTP 密钥 $K$ 现在同处一台 Mac，因此不再具有“密码在电脑、密钥只在独立手机”那样的设备隔离。** 如果恶意程序能在你的已登录会话内使用相关读取权限，或者能替换你要执行的脚本、OTP 程序，它可能在凭据被读取或使用时获得数据。钥匙串加密不能解决所有运行时问题；这也是“我掌握存放位置”之外仍需考虑的一点。

对每位使用者而言，合理的判断应包含 Mac 的访问与解锁控制、Apple 账号及同步设备、实际钥匙串权限，以及导出过程留下的副本。是否保留自动化属于便利与设备隔离之间的选择，不能仅由“保存在本地和自己的 iCloud”推出绝对安全。本文没有发现新的泄露证据，也没有要求仅因使用自动化就立即重置 MFA。

## 8. 以后如何停用，或让旧密钥失效？

**停止 Mac 自动生成 OTP：** 确认手机原有 ETH 条目仍可用后，删除已确认属于本工具的 OTP 钥匙串记录及确实存在的同步副本。当前脚本没有“删除密钥后改为手输 OTP”的回退逻辑，因此会停止自动连接；仍可使用原 Cisco 界面和手机验证码手动登录。

**完全撤回工具保存的登录凭据：** 同时删除本工具保存的网络密码条目，并按需要清理配置目录、二维码截图、已知密钥文本和剪贴板历史。删除的是具体条目，不是整个 `login` 或 iCloud 钥匙串。真正的同步条目被删除后，变更会影响其他参与同步的副本，需要让相关设备完成同步；这不保证独立导出文件和历史备份也被一并删除。[Apple 同步属性说明](https://developer.apple.com/documentation/security/ksecattrsynchronizable)

**让任何旧副本不再通过 ETH 的验证：** 需要在 ETH 端撤销旧 MFA 注册并重新绑定新的密钥。删除自己的副本不会撤销他人已经复制走的 $K$；只从手机验证器删除条目，也不等于完成服务端撤销。若重新绑定，新旧密钥不能混用，自动化工具也需要重新配置。

这些操作是否需要执行，取决于你是准备停用工具，还是怀疑密钥被别人接触。单纯发现条目在自己的 iCloud 中，不构成已经泄露的证据。

## 9. 日后回顾时最有用的定位表

| 想回顾的内容 | 查看位置 |
| --- | --- |
| 第一次如何配置、无 Homebrew 如何安装 | [README_zh.md](README_zh.md) |
| 凭据怎样保存、登录时怎样读取 | [eth-vpn.command](eth-vpn.command) 中的 `setup`、`read_seed`、`connect_vpn` |
| 图片怎样解析、复制按钮做了什么 | [eth-otp-local.html](eth-otp-local.html) 中的读取、显示和复制逻辑 |
| 程序的模块和数据流 | 本文第 2、3、4 节 |
| 是否额外保存明文文件、在哪里清理 | 本文第 5、6、8 节 |
| 为什么方便但仍有设备隔离取舍 | 本文第 7 节 |

## 10. 资料来源与适用范围

| 来源 | 本文使用的内容 |
| --- | --- |
| [ETH VPN 官方说明](https://unlimited.ethz.ch/en/help/network/vpn) | ETH VPN 的密码与 OTP 登录流程 |
| [Google Authenticator 官方帮助](https://support.google.com/accounts/answer/1066447?co=GENIE.Platform%3DiOS&hl=zh-Hans) | 验证器条目导出与 Google 账号同步 |
| [RFC 6238](https://www.rfc-editor.org/rfc/rfc6238) 与 [RFC 4226](https://www.rfc-editor.org/rfc/rfc4226) | TOTP、HOTP、时间计数器与动态截断 |
| [Apple TN3137](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains) | macOS 两类钥匙串、界面名称与默认行为 |
| [Apple 同步属性说明](https://developer.apple.com/documentation/security/ksecattrsynchronizable) | 条目级同步开关、同步更新与删除 |
| [Apple 钥匙串同步安全说明](https://support.apple.com/guide/security/secure-keychain-syncing-sec0a319b35f/web) | 端到端加密和获准参与同步的设备 |
| [Apple 访问控制说明](https://developer.apple.com/documentation/security/access-control-lists) | 文件式钥匙串的应用访问权限 |
| [OATH Toolkit 手册](https://oath-toolkit.codeberg.page/oathtool.1.html) | `oathtool` 的参数与输入方式 |
| 同目录脚本 v1.3、解析页面 v1.1、README | 本工具的实际保存逻辑、运行分支和错误处理 |

说明文档反映上述版本的实现。以后若替换连接脚本、改变凭据保存方式或调整 ETH 的认证方法，应一起更新本文。文档本身不参与 VPN 登录，也不读取钥匙串。
