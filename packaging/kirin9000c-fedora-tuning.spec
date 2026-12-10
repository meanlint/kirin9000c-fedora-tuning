Name:           kirin9000c-fedora-tuning
Version:        1.0.3
Release:        1%{?dist}
Summary:        Fedora performance, TuneD CPUFreq, ZRAM and dracut tuning for Huawei Kirin 9000C
License:        MIT
BuildArch:      noarch
Source0:        kirin9000c-fedora-tuning-%{version}.tar.gz

Requires:       tuned
Requires:       zram-generator
Requires:       zram-generator-defaults

%description
Open-source performance and system tuning package for Fedora Linux (aarch64)
running on Huawei Kirin 9000C desktop machines with the vendor 5.10 kernel:
- Custom TuneD profile (kirin9000c-performance) restoring full-clock
  performance CPUFreq governor (1.53 / 2.15 / 2.49 GHz) across all 3 CPU
  clusters to eliminate Fedora's default schedutil (418 MHz) desktop stutter.
- Dynamic ZRAM (zram-size = ram, zstd, priority 100) and VM sysctl
  parameters for hybrid ZRAM + flash fallback swap systems (compensating for
  missing CONFIG_ZSWAP in the vendor 5.10 kernel).
- Dracut gzip compression rule preventing unbootable zstd initramfs images
  on vendor 5.10 kernels without CONFIG_RD_ZSTD.

%prep
%setup -q -n kirin9000c-fedora-tuning-%{version}

%build
# Pure configuration and shell scripts

%install
rm -rf %{buildroot}
install -Dm644 config/tuned/profiles/kirin9000c-performance/tuned.conf \
    %{buildroot}/etc/tuned/profiles/kirin9000c-performance/tuned.conf
install -Dm644 config/tuned/profiles/kirin9000c-balanced/tuned.conf \
    %{buildroot}/etc/tuned/profiles/kirin9000c-balanced/tuned.conf
install -Dm644 config/tuned/ppd.conf \
    %{buildroot}/usr/share/%{name}/ppd.conf
install -Dm644 config/systemd/zram-generator.conf \
    %{buildroot}/etc/systemd/zram-generator.conf
install -Dm644 config/sysctl.d/99-zram-tuning.conf \
    %{buildroot}/etc/sysctl.d/99-zram-tuning.conf
install -Dm644 config/dracut.conf.d/10-kylin-kernel.conf \
    %{buildroot}/etc/dracut.conf.d/10-kylin-kernel.conf
install -Dm755 scripts/verify.sh \
    %{buildroot}/usr/bin/kirin9000c-tuning-verify
install -Dm644 README.md %{buildroot}/usr/share/doc/%{name}/README.md
install -Dm644 LICENSE %{buildroot}/usr/share/licenses/%{name}/LICENSE

%post
if [ -f /etc/tuned/ppd.conf ] && [ ! -f /etc/tuned/ppd.conf.kirin9000c-bak ]; then
    cp -a /etc/tuned/ppd.conf /etc/tuned/ppd.conf.kirin9000c-bak
fi
cp -f /usr/share/%{name}/ppd.conf /etc/tuned/ppd.conf
if command -v tuned-adm >/dev/null 2>&1 && [ -r /proc/sys/kernel/random/boot_id ]; then
    tuned-adm profile kirin9000c-balanced >/dev/null 2>&1 || true
    printf 'balanced\n' > /etc/tuned/ppd_base_profile
    systemctl try-restart tuned-ppd.service >/dev/null 2>&1 || true
else
    printf 'kirin9000c-balanced\n' > /etc/tuned/active_profile
    printf 'balanced\n' > /etc/tuned/ppd_base_profile
    printf 'auto\n' > /etc/tuned/profile_mode
fi
if command -v sysctl >/dev/null 2>&1 && [ -r /proc/sys/kernel/random/boot_id ]; then
    sysctl --system >/dev/null 2>&1 || true
fi

%preun
if [ "$1" -eq 0 ]; then
    if [ -f /etc/tuned/ppd.conf.kirin9000c-bak ]; then
        mv -f /etc/tuned/ppd.conf.kirin9000c-bak /etc/tuned/ppd.conf
    fi
    if command -v tuned-adm >/dev/null 2>&1 && [ -r /proc/sys/kernel/random/boot_id ]; then
        tuned-adm profile balanced >/dev/null 2>&1 || true
        systemctl try-restart tuned-ppd.service >/dev/null 2>&1 || true
    elif [ -d /etc/tuned ]; then
        printf 'balanced\n' > /etc/tuned/active_profile
        printf 'balanced\n' > /etc/tuned/ppd_base_profile
    fi
fi

%files
%license /usr/share/licenses/%{name}/LICENSE
%doc /usr/share/doc/%{name}/README.md
/usr/bin/kirin9000c-tuning-verify
/usr/share/%{name}/ppd.conf
%config(noreplace) /etc/tuned/profiles/kirin9000c-performance/tuned.conf
%config(noreplace) /etc/tuned/profiles/kirin9000c-balanced/tuned.conf
%config(noreplace) /etc/systemd/zram-generator.conf
%config(noreplace) /etc/sysctl.d/99-zram-tuning.conf
%config(noreplace) /etc/dracut.conf.d/10-kylin-kernel.conf

%changelog
* Thu Dec 10 2026 kirin9000c-fedora-tuning contributors - 1.0.3-1
- Fix tuned-ppd.service failing on boot with KeyError: 'kirin9000c-balanced': /etc/tuned/ppd_base_profile must contain the PPD profile name ("balanced"), not the TuneD profile name ("kirin9000c-balanced").

* Thu Dec 10 2026 kirin9000c-fedora-tuning contributors - 1.0.2-1
- Fix tuned-ppd.service failing on boot with "Duplicate profile mapping in '/etc/tuned/ppd.conf'": add kirin9000c-balanced profile (include=kirin9000c-performance) so PPD balanced/performance/power-saver map 1-to-1 injectively, and map [battery] balanced=balanced-battery.

* Wed Dec 09 2026 kirin9000c-fedora-tuning contributors - 1.0.1-1
- Change zram-size from fixed cap min(ram, 8192) to dynamic zram-size = ram so ZRAM scales naturally across 8 GB / 16 GB / 32 GB+ systems.
- Make noarch RPM installation the recommended installation method in README.

* Wed Dec 09 2026 kirin9000c-fedora-tuning contributors - 1.0.0-1
- Initial release: kirin9000c-performance TuneD profile, ZRAM zstd + VM sysctl tuning, dracut gzip config, and kirin9000c-tuning-verify CLI.
