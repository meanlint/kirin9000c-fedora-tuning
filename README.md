# kirin9000c-fedora-tuning

适用于 **华为麒麟 9000C（12 核 `aarch64` + 8 GB 内存 + UFS 闪存 + 原厂 `5.10.97-33-9000c` 内核）** 上运行 **Fedora Linux** 的开源性能与系统调优配置包（MIT License，零闭源二进制）。

> **配套图形加速项目**：若需要 Maleoon 910 GPU 原生 Wayland / GLVND / Mesa GBM / Flatpak 硬件加速，请同时配合使用 [maleoon910-wayland-compat](https://github.com/meanlint/maleoon910-wayland-compat)。

---

## 为什么需要这个调优包？

在麒麟 9000C 上直接安装 Fedora（KDE Plasma 6 Wayland）后，即便 GPU 硬件加速已开启，日常使用仍常感觉比原厂银河麒麟卡顿，主要源于三个底层差异：

1. **Fedora 默认 `tuned`（`balanced`）将 CPU 强行降频至 418 MHz**
   - 麒麟 9000C 原厂内核编译了 `CONFIG_CPU_FREQ_DEFAULT_GOV_PERFORMANCE=y`，在原厂银河麒麟中由华为 `perfgenius_server` 将 3 个 CPU 簇（小核 1.53 GHz / 中核 2.15 GHz / 大核 2.49 GHz）维持在 `performance` 满频。
   - Fedora 默认启用的 `tuned`（`balanced` 方案）会在开机后把 3 个簇全部切到 `schedutil`（最低跌到 **418 MHz**），而 Fedora 上没有华为 `perfgenius` 的界面提频守护进程，导致 KWin 合成器频繁出现数十毫秒级掉帧（日志直接报 `scheduled expiry is in the past (-83ms), your system is too slow`）。
   - 直接切换 Fedora 内置的 `throughput-performance` 方案又会把 `vm.swappiness` 改成 `10`，反而破坏 ZRAM 内存压缩效果。
2. **原厂 5.10 内核未编译 `CONFIG_ZSWAP`，8 GB 内存下纯磁盘 Swap 卡顿明显**
   - 原厂内核 `5.10.97-33-9000c` 未启用 `CONFIG_ZSWAP`，但内置了完整的 `CONFIG_ZRAM=y` 与 `CONFIG_CRYPTO_ZSTD=y`。
   - 对 8 GB 内存（可用 ~7.3 GiB）机型配置 100% 内存容量、高优先级（`prio=100`）的 `zstd` ZRAM 交换盘，再配合 `vm.page-cluster=0` 等针对闪存+ZRAM 混合模式调优的内核参数，可将流畅可用内存等效扩展至 ~12 GiB，同时大幅减少 UFS 闪存写入。
3. **原厂 5.10 内核未启用 `CONFIG_RD_ZSTD`，默认 `dracut` 重建 initramfs 会导致无法开机**
   - Fedora 默认用 `zstd` 压缩 initramfs，但在该 5.10 内核上只有 `CONFIG_RD_GZIP=y`；固化 `compress="gzip"` 可确保以后安装 Plymouth 主题或触发 `dracut` 重建时始终生成可正常引导的镜像。

---

## 优化项一览

| 模块 | 配置文件 | 关键参数与作用 |
| :--- | :--- | :--- |
| **CPU 调频方案** | `config/tuned/profiles/kirin9000c-performance/tuned.conf`<br>`config/tuned/ppd.conf` | 恢复 3 簇 CPU 为 `governor=performance`（1.53 / 2.15 / 2.49 GHz），`balanced` 与 `performance` 均映射到该方案（**省电模式仍保留 `powersave`**），同时内联保留 ZRAM VM 参数 |
| **ZRAM 压缩内存** | `config/systemd/zram-generator.conf` | `zram-size = min(ram, 8192)`（~7.3 GiB）、`compression-algorithm = zstd`、`swap-priority = 100`（优先于磁盘 Swap `-2`） |
| **VM 虚拟内存** | `config/sysctl.d/99-zram-tuning.conf` | `vm.swappiness=100`（混合交换平衡值）、`vm.page-cluster=0`（关闭 32 KB 机械盘预读，按 4 KB 单页解压）、`vm.watermark_boost_factor=0`、`vm.watermark_scale_factor=125`（提前平滑后台回收） |
| **initramfs 兼容** | `config/dracut.conf.d/10-kylin-kernel.conf` | 固化 `compress="gzip"` 与 `add_drivers+=" btrfs "`，兼容原厂 5.10 内核 |

> **功耗与散热说明**：本方案面向 **台式机 / 插电使用场景**（如擎云 W515x / W585x），3 簇 CPU 锁定 `performance` 策略与原厂银河麒麟默认行为一致；如果你使用的是笔记本并希望省电，可在 KDE 电源管理中手动切换为 **省电（Power Saver）** 模式（已保留映射至 `powersave`）。

---

## 快速安装

### 前置依赖（Fedora）
```bash
sudo dnf install tuned tuned-ppd zram-generator zram-generator-defaults
```

### 方式一：脚本安装（推荐）
```bash
git clone https://github.com/meanlint/kirin9000c-fedora-tuning.git
cd kirin9000c-fedora-tuning
sudo ./scripts/install.sh
```
- 跨分区安装（例如从原厂麒麟挂载 Fedora 分区到 `/mnt`）：
  ```bash
  sudo ./scripts/install.sh --target /mnt
  ```
- 如需按需跳过某项，支持 `--no-zram` 或 `--no-dracut`。

### 方式二：打包为 `noarch` RPM 安装
```bash
sudo dnf install rpm-build
./scripts/build-rpm.sh
sudo dnf install --nogpgcheck ./dist/kirin9000c-fedora-tuning-*.noarch.rpm
```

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
