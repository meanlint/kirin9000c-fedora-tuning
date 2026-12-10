# kirin9000c-fedora-tuning

适用于 **华为麒麟 9000C（12 核 `aarch64` + 原厂 `5.10.97-33-9000c` 内核）** 上运行 **Fedora Linux** 的开源性能与系统调优配置包（MIT License，零闭源二进制）。

> **麒麟 9000C 开源 Linux 配套生态**：
> - GPU 原生 Wayland / GLVND / Mesa GBM / Flatpak 硬件加速：[maleoon910-wayland-compat](https://github.com/meanlint/maleoon910-wayland-compat)
> - 全发行版声卡音频路由修复（PipeWire / PulseAudio，修复视频首帧卡死与耳机/HDMI/DP 热插拔）：[kirin9000c-linux-audio](https://github.com/meanlint/kirin9000c-linux-audio)

---

## 为什么需要这个调优包？

在麒麟 9000C 上直接安装 Fedora（KDE Plasma 6 Wayland）后，即便 GPU 硬件加速已开启，日常使用仍常感觉比原厂银河麒麟卡顿，主要源于三个底层差异：

1. **Fedora 默认 `tuned`（`balanced`）将 CPU 强行降频至 418 MHz**
   - 麒麟 9000C 原厂内核编译了 `CONFIG_CPU_FREQ_DEFAULT_GOV_PERFORMANCE=y`，在原厂银河麒麟中由华为 `perfgenius_server` 将 3 个 CPU 簇（小核 1.53 GHz / 中核 2.15 GHz / 大核 2.49 GHz）维持在 `performance` 满频。
   - Fedora 默认启用的 `tuned`（`balanced` 方案）会在开机后把 3 个簇全部切到 `schedutil`（最低跌到 **418 MHz**），而 Fedora 上没有华为 `perfgenius` 的界面提频守护进程，导致 KWin 合成器频繁出现数十毫秒级掉帧（日志直接报 `scheduled expiry is in the past (-83ms), your system is too slow`）。
   - 直接切换 Fedora 内置的 `throughput-performance` 方案又会把 `vm.swappiness` 改成 `10`，反而破坏 ZRAM 内存压缩效果。
2. **原厂 5.10 内核未编译 `CONFIG_ZSWAP`，内存吃紧时纯磁盘 Swap 卡顿明显**
   - 原厂内核 `5.10.97-33-9000c` 未启用 `CONFIG_ZSWAP`，但内置了完整的 `CONFIG_ZRAM=y` 与 `CONFIG_CRYPTO_ZSTD=y`。
   - 配置按物理内存动态自适应的 **`zram-size = ram`**（不设硬上限，按需分配内存、不浪费空闲内存）、高优先级（`prio=100`）的 `zstd` ZRAM 交换盘，再配合 `vm.page-cluster=0` 等针对闪存+ZRAM 混合模式调优的内核参数，可显著扩展流畅可用内存并大幅减少闪存写入。
3. **原厂 5.10 内核未启用 `CONFIG_RD_ZSTD`，默认 `dracut` 重建 initramfs 会导致无法开机**
   - Fedora 默认用 `zstd` 压缩 initramfs，但在该 5.10 内核上只有 `CONFIG_RD_GZIP=y`；固化 `compress="gzip"` 可确保以后安装 Plymouth 主题或触发 `dracut` 重建时始终生成可正常引导的镜像。

---

## 优化项一览

| 模块 | 配置文件 | 关键参数与作用 |
| :--- | :--- | :--- |
| **CPU 调频方案** | `config/tuned/profiles/kirin9000c-performance/tuned.conf`<br>`config/tuned/profiles/kirin9000c-balanced/tuned.conf`<br>`config/tuned/ppd.conf` | 恢复 3 簇 CPU 为 `governor=performance`（1.53 / 2.15 / 2.49 GHz）；`balanced → kirin9000c-balanced`（继承 `kirin9000c-performance`）、`performance → kirin9000c-performance`、`power-saver → powersave`、`[battery] balanced → balanced-battery`，严格满足 `tuned-ppd` 一一映射要求，同时内联保留 ZRAM VM 参数 |
| **ZRAM 压缩内存** | `config/systemd/zram-generator.conf` | `zram-size = ram`（按实际物理内存自动适配，不写死上限）、`compression-algorithm = zstd`、`swap-priority = 100`（优先于磁盘 Swap `-2`） |
| **VM 虚拟内存** | `config/sysctl.d/99-zram-tuning.conf` | `vm.swappiness=100`（混合交换平衡值）、`vm.page-cluster=0`（关闭 32 KB 机械盘预读，按 4 KB 单页解压）、`vm.watermark_boost_factor=0`、`vm.watermark_scale_factor=125`（提前平滑后台回收） |
| **initramfs 兼容** | `config/dracut.conf.d/10-kylin-kernel.conf` | 固化 `compress="gzip"` 与 `add_drivers+=" btrfs "`，兼容原厂 5.10 内核 |

> **功耗与散热说明**：本方案面向 **台式机 / 插电使用场景**（如擎云 W515x / W585x），3 簇 CPU 锁定 `performance` 策略与原厂银河麒麟默认行为一致；如果你使用的是笔记本并希望省电，可在 KDE 电源管理中手动切换为 **省电（Power Saver）** 模式（已保留映射至 `powersave`）。

---

## 快速安装

### 方式一：直接安装 Release 预打包 `noarch` RPM（推荐）

本包为纯配置与校验脚本的通用 `noarch` RPM（无任何二进制编译或本机探测逻辑，适用于 Fedora 41+），可直接从 [GitHub Releases](https://github.com/meanlint/kirin9000c-fedora-tuning/releases/latest) 一键安装，自动拉齐 `tuned`、`zram-generator`、`zram-generator-defaults` 依赖，并支持 `rpm -V` 校验与 `dnf remove` 无残留回滚：

```bash
sudo dnf install --nogpgcheck \
  https://github.com/meanlint/kirin9000c-fedora-tuning/releases/download/v1.0.2/kirin9000c-fedora-tuning-1.0.2-1.noarch.rpm
```

也可先到 [Releases 页面](https://github.com/meanlint/kirin9000c-fedora-tuning/releases/latest) 手动下载 `.noarch.rpm`（附带 `SHA256SUMS` 校验文件），再本地安装：

```bash
sudo dnf install --nogpgcheck ./kirin9000c-fedora-tuning-*.noarch.rpm
```

### 方式二：从源码本地构建 RPM

如需自行审查或定制参数后打包：

```bash
git clone https://github.com/meanlint/kirin9000c-fedora-tuning.git
cd kirin9000c-fedora-tuning
sudo dnf install rpm-build
./scripts/build-rpm.sh
sudo dnf install --nogpgcheck ./dist/kirin9000c-fedora-tuning-*.noarch.rpm
```

### 方式三：脚本安装（支持跨分区安装或按需跳过模块）

```bash
sudo dnf install tuned tuned-ppd zram-generator zram-generator-defaults
sudo ./scripts/install.sh
```
- 跨分区安装（例如从原厂麒麟挂载 Fedora 分区到 `/mnt`）：
  ```bash
  sudo ./scripts/install.sh --target /mnt
  ```
- 如需按需跳过某项，支持 `--no-zram` 或 `--no-dracut`。

---

## 验证与卸载

重启进入 Fedora 后，运行内置只读自检命令：
```bash
kirin9000c-tuning-verify
```
或手动查看关键指标：
```bash
tuned-adm active
cat /sys/devices/system/cpu/cpufreq/policy*/scaling_governor
zramctl
swapon --show
```

如需完整回滚至 Fedora 默认配置：
- 脚本安装：`sudo ./scripts/uninstall.sh`
- RPM 安装：`sudo dnf remove kirin9000c-fedora-tuning`

---

## License

[MIT License](LICENSE)
