# 微信键盘调整（iOS 16.2 / Dopamine rootless）

针对 iOS 微信输入法 `wxkb.app/PlugIns/wxkb_plugin.appex` 的本地配置工具，以 **App + deb 包** 形式交付，卸载时按备份清单自动还原微信输入法默认状态。

**v1.1.11**：按用户反馈移除始终不生效的「背景图片」模块（页签、内置素材、图片替换与扫描代码全部删除，安装包更小）；修复 8 套配色选项只有左侧色块可点、右侧无反应的问题；App 启动时清理旧版遗留的暂存图片，维护脚本与一键诊断均不写任何日志文件。v1.1.10 起 `postinst` 每次安装/升级都递归放宽 appex 权限，App 按 PID 精确结束 wxkb 进程，配色已验证可随系统深浅模式自动切换。

## 已校准的真实字段

| 功能 | 真实位置与格式 | 示例 |
|---|---|---|
| 长按 / 上滑快捷短语 | `[KEY_xxx]` 下的 `UPINPUT=`；`t9_number.ini` 数字键盘已用于存长短语 | `UPINPUT=手机：13924567592` |
| 深浅色配色 | `style.ini` 的 `[STYLE_NORMAL]` / `[STYLE_GRAY]` 等，值为 `浅色值,深色值`，色值 `#RRGGBB` 或 `#RRGGBBAA` | `BG=#FFFFFF,#BBBBBB66` |

`INIDocument` 只改写命中的 key，其余行、顺序与注释原样保留，避免破坏 wxkb 私有格式；`UPINPUT` 含英文逗号或单引号时自动加单引号包裹（与样本 `[',',]` 格式一致）。

## 功能

1. **长按快捷短语**：在 `t9_number.ini` / `t26_pinyin.ini` / `t9_pinyin.ini` / `t26_en.ini` 中按目标键盘和按键增删、修改 `UPINPUT`；可一键读取当前 ini 中已有的全部短语再编辑。
2. **深浅色配色**：8 套推荐配色（微信原绿、极夜墨黑、冰川蓝、樱花粉、暮光紫、活力橙、奶油米白、液态玻璃），点选整行即应用；浅色/深色分别同步 `style.ini` 的普通键 / 功能键 / Shift / 发送 / 删除 / 强调色与文字色，由系统深浅模式自动切换，并可调节深色键透明度（默认 `66` ≈ 40%）。

> 左上角图标与键盘背景图片修改功能已移除：真机 ini 中无背景字段，覆盖 appex 图片资源实测不生效，保留只会增加界面复杂度与安装包体积。

**卸载还原**：`postinst` 首次安装时只备份体积很小的 `*.ini` 并生成 `filelist.txt`（批量 `cp` / `chmod`，安装不再卡顿）。`postrm` 在 `dpkg -r` 时按清单还原，长按短语 `UPINPUT` 因此会恢复为安装前默认状态。App 内也提供「还原默认」按钮。

## 构建（macOS + Xcode 14.2+）

```bash
brew install xcodegen dpkg
cd WeChatKeyboardTuner
xcodegen generate
xcodebuild -project WeChatKeyboardTuner.xcodeproj -scheme WeChatKeyboardTuner \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO build
./packaging/build-deb.sh build/Release-iphoneos/WeChatKeyboardTuner.app
```

`build-deb.sh` 会生成 `com.wxkb.tuner_1.1.11_iphoneos-arm64.deb`（rootless 布局 `./var/jb/Applications/...`）。`postinst` 用 `0755` + entitlements（`no-sandbox` / `platform-application` / `AppBundles`）伪签主二进制，并批量放宽 appex 资源权限；**不使用 setuid 4755**，否则 iOS 会禁用第三方中文键盘。

### 云端一键构建（无需 Mac）

仓库已附带 `.github/workflows/build-ios.yml`：把本目录推送到 GitHub 仓库后，在 Actions 页运行 **Build 微信键盘调整 IPA**（或 push 到 main/master 自动触发），macOS runner 会同时产出两个制品：

- `WeChatKeyboardTuner-ipa` → `微信键盘调整.ipa`（已用 `ldid -S` 伪签，可在越狱设备安装）
- `WeChatKeyboardTuner-deb` → `com.wxkb.tuner_1.1.11_iphoneos-arm64.deb`（实际生效用）

> 注意：普通 IPA 受 iOS 沙盒限制，无法读写 `wxkb_plugin.appex`；要让功能生效必须安装上面的 deb 包（IPA 仅作为应用本体分发）。

### 安装与卸载（越狱 iPhone）

```bash
sudo dpkg -i com.wxkb.tuner_1.1.11_iphoneos-arm64.deb
# 若主屏幕未出现图标，手动刷新一次：
sudo uicache -a
# 卸载（自动还原默认状态）
sudo dpkg -r com.wxkb.tuner
```

> v1.1.11 起系统内不产生任何日志文件：维护脚本不写日志，并会清理旧版遗留的 `install.log`；App 启动时清理旧版暂存图片；「一键诊断」只在内存中生成文本。`/var/mobile/Library/WeChatKeyboardTuner/backup` 仅存卸载还原必需的 `filelist.txt` / `permissions.txt`，卸载时由 `postrm` 一并删除。

### Sileo 安装卡住时的处理

1. 强制关闭 Sileo，重新打开；若显示「已安装」但无图标，在终端执行 `sudo uicache -p` 并注销一次。
2. 若处于半安装状态，SSH 到手机后执行：

```bash
sudo dpkg --configure -a
sudo dpkg -r com.wxkb.tuner || true
sudo dpkg -i com.wxkb.tuner_1.1.11_iphoneos-arm64.deb
```

3. 若 `dpkg` 进程僵死：`sudo killall -9 dpkg`，再执行上面第 2 步。

## 使用提示

- 进入 App 后先到「状态」页确认已定位 `wxkb_plugin.appex` 且「原始备份：已就绪」。
- 改短语前建议先点「从当前 ini 读取已有短语」，这样是在真实当前值上增删，删除时可对照恢复。
- 改 26 键字母的 `UPINPUT` 会覆盖原有的上滑数字/符号输入；常用短语推荐放在 `t9_number.ini` 的数字键上（与样本中已配置的手机号、邮箱用法一致）。
- 8 套配色选项整行都可点击，点选即写入并生效，无需再点底部「应用修改」。
- 每次点「应用修改」会先写 ini、统一伪签 appex，再强制结束**所有** `wxkb` 相关进程（含 `wxkb_plugin` 键盘扩展）。由于 iOS 键盘由宿主 App（微信/信息/备忘录）托管，若仍显示旧配色，请从后台彻底划掉当前输入 App 后重新打开键盘；也可到「状态」页点「强制重启微信输入法进程」。
- 「状态」页会显示当前 `style.ini` 的 `[STYLE_NORMAL] BG` 值，用于确认配色确实写入磁盘。

## 风险提示

- 非腾讯官方软件，修改第三方输入法 Bundle 内文件可能触发代码签名校验或导致键盘崩溃；请先确认已备份。
- 微信输入法升级后 ini 结构与资源命名可能变化，需要重新校准或还原。
- 仅适用于已越狱（Dopamine / rootless）且 iOS 16.2 及以上的设备。
