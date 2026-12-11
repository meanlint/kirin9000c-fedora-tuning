Name:           kirin9000c-fedora-tuning
Version:        2.0.0
Release:        1%{?dist}
Summary:        TuneD CPUFreq profiles for Huawei Kirin 9000C on Fedora Linux
License:        MIT
BuildArch:      noarch
Source0:        kirin9000c-fedora-tuning-%{version}.tar.gz

Requires:       tuned

%description
Open-source TuneD CPUFreq profile package for Fedora Linux (aarch64)
running on Huawei Kirin 9000C systems with the vendor 5.10 kernel:
- Provides kirin9000c-performance and kirin9000c-balanced TuneD profiles
  plus tuned-ppd mapping to restore the vendor kernel's full-clock
  performance CPUFreq governor (1.53 / 2.15 / 2.49 GHz) on AC power
  while preserving KDE/GNOME power-saver and laptop battery switching.
- Does not touch ZRAM, VM sysctl, or dracut initramfs configuration,
  leaving those choices entirely to the user.

Note: On battery-less Kirin 9000C desktops (e.g. Qingyun W515x/W585x),
simply disabling or removing tuned/tuned-ppd is usually preferable
because the vendor 5.10 kernel already defaults to governor=performance
with native cpuidle C-states.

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

%changelog
* Fri Dec 11 2026 kirin9000c-fedora-tuning contributors - 2.0.0-1
- Focus the package strictly on TuneD CPUFreq profiles (kirin9000c-balanced / kirin9000c-performance) and tuned-ppd mapping.
- Remove ZRAM, VM sysctl, and dracut initramfs configurations so users retain full control over memory and initramfs settings; remove unused x86/sysctl overrides from kirin9000c-performance/tuned.conf.
- Document that battery-less desktop users can alternatively disable or remove tuned/tuned-ppd to rely on the vendor kernel's native performance governor + cpuidle.

* Thu Dec 10 2026 kirin9000c-fedora-tuning contributors - 1.0.3-1
- Fix tuned-ppd.service failing on boot with KeyError: 'kirin9000c-balanced': /etc/tuned/ppd_base_profile must contain the PPD profile name ("balanced"), not the TuneD profile name ("kirin9000c-balanced").

* Thu Dec 10 2026 kirin9000c-fedora-tuning contributors - 1.0.2-1
- Fix tuned-ppd.service failing on boot with "Duplicate profile mapping in '/etc/tuned/ppd.conf'": add kirin9000c-balanced profile (include=kirin9000c-performance) so PPD balanced/performance/power-saver map 1-to-1 injectively, and map [battery] balanced=balanced-battery.

* Wed Dec 09 2026 kirin9000c-fedora-tuning contributors - 1.0.1-1
- Change zram-size from fixed cap min(ram, 8192) to dynamic zram-size = ram so ZRAM scales naturally across 8 GB / 16 GB / 32 GB+ systems.
- Make noarch RPM installation the recommended installation method in README.

* Wed Dec 09 2026 kirin9000c-fedora-tuning contributors - 1.0.0-1
- Initial release: kirin9000c-performance TuneD profile, ZRAM zstd + VM sysctl tuning, dracut gzip config, and kirin9000c-tuning-verify CLI.
