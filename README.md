# kirin9000c-fedora-tuning

适用于 **华为麒麟 9000C（12 核 `aarch64` + 原厂 `5.10.97-33-9000c` 内核）** 上运行 **Fedora Linux** 的开源 **TuneD CPU 调频方案包**（MIT License，纯文本配置，零闭源二进制）。

> **台式机用户重要提示（擎云 W515x / W585x 等无电池机型）**：
> 麒麟 9000C 原厂 5.10 内核已默认编译 `CONFIG_CPU_FREQ_DEFAULT_GOV_PERFORMANCE=y`，且待机降功耗由内核底层的 `cpuidle`（`WFI` / `cluster-sleep`）独立负责，**并不依赖 `tuned`**。
> 如果你是**台式机用户**、不需要 KDE/GNOME 的“省电 / 平衡 / 性能”电源模式滑块，**更好的选择是直接停用或卸载 Fedora 自带的 `tuned` / `tuned-ppd`**——这样既能保持原厂内核默认的满血频率，又能省下约 67 MB 的 Python 守护进程常驻内存，系统更干净：
> ```bash
> # 方案 A：彻底屏蔽服务（推荐，跨版本 dnf 升级也不会自动拉起）
> sudo systemctl mask --now tuned tuned-ppd
>
> # 方案 B：直接卸载，并在 /etc/dnf/dnf.conf 中排除，防止大版本升级重新拉回
> sudo dnf remove tuned tuned-ppd
> # 并在 /etc/dnf/dnf.conf 的 [main] 下追加：excludepkgs=tuned,tuned-ppd
> ```
> **本仓库主要面向希望保留 `tuned` / `tuned-ppd` 的用户**——例如 **麒麟 9000C 笔记本（如华为擎云 L420x）** 需要插电满频 + 离电省电自动切换，或希望保留桌面电源模式滑块的场景。

> **麒麟 9000C 开源 Linux 配套生态**：
> - GPU 原生 Wayland / GLVND / Mesa GBM / Flatpak 硬件加速：[maleoon910-wayland-compat](https://github.com/meanlint/maleoon910-wayland-compat)
> - 全发行版声卡音频路由修复（PipeWire / PulseAudio，修复视频首帧卡死与耳机/HDMI/DP 热插拔）：[kirin9000c-linux-audio](https://github.com/meanlint/kirin9000c-linux-audio)

---

## 为什么需要这个 TuneD 调频方案？

在麒麟 9000C 原厂 5.10 内核上安装 Fedora（KDE Plasma 6 / GNOME）后，如果保留系统默认的 `tuned` / `tuned-ppd`：

1. **Fedora 默认 `tuned`（`balanced`）会把 3 簇 CPU 强行降频到 418 MHz**
   - 原厂内核默认使用 `governor=performance`（小核 1.53 GHz / 中核 2.15 GHz / 大核 2.49 GHz）。
   - Fedora 默认启用的 `tuned` `balanced` 方案会在开机后把 3 簇 CPU 全部切到 `schedutil`（最低跌到 **418 MHz**，而 `cpufreq_hv` 调频切换延迟标称达 `2 ms`），且 Fedora 上没有原厂银河麒麟的 `perfgenius` 提频守护进程，导致 KWin 合成器频繁掉帧（日志直接报 `scheduled expiry is in the past (-83ms), your system is too slow`）。
2. **直接切 Fedora 内置的 `throughput-performance` 方案会篡改系统 VM 参数**
   - 内置 `throughput-performance` 会把 `vm.swappiness` 改成 `10` 等服务器参数，干扰用户自己的 ZRAM / 内存配置。
3. **本方案只做一件事、不做多余侵入**
   - 自 `v2.0.0` 起，本项目**只负责 TuneD CPU 调频策略**，不再修改 ZRAM、VM `sysctl` 或 `dracut` initramfs 打包配置——这些系统级配置完全交由用户按自身硬件与需求自行决定。

---

## 包含内容

| 文件 | 作用 |
| :--- | :--- |
| `config/tuned/profiles/kirin9000c-performance/tuned.conf` | 仅将 CPUFreq governor 设为 `performance`（1.53 / 2.15 / 2.49 GHz），不触碰任何 `sysctl` / ZRAM 参数 |
| `config/tuned/profiles/kirin9000c-balanced/tuned.conf` | 继承 `kirin9000c-performance`，满足 `tuned-ppd` 一一映射要求，使插电默认“平衡”模式即享满频 |
| `config/tuned/ppd.conf` | 映射 `balanced → kirin9000c-balanced`、`performance → kirin9000c-performance`、`power-saver → powersave`、笔记本离电 `[battery] balanced → balanced-battery` |
| `scripts/verify.sh`（`/usr/bin/kirin9000c-tuning-verify`） | 只读自检脚本，检查 TuneD 激活方案、`tuned-ppd` 状态与三簇 CPU 当前频率/governor |

---

## 快速安装

### 方式一：直接安装 Release 预打包 `noarch` RPM（推荐）

本包为纯配置与校验脚本的通用 `noarch` RPM（适用于 Fedora 41+），可从 [GitHub Releases](https://github.com/meanlint/kirin9000c-fedora-tuning/releases/latest) 直接安装，并支持 `rpm -V` 校验与 `dnf remove` 无残留回滚：

```bash
sudo dnf install --nogpgcheck \
  https://github.com/meanlint/kirin9000c-fedora-tuning/releases/download/v2.0.0/kirin9000c-fedora-tuning-2.0.0-1.noarch.rpm
```

也可先到 [Releases 页面](https://github.com/meanlint/kirin9000c-fedora-tuning/releases/latest) 手动下载 `.noarch.rpm`（附带 `SHA256SUMS` 校验文件），再本地安装：

```bash
sudo dnf install --nogpgcheck ./kirin9000c-fedora-tuning-*.noarch.rpm
```

### 方式二：从源码本地构建 RPM

```bash
git clone https://github.com/meanlint/kirin9000c-fedora-tuning.git
cd kirin9000c-fedora-tuning
sudo dnf install rpm-build
./scripts/build-rpm.sh
sudo dnf install --nogpgcheck ./dist/kirin9000c-fedora-tuning-*.noarch.rpm
```

### 方式三：脚本安装（支持跨分区安装）

```bash
sudo dnf install tuned tuned-ppd
sudo ./scripts/install.sh
```
- 跨分区安装（例如从原厂麒麟挂载 Fedora 分区到 `/mnt`）：
  ```bash
  sudo ./scripts/install.sh --target /mnt
  ```

---

## 验证与卸载

安装后运行内置只读自检命令：
```bash
kirin9000c-tuning-verify
```
或手动查看关键指标：
```bash
tuned-adm active
cat /sys/devices/system/cpu/cpufreq/policy*/scaling_governor
```

如需完整回滚至 Fedora 默认配置：
- RPM 安装：`sudo dnf remove kirin9000c-fedora-tuning`
- 脚本安装：`sudo ./scripts/uninstall.sh`

---

## License

[MIT License](LICENSE)
