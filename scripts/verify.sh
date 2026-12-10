#!/usr/bin/env bash
# Read-only health check for kirin9000c-fedora-tuning.
# MIT License — kirin9000c-fedora-tuning
set -u

PASS=0
WARN=0
FAIL=0

pass() { printf '[PASS] %s\n' "$1"; PASS=$((PASS + 1)); }
warn() { printf '[WARN] %s\n' "$1"; WARN=$((WARN + 1)); }
fail() { printf '[FAIL] %s\n' "$1"; FAIL=$((FAIL + 1)); }

echo "=== Kirin 9000C Fedora Performance Tuning Self-Check ==="
echo "Kernel: $(uname -r)"

# 1. TuneD profile & CPU governors
if [ -f /etc/tuned/profiles/kirin9000c-performance/tuned.conf ]; then
    pass "Found /etc/tuned/profiles/kirin9000c-performance/tuned.conf"
else
    fail "Missing /etc/tuned/profiles/kirin9000c-performance/tuned.conf"
fi
if [ -f /etc/tuned/profiles/kirin9000c-balanced/tuned.conf ]; then
    pass "Found /etc/tuned/profiles/kirin9000c-balanced/tuned.conf"
else
    fail "Missing /etc/tuned/profiles/kirin9000c-balanced/tuned.conf"
fi

if command -v tuned-adm >/dev/null 2>&1; then
    ACTIVE="$(tuned-adm active 2>/dev/null | awk -F': ' '{print $2}' || true)"
    if [ "$ACTIVE" = "kirin9000c-balanced" ] || [ "$ACTIVE" = "kirin9000c-performance" ]; then
        pass "TuneD active profile: ${ACTIVE}"
    elif [ -n "$ACTIVE" ]; then
        warn "TuneD active profile is '${ACTIVE}' (expected kirin9000c-balanced or kirin9000c-performance)"
    else
        warn "Unable to query tuned-adm active (tuned.service may not be running)"
    fi
fi

if command -v systemctl >/dev/null 2>&1 && systemctl list-unit-files tuned-ppd.service >/dev/null 2>&1; then
    PPD_STATE="$(systemctl is-active tuned-ppd.service 2>/dev/null || true)"
    if [ "$PPD_STATE" = "active" ]; then
        pass "tuned-ppd.service is active"
    elif [ -n "$PPD_STATE" ]; then
        warn "tuned-ppd.service state is '${PPD_STATE}'"
    fi
fi

for p in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$p" ] || continue
    name="$(basename "$p")"
    gov="$(cat "$p/scaling_governor" 2>/dev/null || echo unknown)"
    cur="$(cat "$p/scaling_cur_freq" 2>/dev/null || echo 0)"
    max="$(cat "$p/scaling_max_freq" 2>/dev/null || echo 0)"
    if [ "$gov" = "performance" ]; then
        pass "CPU ${name}: governor=performance (${cur}/${max} kHz)"
    else
        warn "CPU ${name}: governor=${gov} (${cur}/${max} kHz; expected performance)"
    fi
done

# 2. ZRAM & Swap
if [ -f /etc/systemd/zram-generator.conf ]; then
    pass "Found /etc/systemd/zram-generator.conf"
else
    warn "Missing /etc/systemd/zram-generator.conf"
fi

if command -v zramctl >/dev/null 2>&1; then
    ZLINE="$(zramctl --noheadings --output NAME,ALGORITHM,DISKSIZE,DATA,COMPR 2>/dev/null | grep '/dev/zram0' || true)"
    if [ -n "$ZLINE" ]; then
        pass "Active zram0: ${ZLINE}"
    else
        warn "No active /dev/zram0 found (install zram-generator and reboot)"
    fi
fi

if command -v swapon >/dev/null 2>&1; then
    ZPRIO="$(swapon --noheadings --show=NAME,PRIO 2>/dev/null | awk '$1 == "/dev/zram0" {print $2}' || true)"
    if [ -n "$ZPRIO" ] && [ "$ZPRIO" -ge 100 ] 2>/dev/null; then
        pass "/dev/zram0 swap priority=${ZPRIO} (ahead of disk swap)"
    elif [ -n "$ZPRIO" ]; then
        warn "/dev/zram0 swap priority=${ZPRIO} (expected >= 100)"
    fi
fi

# 3. VM sysctl parameters
for kv in "vm.swappiness=100" "vm.page-cluster=0" "vm.watermark_boost_factor=0" "vm.watermark_scale_factor=125"; do
    key="${kv%%=*}"
    want="${kv#*=}"
    val="$(sysctl -n "$key" 2>/dev/null || echo unknown)"
    if [ "$val" = "$want" ]; then
        pass "${key}=${val}"
    else
        warn "${key}=${val} (recommended ${want})"
    fi
done

# 4. Dracut gzip config
if [ -f /etc/dracut.conf.d/10-kylin-kernel.conf ]; then
    pass "Found /etc/dracut.conf.d/10-kylin-kernel.conf (gzip initramfs)"
else
    warn "Missing /etc/dracut.conf.d/10-kylin-kernel.conf"
fi

echo "--- Summary: PASS=$PASS WARN=$WARN FAIL=$FAIL ---"
[ "$FAIL" -eq 0 ]
