#!/bin/bash
# ETH VPN local helper v1.3. Requires macOS, Cisco Secure Client and oathtool.
# Homebrew is optional; MacPorts and local source installations also work.
# No password/OTP seed is written into this script or its configuration file.
# Credentials are entered through Apple's own interactive Keychain command.
# Authentication follows ETH's existing password + OTP flow.
set +x
set -euo pipefail
umask 077

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
CONFIG_DIR="$HOME/Library/Application Support/ETH-VPN-Local"
CONFIG_FILE="$CONFIG_DIR/settings"
PASSWORD_SERVICE="ch.ethz.vpn.local-helper.password"
SECRET_SERVICE="ch.ethz.vpn.local-helper.otp-secret"
VPN_HOST="sslvpn.ethz.ch"
ETH_USERNAME=""
VPN_REALM=""
VPN_VPZ=""
VPN_PASSWORD=""
OTP_SECRET=""
OTP_CODE=""
PHONE_CODE=""
OATH_BIN=""
VPN_BIN=""
INTERACTIVE_LAUNCH=0
if [ "$#" -eq 0 ] && [ -t 0 ]; then INTERACTIVE_LAUNCH=1; fi

cleanup() {
    local result=$?
    trap - EXIT
    unset VPN_PASSWORD OTP_SECRET OTP_CODE PHONE_CODE
    if [ "$INTERACTIVE_LAUNCH" -eq 1 ]; then
        printf '\n按回车关闭此窗口。'
        read -r _ </dev/tty || true
    fi
    exit "$result"
}
trap cleanup EXIT

fail() { printf '\n错误：%s\n' "$*" >&2; exit 1; }
note() { printf '%s\n' "$*"; }

check_mac() {
    [ "$(/usr/bin/uname -s)" = Darwin ] || fail '此工具只在你的 Mac 上运行。'
    [ -x /usr/bin/security ] || fail '找不到 macOS 钥匙串工具。'
}

find_cisco() {
    if [ -x /opt/cisco/secureclient/bin/vpn ]; then
        VPN_BIN=/opt/cisco/secureclient/bin/vpn
    elif [ -x /opt/cisco/anyconnect/bin/vpn ]; then
        VPN_BIN=/opt/cisco/anyconnect/bin/vpn
    else
        fail '找不到 Cisco 的 vpn 程序。请先确认 Cisco 客户端能正常手动连接。'
    fi
}

find_oath() {
    local candidate
    OATH_BIN=""
    for candidate in \
        /opt/local/bin/oathtool \
        /opt/homebrew/bin/oathtool \
        /usr/local/bin/oathtool \
        "$HOME/bin/oathtool" \
        "$HOME/.local/bin/oathtool"
    do
        if [ -f "$candidate" ] && [ -x "$candidate" ]; then
            OATH_BIN=$candidate
            return 0
        fi
    done
    fail '找不到 oathtool。可通过 MacPorts、Homebrew 或源码安装；支持 /opt/local/bin、/opt/homebrew/bin、/usr/local/bin、~/bin 和 ~/.local/bin。Homebrew 不是必需的。'
}

valid_label() { [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; }

validate_settings() {
    valid_label "$ETH_USERNAME" || fail 'ETH 用户名应为不含 @ 后缀的账号名称。'
    valid_label "$VPN_REALM" || fail 'Realm 格式无效，请使用现有 VPN 登录名中的 realm。'
    valid_label "$VPN_VPZ" || fail 'VPN 连接组格式无效。'
}

read_settings() {
    [ -f "$CONFIG_FILE" ] || fail '还未配置。请先运行本工具的 setup 命令。'
    local key='' value=''
    while IFS='=' read -r key value || [ -n "$key" ]; do
        case "$key" in
            username) ETH_USERNAME=$value ;;
            realm) VPN_REALM=$value ;;
            vpz) VPN_VPZ=$value ;;
            '') ;;
            *) fail '配置文件含有未知字段；请重新运行 setup。' ;;
        esac
    done < "$CONFIG_FILE"
    validate_settings
}

read_seed() {
    if ! OTP_SECRET=$(/usr/bin/security find-generic-password -a "$ETH_USERNAME" -s "$SECRET_SERVICE" -w); then
        fail '无法读取 OTP 密钥。请检查钥匙串提示；如尚未配置，请运行 setup。'
    fi
    [ -n "$OTP_SECRET" ] || fail '保存的 OTP 密钥为空。'
}

local_verify() {
    find_oath
    read_seed
    note '请查看手机 Google Authenticator 中的同一 ETH 条目。'
    printf '输入手机当前的六位验证码（输入隐藏，仅在本机比较）：'
    IFS= read -r -s PHONE_CODE </dev/tty || fail '未收到验证码。'
    printf '\n'
    [[ "$PHONE_CODE" =~ ^[0-9]{6}$ ]] || fail '验证码应为六位数字。'
    local epoch start_time candidates candidate matched
    epoch=$(/bin/date +%s)
    start_time=$(/bin/date -u -r "$((epoch - 30))" '+%Y-%m-%d %H:%M:%S UTC')
    if ! candidates=$(printf '%s' "$OTP_SECRET" | "$OATH_BIN" --totp=SHA1 --base32 --digits=6 --time-step-size=30 --window=2 --now="$start_time" - 2>/dev/null); then
        fail '无法生成验证码。请确认保存的是 Base32 OTP secret，而非二维码链接或六位数字。'
    fi
    matched=0
    while IFS= read -r candidate; do
        if [ "$candidate" = "$PHONE_CODE" ]; then matched=1; fi
    done <<< "$candidates"
    unset OTP_SECRET PHONE_CODE candidates candidate
    [ "$matched" -eq 1 ] || fail '手机与 Mac 的验证码不匹配，尚未尝试登录 VPN。检查 ETH 条目、密钥与两台设备时间，再运行 setup 或 verify。'
    note '本地核对成功：密钥可生成与手机一致的验证码（容许相邻一个时间窗口）。'
}

setup() {
    find_cisco
    find_oath
    local entered_url entered_realm
    note '一次性配置。密码和 OTP 密钥只输入你自己的 Mac 钥匙串。'
    printf 'ETH username（不含 @ 后缀）：'
    IFS= read -r ETH_USERNAME </dev/tty || fail '未收到用户名。'
    printf '当前 Cisco 连接地址（例如 sslvpn.ethz.ch/staff-net）：'
    IFS= read -r entered_url </dev/tty || fail '未收到连接地址。'
    entered_url=${entered_url#https://}
    entered_url=${entered_url%/}
    case "$entered_url" in
        sslvpn.ethz.ch/*) VPN_VPZ=${entered_url#sslvpn.ethz.ch/} ;;
        *) fail '请填写当前有效的 sslvpn.ethz.ch/连接组 地址。此工具仅向 ETH 的这个主机提交凭据。' ;;
    esac
    printf '登录名中的 realm（@ 后、.ethz.ch 前；回车采用 %s）：' "$VPN_VPZ"
    IFS= read -r entered_realm </dev/tty || fail '未收到 realm。'
    VPN_REALM=${entered_realm:-$VPN_VPZ}
    validate_settings

    note ''
    note '现在保存 OTP secret。请粘贴离线解析页显示的 Base32 密钥；不是手机上的六位数字。'
    note '接下来的输入由 macOS security 命令接收，输入内容不会显示，可能要求重复输入。'
    /usr/bin/security add-generic-password -a "$ETH_USERNAME" -s "$SECRET_SERVICE" -l "ETH VPN local helper OTP - $ETH_USERNAME" -U -w || fail 'OTP 密钥未保存成功。'
    local_verify

    note ''
    note '现在保存 ETH network password，即你平时用于 Wi-Fi / VPN 的密码。'
    /usr/bin/security add-generic-password -a "$ETH_USERNAME" -s "$PASSWORD_SERVICE" -l "ETH VPN local helper password - $ETH_USERNAME" -U -w || fail 'VPN 密码未保存成功。'
    /bin/mkdir -p "$CONFIG_DIR"
    /bin/chmod 700 "$CONFIG_DIR"
    printf 'username=%s\nrealm=%s\nvpz=%s\n' "$ETH_USERNAME" "$VPN_REALM" "$VPN_VPZ" > "$CONFIG_FILE"
    /bin/chmod 600 "$CONFIG_FILE"
    note ''
    note '配置已保存；此步骤没有向 ETH 发起登录。'
    note '下次双击本文件即可连接，或在终端运行：bash /本文件的路径 connect'
}

last_vpn_state() {
    # Cisco may print several state events. Only the final one is current.
    # Return a state word, never the raw transcript or an arbitrary error line.
    printf '%s\n' "$1" | /usr/bin/awk '
        /^[[:space:]]*(>>[[:space:]]*)?state:[[:space:]]*/ {
            sub(/\r$/, "")
            sub(/^[[:space:]]*(>>[[:space:]]*)?state:[[:space:]]*/, "")
            state = $1
        }
        END {
            if (state ~ /^[A-Za-z]+$/) print state
            else print "Unknown"
        }
    '
}

connect_vpn() {
    read_settings
    find_cisco
    find_oath
    local state state_name seconds_left connect_output='' connect_result=0
    state=$("$VPN_BIN" status 2>&1) || fail '无法读取 Cisco 状态，请先打开 Cisco 客户端检查。'
    state_name=$(last_vpn_state "$state")
    unset state
    if [ "$state_name" = Connected ]; then
        note 'Cisco 当前已有连接；无需再次登录。'
        return
    fi
    if [ "$state_name" != Disconnected ]; then
        fail "Cisco 最后报告的状态为 $state_name。请等待当前连接操作结束，或在 Cisco 界面检查后再试。"
    fi
    if ! VPN_PASSWORD=$(/usr/bin/security find-generic-password -a "$ETH_USERNAME" -s "$PASSWORD_SERVICE" -w); then
        fail '无法读取 VPN 密码，请检查本机钥匙串授权。'
    fi
    [ -n "$VPN_PASSWORD" ] || fail '保存的 VPN 密码为空。'
    read_seed
    # Finish Keychain prompts before generating a short-lived code.
    seconds_left=$((30 - $(/bin/date +%s) % 30))
    if [ "$seconds_left" -lt 5 ]; then /bin/sleep "$seconds_left"; fi
    if ! OTP_CODE=$(printf '%s' "$OTP_SECRET" | "$OATH_BIN" --totp=SHA1 --base32 --digits=6 --time-step-size=30 - 2>/dev/null); then
        fail 'OTP 生成失败；请运行 verify 检查本地密钥。'
    fi
    [[ "$OTP_CODE" =~ ^[0-9]{6}$ ]] || fail '生成的 OTP 格式不正确。'
    unset OTP_SECRET
    note "正在使用 Cisco 连接 $VPN_HOST/$VPN_VPZ …"
    # Some Cisco errors return exit code 0. Inspect the message as well.
    # Keep the connect transcript only in memory: after an early failure the
    # CLI may interpret or echo unused stdin, which contains credentials.
    if connect_output=$(printf '%s\n' "$ETH_USERNAME@$VPN_REALM.ethz.ch" "$VPN_PASSWORD" "$OTP_CODE" | "$VPN_BIN" -s connect "https://$VPN_HOST/$VPN_VPZ" 2>&1); then
        connect_result=0
    else
        connect_result=$?
    fi
    unset VPN_PASSWORD OTP_CODE
    case "$connect_output" in
        *'Another Cisco Secure Client application acquired it.'*|*'Another AnyConnect application acquired it.'*)
            unset connect_output
            note 'Cisco 报告：另一个客户端占用了连接控制权。'
            note '请在顶部菜单选择 Cisco Secure Client → Quit Cisco Secure Client（或按 ⌘Q），完整退出图形界面；只关闭窗口可能不够。'
            note '如果另一个终端仍停在 VPN>，请在那个会话输入 quit 并回车。随后只运行一次本脚本。'
            fail '本次连接未完成。无需为此重设密码或 OTP，也无需停止 Cisco 的后台 VPN 服务。'
            ;;
    esac
    unset connect_output
    state=$("$VPN_BIN" status 2>&1) || fail "连接后无法读取 Cisco 状态（连接命令退出码 $connect_result）。请在 Cisco 界面检查。"
    state_name=$(last_vpn_state "$state")
    unset state
    if [ "$state_name" = Connected ]; then
        note 'Cisco 已报告 Connected。'
    else
        fail "连接未完成：Cisco 最后报告的状态为 $state_name，连接命令退出码为 $connect_result。本工具没有自动重试。请在原 Cisco 界面查看具体提示；通过脚本再试前，请完整退出该界面。"
    fi
}

check_mac
case "${1:-}" in
    setup) setup ;;
    verify) read_settings; local_verify ;;
    connect|c) connect_vpn ;;
    disconnect|d) find_cisco; "$VPN_BIN" disconnect ;;
    status|s) find_cisco; "$VPN_BIN" status ;;
    '')
        if [ -f "$CONFIG_FILE" ]; then connect_vpn; else setup; fi
        ;;
    *) note '用法：bash eth-vpn.command [setup|verify|connect|disconnect|status]'; exit 2 ;;
esac
