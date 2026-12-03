# ThinkPad L14 Gen 1 的 OpenCore EFI

> **先说睡眠。** 这台机器偶发会在睡眠唤醒后内置键盘和触控板一起失效，重启才恢复。上游 VoodooRMI 有对应的 issue（#199），修复还没合并进正式版，测试版驱动也有人报告会死机，所以 EFI 里的驱动先不动。**建议暂时关掉系统睡眠，只留关屏**，仓库里的 `睡眠唤醒修复.command` 双击选 1 就行，会自动备份原来的电源设置。选 3 可以恢复。等上游出了正式修复再更新。下面是完整的 EFI 说明。

一台 i5-10210U 的 L14 Gen 1，现在跑着 Sequoia 15.8.3。起点是 [elpanarandom 的仓库](https://github.com/elpanarandom/Thinkpad-L14-Gen-1-EFI-HACKINTOSH)，他测到 15.1 就停在那儿了，2024 年 10 月之后没再动过。我在他的配置上用 WorkBuddy 一路查一路改，把几个卡住的地方修好了。同型号的人可以直接用，遇到问题也可以顺着下面的思路自己查。

## 这台机器

| 部件 | 型号 |
|---|---|
| CPU | Intel Core i5-10210U |
| 内存 | 16 GB DDR4 |
| 核显 | Intel UHD 620，设备 ID 0x3e9b |
| 硬盘 | 512 GB NVMe |
| 无线 | 联发科 MTK 网卡，AirportMtkWlan 加 AirportMtkBt |
| SMBIOS | MacBookPro16,3 |
| OpenCore | 见 EFI/OC/OpenCore.efi 版本信息 |

## 修好的四个问题

**硬盘引导不了。** U 盘装完系统，把 EFI 复制进硬盘分区，开机还是进不去。问题出在压缩包，原仓库解出来是 BOOT 和 OC 两个文件夹，外面少了 EFI 这一层。UEFI 认的是 `EFI/BOOT/BOOTx64.efi` 这个死路径，少一层它就当没看见。补上目录，一次就起来。

**触控板和小红点没反应。** 原配置把 VoodooRMI 里的 `RMISMBus.kext` 和 `VoodooInput.kext` 关着。我打开它们，同时关掉 `RMII2C.kext` 和 VoodooPS2 里那份重复的 VoodooInput，两份输入驱动同时在谁都干活不利索。轻按是另一回事，那是 macOS 自己的开关，进系统后跑一次就好。

```
defaults write com.apple.AppleMultitouchTrackpad Clicking -int 1
```

**电池电量不显示。** 这个最折腾。一开始怀疑 YogaSMC 跟 VirtualSMC 打架，禁用了没用。抓诊断日志才看明白，kext 全都加载了，`BatteryInstalled` 还是 No，容量全是 0，`CellVoltage` 读出个 16000。毛病出在 ACPI，DSDT 里电池字段 16 位和 32 位混着写，系统读不出正确的数。后来加了 `SSDT-BATX.aml` 热补丁，在 ACPI Patch 里把 `Notify(BAT0)` 和 `Notify(BAT1)` 都改成 `Notify(BATX)`，电量、循环次数、设计容量这才都出来。修好后看日志，满充 2912/3059 mAh，循环 469 次，设计容量 4054 mAh，跟机器对得上。

**开机菜单里 EFI 排第一。** 装好后把 `ShowPicker` 设成 `False`、`Timeout` 设成 `0`，菜单就藏起来了。这里有个坑，光隐藏不够，OpenCore 可能还是默认进 EFI，要在系统里进一次启动菜单，光标挪到 macOS 那项按 `Ctrl+Enter` 定成默认。装机阶段反过来，得让菜单出来，下面单独讲。

## 实际验证过的

装好后在机器上逐项查过。

| 项目 | 结果 |
|---|---|
| 电池 | 满充 2912/3059 mAh，循环 469 次，设计容量 4054 mAh |
| 显卡 | UHD 620，1920x1080@60Hz，Metal 3，亮度自动调节 |
| 声卡 | `alcid=11`，扬声器、麦克风、Line In 都在 |
| 网络 | WiFi 已连，蓝牙开，以太网用 IntelMausi |
| USB | 摄像头、指纹、2.4G 接收器都识别 |
| 触控板 | VoodooRMI 加 PS2Trackpad，轻按已开 |
| 存储 | APFS 正常，SIP 是 custom，黑苹果标准配置 |
| 稳定性 | 没有 kernel panic |

## 还没解决的

睡眠的问题是偶发的，不是每次都会犯，但一旦碰上就得重启。根子在 VoodooRMI 的睡眠唤醒流程，上游 issue #199 有人盯着，PR #200 试过修但一直没合并，测试版反馈也不稳。现阶段最省事的办法就是别让它睡：跑仓库里的 `睡眠唤醒修复.command`，选 1，关掉系统睡眠只留关屏。脚本会备份原设置，选 3 能还原。合盖也不会睡，放包里之前记得关机。上游出了正式修复我再更新这份 EFI。

`USBPorts.kext` 是从原作者那儿继承来的空壳，只有 Info.plist 没有二进制，目前所有 USB 设备都认得好好的，端口精细映射没生效而已，真要修得用 Hackintool 按自己机器重新生成一份。

原 README 提到的 Sidecar、Handoff、SD 卡槽和指纹，我这边没再逐个确认。

## 睡眠修复脚本

仓库根目录的 `睡眠唤醒修复.command` 和 `睡眠唤醒修复说明.md`，双击前者会出菜单：

| 选项 | 作用 |
|---|---|
| 1 应用修复 | 关掉系统睡眠，保留关屏（推荐） |
| 2 测试模式 | 临时允许睡眠，用来确认问题还在不在 |
| 3 恢复 | 还原到修复前的电源设置 |
| 4 状态 | 查看当前电源策略和睡眠总开关 |

脚本不改 EFI、不动驱动，只调 `pmset`，运行前会备份当前设置。选 1 后关屏照常工作：电池 5 分钟、插电 20 分钟；合盖不再睡眠，放包里前请关机。需要管理员密码。

## 装机和日常用，两份配置

`EFI/OC/config.plist` 现在是**装机阶段的配置**，开箱就是菜单模式，不用你先改。刚装系统那会儿 U 盘安装盘和硬盘系统盘摆在一起，菜单得让人看见、能自己选，所以它把 `ShowPicker` 设成 `True`、`Timeout` 设成 `-1`（无限等，不会自己跳进 EFI）、`HideAuxiliary` 设成 `False`，Recovery 这些辅助项也列出来。

系统装好、驱动都调试顺了，再换成日常配置。仓库最外侧那份 `config-日常用.plist` 就是，`ShowPicker=False`、`Timeout=0`，开机直接进系统，不再显菜单。它放在 `EFI/` 外面，你不动它就不会影响现在能用的那份。

替换做法。先把 EFI 分区挂上，用 OpenCore Configurator 或者 `mount_efi.sh` 都行，假设挂到了 `/Volumes/EFI`。装好系统后执行

```
cp "config-日常用.plist" "/Volumes/EFI/EFI/OC/config.plist"
```

把现在的菜单版配置先留个底也行

```
cp "/Volumes/EFI/EFI/OC/config.plist" "/Volumes/EFI/EFI/OC/config-装机阶段备份.plist"
```

换完还有一步要紧。光把菜单藏起来不够，OpenCore 可能还是默认进 EFI。进一次启动菜单，光标挪到 macOS 那项按 `Ctrl+Enter` 定成默认，以后开机就不显菜单了。

想自己改也行。用 Plist Editor Pro 或者 OpenCore Configurator 打开 `EFI/OC/config.plist`，找 `Misc` 下的 `Boot`，把 `ShowPicker` 改成 `False`、`Timeout` 改成 `0`，再去 `Misc` 下的 `Security` 把 `HideAuxiliary` 设成 `True`。改回去就是菜单模式，反过来填就行。改之前记得备份。

仓库里还有个 `config-picker-backup.plist`，那是早期备份，能出菜单，但里面没有 BATX 电池补丁。留着只是让你有个旧版本参照，装机别用它，用它装完电量显示又得重新修一遍。

## 用之前

**三码自己生成。** 仓库里的序列号、MLB、UUID 和 ROM 都是占位符，故意写成通不过苹果验证的样子。直接用会出 iMessage、FaceTime 和 App Store 登录问题。拿 [MacRDC](https://github.com/headkaze/MacRDC) 或者 OpenCore Configurator 按自己机器生成一套，填进 `EFI/OC/config.plist` 的 `PlatformInfo/Generic`。两份配置都要填，装机那份用占位符也能引导，但日常那份必须是你自己的。硬件也得对得上，这套是 i5-10210U 加 UHD 620，CPU 或者显卡不一样就得重做 SMBIOS 和设备属性注入。

**覆盖前先备份。** 把 `EFI` 整个目录复制到硬盘的 EFI 分区，覆盖原来的内容。动手之前留一份能用的 config。

基础配置来自 elpanarandom，电池补丁的思路参考了社区里关于 SSDT-BATX 的讨论。上面这些改动是 2026 年 12 月用 WorkBuddy 辅助做的。
