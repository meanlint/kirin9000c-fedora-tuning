#!/usr/bin/env bash
# Read-only verification script for kirin9000c-fedora-tuning.
# MIT License — kirin9000c-fedora-tuning
set -u

PASS=0
WARN=0
FAIL=0

pass() { printf '[PASS] %s\n' "$1"; PASS=$((PASS + 1)); }
warn() { printf '[WARN] %s\n' "$1"; WARN=$((WARN + 1)); }
fail() { printf '[FAIL] %s\n' "$1"; FAIL=$((FAIL + 1)); }

echo "=== Kirin 9000C Fedora TuneD Self-Check ==="
echo "Kernel: $(uname -r)"

# 1. TuneD profiles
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

# 2. Active TuneD profile & tuned-ppd service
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

# 3. CPUFreq governors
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

echo "--- Summary: PASS=$PASS WARN=$WARN FAIL=$FAIL ---"
[ "$FAIL" -eq 0 ]
