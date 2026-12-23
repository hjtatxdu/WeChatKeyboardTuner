# 微信键盘调整（iOS 16.2 / Dopamine rootless）

针对 iOS 微信输入法 `wxkb.app/PlugIns/wxkb_plugin.appex` 的本地配置工具，以 **App + deb 包** 形式交付，卸载时按备份清单自动还原微信输入法默认状态。

**v1.1.9**：同步 `style.ini` 中 Shift / 删除 / 发送等硬编码灰白字段，使全部按键与所选配色一致；「暖阳橙」更名「活力橙」并提高饱和度；背景图片默认自动替换 appex 内全部疑似背景大图并校验解码，彻底移除 `install.log` 相关代码并清理旧日志。v1.1.8 起安装卡顿已解决（`postinst` 耗时约 1 秒）。

## 已校准的真实字段

| 功能 | 真实位置与格式 | 示例 |
|---|---|---|
| 长按 / 上滑快捷短语 | `[KEY_xxx]` 下的 `UPINPUT=`；`t9_number.ini` 数字键盘已用于存长短语 | `UPINPUT=手机：13924567592` |
| 深浅色配色 | `style.ini` 的 `[STYLE_NORMAL]` / `[STYLE_GRAY]` 等，值为 `浅色值,深色值`，色值 `#RRGGBB` 或 `#RRGGBBAA` | `BG=#FFFFFF,#BBBBBB66` |
| 键盘背景 | 直接覆盖 appex 内 `Background_Files/` 或背景图片资源 | `Background_Files/*.png` |

`INIDocument` 只改写命中的 key，其余行、顺序与注释原样保留，避免破坏 wxkb 私有格式；`UPINPUT` 含英文逗号或单引号时自动加单引号包裹（与样本 `[',',]` 格式一致）。

## 功能

1. **长按快捷短语**：在 `t9_number.ini` / `t26_pinyin.ini` / `t9_pinyin.ini` / `t26_en.ini` 中按目标键盘和按键增删、修改 `UPINPUT`；可一键读取当前 ini 中已有的全部短语再编辑。
2. **深浅色配色**：8 套推荐配色（微信原绿、极夜墨黑、冰川蓝、樱花粉、暮光紫、活力橙、奶油米白、液态玻璃），浅色/深色分别同步 `style.ini` 的普通键 / 功能键 / Shift / 发送 / 删除 / 强调色与文字色，并可调节深色键透明度（默认 `66` ≈ 40%，透出壁纸）。
3. **键盘背景**：支持相册选图或 4 张内置背景，默认自动替换 appex 内全部疑似背景大图（无需挑选文件名），也可展开「手动指定单个覆盖目标」；等比缩放长边至 2048px，按目标扩展名输出 PNG/JPEG 并校验解码。（v1.1.6 起已移除左上角图标修改界面，页面更简洁。）

**卸载还原**：`postinst` 首次安装时只备份体积很小的 `*.ini` 并生成 `filelist.txt`（批量 `cp` / `chmod`，安装不再卡顿）；图片在 App 覆盖前逐张增量备份并追加清单。`postrm` 在 `dpkg -r` 时按清单还原，长按短语 `UPINPUT` 因此会恢复为安装前默认状态。App 内也提供「还原默认」按钮。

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

`build-deb.sh` 会生成 `com.wxkb.tuner_1.1.9_iphoneos-arm64.deb`（rootless 布局 `./var/jb/Applications/...`）。`postinst` 用 `0755` + entitlements（`no-sandbox` / `platform-application` / `AppBundles`）伪签主二进制，并批量放宽 appex 资源权限；**不使用 setuid 4755**，否则 iOS 会禁用第三方中文键盘。App 内置素材位于 `App/BuiltinAssets/`，由 XcodeGen 作为资源打包进 App。

### 云端一键构建（无需 Mac）

仓库已附带 `.github/workflows/build-ios.yml`：把本目录推送到 GitHub 仓库后，在 Actions 页运行 **Build 微信键盘调整 IPA**（或 push 到 main/master 自动触发），macOS runner 会同时产出两个制品：

- `WeChatKeyboardTuner-ipa` → `微信键盘调整.ipa`（已用 `ldid -S` 伪签，可在越狱设备安装）
- `WeChatKeyboardTuner-deb` → `com.wxkb.tuner_1.1.9_iphoneos-arm64.deb`（实际生效用）

> 注意：普通 IPA 受 iOS 沙盒限制，无法读写 `wxkb_plugin.appex`；要让四个功能生效必须安装上面的 deb 包（IPA 仅作为应用本体分发）。

### 安装与卸载（越狱 iPhone）

```bash
sudo dpkg -i com.wxkb.tuner_1.1.9_iphoneos-arm64.deb
# 若主屏幕未出现图标，手动刷新一次：
sudo uicache -a
# 卸载（自动还原默认状态）
sudo dpkg -r com.wxkb.tuner
```

> v1.1.9 起 `postinst` 不再写任何调试日志，并会在升级时清理旧版本遗留的 `install.log`；同时保持 `backup` 目录可写，避免 App 增量备份图片时报错中断配色应用。

### Sileo 安装卡住时的处理

1. 强制关闭 Sileo，重新打开；若显示「已安装」但无图标，在终端执行 `sudo uicache -p` 并注销一次。
2. 若处于半安装状态，SSH 到手机后执行：

```bash
sudo dpkg --configure -a
sudo dpkg -r com.wxkb.tuner || true
sudo dpkg -i com.wxkb.tuner_1.1.9_iphoneos-arm64.deb
```

3. 若 `dpkg` 进程僵死：`sudo killall -9 dpkg`，再执行上面第 2 步。

## 使用提示

- 进入 App 后先到「状态」页确认已定位 `wxkb_plugin.appex` 且「原始备份：已就绪」。
- 改短语前建议先点「从当前 ini 读取已有短语」，这样是在真实当前值上增删，删除时可对照恢复。
- 改 26 键字母的 `UPINPUT` 会覆盖原有的上滑数字/符号输入；常用短语推荐放在 `t9_number.ini` 的数字键上（与样本中已配置的手机号、邮箱用法一致）。
- 背景图片在「背景图片」页点内置背景或相册图，直接点「应用修改」即可自动替换 appex 内全部疑似背景大图；如需只覆盖某个文件，展开「手动指定单个覆盖目标」选择即可。
- 每次点「应用修改」会先写 ini 与图片、统一伪签 appex，再强制结束**所有** `wxkb` 相关进程（含 `wxkb_plugin` 键盘扩展）。由于 iOS 键盘由宿主 App（微信/信息/备忘录）托管，若仍显示旧配色，请从后台彻底划掉当前输入 App 后重新打开键盘；也可到「状态」页点「强制重启微信输入法进程」。
- 「状态」页会显示当前 `style.ini` 的 `[STYLE_NORMAL] BG` 值，用于确认配色确实写入磁盘。

## 风险提示

- 非腾讯官方软件，修改第三方输入法 Bundle 内文件可能触发代码签名校验或导致键盘崩溃；请先确认已备份。
- 微信输入法升级后 ini 结构与资源命名可能变化，需要重新校准或还原。
- 仅适用于已越狱（Dopamine / rootless）且 iOS 16.2 及以上的设备。
