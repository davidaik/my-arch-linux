#!/usr/bin/env bash
# control-center.sh — Phase 7: control center, menus, theming, OCR, recording
# and settings UI
#
# Decisions: D-07 (Quickshell UIs), D-08 (NetworkManager/BlueZ/PipeWire), D-18
# (wallpaper palette), D-20 (bar style), D-39 (bundled wallpapers), D-43
# (display persistence), D-75/DESIGN-16 (app appearance), D-78/D-81/DESIGN-17
# (settings + accessibility), D-125…D-135 (Phase 7 HOW decisions), D-187
# (application appearance parity: adw-gtk3, KDE platform theme, Kvantum,
# kitty/Konsole/Dolphin configs).
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash common/scripts/control-center.sh   (or: bash install.sh)
#
# Installs the Phase 7 packages from common/dependencies/control-center.txt,
# stows the quickshell, hypr, matugen and theme config packages, copies the
# bundled wallpapers into ~/.local/share/wallpapers, creates the runtime state
# defaults in ~/.config/quickshell-state, generates the first wallpaper-derived
# palette and applies the appearance (GTK/Qt/Hyprland accent). Idempotent:
# re-running is safe. System steps use sudo.
#
# Output is also saved to docs/reports/<date>-control-center.txt in the
# checkout, so the run can be committed and reviewed. NO_REPORT=1 skips this;
# REPORT_DIR overrides the directory.

set -euo pipefail

# --verbose (or VERBOSE=1): extra pacman diagnostics — D-137
for arg in "$@"; do
    if [[ "${arg}" == "--verbose" ]]; then
        export VERBOSE=1
    fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/control-center.txt"
STOW_DIR="${COMMON_DIR}/config"
QS_SRC="${STOW_DIR}/quickshell/.config/quickshell/shell"
WALLPAPER_ASSETS="${COMMON_DIR}/assets/wallpapers"
HYPR_SCRIPTS="${STOW_DIR}/hypr/.config/hypr/scripts"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE7_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-control-center.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 7 — control center, menus, theming, OCR, recording, settings\n'
            printf 'generated: %s\nscript: common/scripts/control-center.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE7_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
        } 2>&1 | tee "${report_file}"
        status=${PIPESTATUS[0]}
        set -e
        printf '\nReport saved: %s\n' "${report_file}"
        printf 'Commit it and share for review.\n'
        exit "${status}"
    fi
fi

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"
[[ -f "${QS_SRC}/ControlCenter.qml" && -f "${QS_SRC}/PanelHost.qml" \
    && -f "${QS_SRC}/SidebarRight.qml" && -f "${QS_SRC}/GlobalFocusGrab.qml" ]] ||
    die "missing Phase 7 shell QML in ${QS_SRC} — run this from a checkout of the repo"
[[ -f "${HYPR_SCRIPTS}/theme-apply.sh" ]] ||
    die "missing ${HYPR_SCRIPTS}/theme-apply.sh — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — system steps use sudo"
command -v pacman >/dev/null 2>&1 || die "pacman not found — not an Arch system?"
command -v sudo >/dev/null 2>&1 || die "sudo not found — run this as the sudo user"
command -v jq >/dev/null 2>&1 || die "jq not found — install it first (part of hyprland.txt)"

echo "Phase 7 — control center, menus, theming, OCR, recording and settings"
echo

# --- pacman diagnostics (D-137) ---------------------------------------------

# Prints what pacman depends on before running it, so a stall at
# "Synchronizing package databases..." names its cause instead of hanging
# silently: the database lock (and its holder), DNS, and a short reachability
# probe of the configured mirrors (DNS with a generous timeout because a dead
# first nameserver delays resolution past a short one, then the core.db URL
# over HTTP — D-138 — or a plain TCP connect when curl is missing). VERBOSE=1
# (or --verbose) also passes --debug to pacman. SKIP_PACMAN_PREFLIGHT=1 skips
# the mirror probe.
pacman_preflight() {
    local lock=/var/lib/pacman/db.lck
    local server host port url code probes=0 max_probes=5 reachable=0 resolvers
    local dns_timeout=10 http_timeout=8 arch
    local -a servers=()
    arch="$(uname -m)"

    echo "pacman preflight:"
    if [[ -e "${lock}" ]]; then
        echo "  database lock: ${lock} EXISTS"
        pgrep -a pacman || echo "  no pacman process is running"
        sudo -n fuser -v "${lock}" 2>&1 | sed 's/^/  /' || true
        die "pacman database is locked (${lock}) — if no pacman is running, the lock is stale: sudo rm ${lock}"
    fi
    echo "  database lock: none"

    resolvers="$(awk '$1 == "nameserver" { print $2 }' /etc/resolv.conf 2>/dev/null | paste -sd ' ' - || true)"
    echo "  nameservers: ${resolvers:-none in /etc/resolv.conf}"

    mapfile -t servers < <(
        grep -hE '^[[:space:]]*Server[[:space:]]*=' \
            /etc/pacman.conf /etc/pacman.d/*.conf /etc/pacman.d/mirrorlist 2>/dev/null |
            sed -E 's/^[[:space:]]*Server[[:space:]]*=[[:space:]]*//' |
            awk '!seen[$0]++'
    )
    if (( ${#servers[@]} == 0 )); then
        echo "  mirrors: none found (no Server lines in /etc/pacman.conf or /etc/pacman.d/mirrorlist)"
        return 0
    fi
    echo "  mirrors: ${#servers[@]} configured (probing the first ${max_probes})"
    if (( ${#servers[@]} > 30 )); then
        echo "  note: ${#servers[@]} mirrors make pacman try them one by one; a short mirrorlist (reflector) fails fast"
    fi

    for server in "${servers[@]}"; do
        if (( probes >= max_probes )); then
            break
        fi
        probes=$(( probes + 1 ))
        host="${server#*://}"
        host="${host%%/*}"
        port=443
        if [[ "${server}" == http://* ]]; then
            port=80
        fi
        if [[ "${host}" == *:* ]]; then
            port="${host##*:}"
            host="${host%:*}"
        fi
        echo "    ${server}"

        dns_rc=0
        timeout "${dns_timeout}" getent ahosts "${host}" >/dev/null 2>&1 || dns_rc=$?
        if (( dns_rc == 0 )); then
            echo "      DNS ${host}: ok"
        elif (( dns_rc == 124 )); then
            echo "      DNS ${host}: TIMED OUT after ${dns_timeout}s (slow or unresponsive nameserver in /etc/resolv.conf)"
            continue
        else
            echo "      DNS ${host}: FAILED (no address — NXDOMAIN or resolver error)"
            continue
        fi

        if command -v curl >/dev/null 2>&1; then
            # The real database path: Server lines end in $repo/os/$arch
            url="${server//\$repo/core}"
            url="${url//\$arch/${arch}}"
            url="${url%/}/core.db"
            code="$(curl -s -o /dev/null -w '%{http_code}' --max-time "${http_timeout}" \
                --range 0-0 "${url}" 2>/dev/null || true)"
            if [[ "${code}" == "200" || "${code}" == "206" ]]; then
                echo "      HTTP ${url}: ${code} ok"
                reachable=$(( reachable + 1 ))
            elif [[ -z "${code}" || "${code}" == "000" ]]; then
                echo "      HTTP ${url}: FAILED (no response within ${http_timeout}s)"
            else
                echo "      HTTP ${url}: FAILED (status ${code})"
            fi
        elif timeout 5 bash -c "exec 3<>/dev/tcp/${host}/${port}" 2>/dev/null; then
            echo "      TCP ${host}:${port}: ok (curl not installed — HTTP not checked)"
            reachable=$(( reachable + 1 ))
        else
            echo "      TCP ${host}:${port}: FAILED (timeout or refused)"
        fi
    done

    if (( reachable == 0 )); then
        die "no probed mirror is reachable (see DNS/HTTP results above) — check the network and DNS (/etc/resolv.conf), re-rank mirrors with reflector, then re-run (SKIP_PACMAN_PREFLIGHT=1 skips this probe)"
    fi
}

if [[ -z "${SKIP_PACMAN_PREFLIGHT:-}" ]]; then
    pacman_preflight
    echo
fi

# --- Packages (D-125) -------------------------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

(( ${#packages[@]} > 0 )) || die "no packages listed in ${DEPS}"

echo "Installing Phase 7 packages from common/dependencies/control-center.txt (${#packages[@]}):"
printf '  %s\n' "${packages[@]}"
echo

pacman_args=(-Syu --needed "${packages[@]}")
if [[ -n "${VERBOSE:-}" ]]; then
    pacman_args+=(--debug)
fi
echo "Running: sudo pacman ${pacman_args[*]}"
echo
sudo pacman "${pacman_args[@]}"

# --- AUR packages (D-227) ----------------------------------------------------
# cloudflare-warp-bin (warp-cli for the Cloudflare WARP quick toggle) is an
# AUR package: installed with yay, bootstrapped first on the installed system
# by yay.sh (D-177).
AUR_DEPS="${COMMON_DIR}/dependencies/control-center-aur.txt"
if [[ -f "${AUR_DEPS}" ]]; then
    aur_packages=()
    while IFS= read -r line; do
        line="${line%%#*}"
        read -r pkg _ <<<"${line}" || true
        [[ -n "${pkg}" ]] && aur_packages+=("${pkg}")
    done <"${AUR_DEPS}"
    if (( ${#aur_packages[@]} > 0 )); then
        command -v yay >/dev/null 2>&1 ||
            die "yay is required for ${aur_packages[*]} (AUR) — run: bash common/scripts/yay.sh"
        echo
        echo "Installing AUR packages from common/dependencies/control-center-aur.txt (${#aur_packages[@]}):"
        printf '  %s\\n' "${aur_packages[@]}"
        yay -S --needed --noconfirm "${aur_packages[@]}"
    fi
fi

# --- Cloudflare WARP daemon (D-233) ------------------------------------------
# cloudflare-warp-bin ships warp-svc.service, disabled (and not running) after
# install. The quick toggle drives `warp-cli status/connect`, which only work
# while that daemon runs — without it warp-cli fails with "Unable to connect
# to the CloudflareWARP daemon" and the toggle used to stay greyed out and
# unclickable (D-233). Enable it for boot and start it now.
if command -v warp-cli >/dev/null 2>&1; then
    echo
    echo "Enabling the Cloudflare WARP daemon (warp-svc.service):"
    sudo systemctl enable --now warp-svc.service
    if systemctl is-active --quiet warp-svc.service; then
        echo "  warp-svc.service: active ($(systemctl is-enabled warp-svc.service 2>/dev/null || echo '?'))"
    else
        echo "  warp-svc.service: NOT active — check: systemctl status warp-svc.service"
    fi
else
    echo
    echo "  warp-cli: not installed — skipping warp-svc.service (cloudflare-warp-bin, control-center-aur.txt)"
fi

# --- ydotool daemon (D-227, D-228, D-229) ------------------------------------
# The on-screen keyboard sends keys with `ydotool key`; the ydotoold user
# daemon needs write access to /dev/uinput. ydotoold opens /dev/uinput as the
# logged-in user, so the user must be in the `input` group and the package's
# udev rule (80-uinput.rules: KERNEL=="uinput", GROUP="input", MODE="0660")
# must have been applied to the device node — installed after boot the node
# stays root:root 0600 and ydotoold crashes in a restart loop (D-229).
# dots-hyprland does the same: adds the user to `input` and enables the user
# service. The socket is $XDG_RUNTIME_DIR/.ydotool_socket for both the daemon
# and the client (do not pin YDOTOOL_SOCKET — ydotoold ignores it, D-229).
if command -v ydotool >/dev/null 2>&1; then
    # 1. User in the input group (same convention as greeter.sh for video).
    if id -nG "${USER}" | tr ' ' '\n' | grep -qx input; then
        echo "  user ${USER}: already in the input group (uinput access)"
    else
        echo "  adding ${USER} to the input group (uinput access for ydotoold)"
        sudo usermod -aG input "${USER}"
        echo "  NOTE: log out and back in (or reboot) so the new group reaches"
        echo "        the session — ydotoold cannot open /dev/uinput until then"
    fi

    # 2. Apply the uinput udev rule now when the package was installed after
    #    boot (otherwise the node stays root:root 0600 — D-229).
    if [[ -e /dev/uinput ]]; then
        node_group="$(stat -c '%G' /dev/uinput 2>/dev/null || echo '?')"
        node_mode="$(stat -c '%a' /dev/uinput 2>/dev/null || echo '?')"
        if [[ "${node_group}" != "input" || "${node_mode}" != "660" ]]; then
            if [[ -f /usr/lib/udev/rules.d/80-uinput.rules ]]; then
                sudo udevadm control --reload-rules 2>/dev/null || true
                sudo udevadm trigger --sysname-match=uinput 2>/dev/null || true
            fi
            node_group="$(stat -c '%G' /dev/uinput 2>/dev/null || echo '?')"
            node_mode="$(stat -c '%a' /dev/uinput 2>/dev/null || echo '?')"
            if [[ "${node_group}" != "input" || "${node_mode}" != "660" ]]; then
                # udev did not process the existing node — fix it directly
                # and make sure /dev/uinput is created with the rule at boot.
                sudo chgrp input /dev/uinput 2>/dev/null || true
                sudo chmod 0660 /dev/uinput 2>/dev/null || true
            fi
        fi
        echo "  /dev/uinput: $(stat -c '%U:%G %a' /dev/uinput 2>/dev/null || echo 'missing')"
    else
        echo "  /dev/uinput: missing — the uinput kernel module is not loaded"
    fi

    # 3. The user unit (Arch ships /usr/lib/systemd/user/ydotool.service; some
    #    releases ship only the system unit — dots symlinks it).
    if [[ ! -e /usr/lib/systemd/user/ydotool.service ]] \
        && [[ -f /usr/lib/systemd/system/ydotool.service ]]; then
        sudo ln -sf /usr/lib/systemd/system/ydotool.service \
            /usr/lib/systemd/user/ydotool.service || true
        systemctl --user daemon-reload 2>/dev/null || true
    fi
    # A failed start loop leaves the unit in start-limit-hit — clear it.
    systemctl --user reset-failed ydotool.service 2>/dev/null || true
    if [[ -e /usr/lib/systemd/user/ydotool.service ]]; then
        systemctl --user enable --now ydotool.service 2>/dev/null || true
    fi
    if systemctl --user is-active --quiet ydotool.service 2>/dev/null; then
        echo "  ydotool.service: active (user)"
    else
        # A systemd --user manager started before the input group was added
        # keeps the old supplementary groups (D-230): the service then still
        # gets 'failed to open uinput device: Permission denied' even after a
        # re-login while that manager survives. Tell the user how to restart
        # it.
        manager_pid="$(systemctl --user show --property=MainPID --value 2>/dev/null || echo '')"
        input_gid="$(getent group input 2>/dev/null | cut -d: -f3 || echo '')"
        if [[ -n "${manager_pid}" && -r "/proc/${manager_pid}/status" \
            && -n "${input_gid}" ]]; then
            if ! awk -v gid="${input_gid}" '/^Groups:/ { for (i = 2; i <= NF; i++) if ($i == gid) found = 1 } END { exit !found }' \
                "/proc/${manager_pid}/status"; then
                echo "  ydotool.service: not active — the running systemd --user manager"
                echo "    (PID ${manager_pid}) predates the input-group change and still lacks"
                echo "    the group (ydotoold gets 'Permission denied' on /dev/uinput)."
                echo "    Restart the user manager: log out completely, or run:"
                echo "      systemctl --user exit   # then log in again (or reboot)"
                echo "    or terminate the whole user session: loginctl terminate-user ${USER}"
            fi
        fi
        if ! systemctl --user is-active --quiet ydotool.service 2>/dev/null; then
            echo "  ydotool.service: not active yet — check:"
            echo "    systemctl --user status ydotool.service"
        fi
    fi
else
    echo "  ydotool: not installed — the on-screen keyboard cannot type (control-center.txt)"
fi

# --- Stow packages (D-13, D-125, D-131) -------------------------------------

command -v stow >/dev/null 2>&1 || die "stow is missing — install it (part of hyprland.txt)"

echo
echo "Linking stow packages 'quickshell', 'hypr', 'matugen', 'theme' and 'foot' into ${HOME}:"
mkdir -p "${HOME}/.config"
stow --restow --target="${HOME}" --dir="${STOW_DIR}" quickshell hypr matugen foot
# D-184: theme uses --no-folding so ~/.config/gtk-3.0/gtk.css and gtk-4.0/gtk.css
# can be generated next to the stowed settings.ini files (the repo checkout
# stays clean — generated files are copied in by theme-apply.sh).
stow --restow --no-folding --target="${HOME}" --dir="${STOW_DIR}" theme
# D-131: the Qt 5/6 appearance configs are generated live by theme-apply.sh
# and no longer stowed — remove an old stow symlink before the script writes
# the generated file.
for qtcfg in "${HOME}/.config/qt5ct/qt5ct.conf" "${HOME}/.config/qt6ct/qt6ct.conf"; do
    [[ -L "${qtcfg}" ]] && rm -f "${qtcfg}"
done
# D-201: hyprpaper was replaced by the shell's Background layer — remove the
# old stow symlink and generated state config if present.
[[ -L "${HOME}/.config/hypr/hyprpaper.conf" ]] && rm -f "${HOME}/.config/hypr/hyprpaper.conf"
rm -f "${HOME}/.config/quickshell-state/hyprpaper.conf"
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/ControlCenter.qml" "$(readlink -f "${HOME}/.config/quickshell/shell/ControlCenter.qml")"
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/PanelHost.qml" "$(readlink -f "${HOME}/.config/quickshell/shell/PanelHost.qml")"
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/SidebarRight.qml" "$(readlink -f "${HOME}/.config/quickshell/shell/SidebarRight.qml")"
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/GlobalFocusGrab.qml" "$(readlink -f "${HOME}/.config/quickshell/shell/GlobalFocusGrab.qml")"
printf '  %s -> %s\n' "${HOME}/.config/matugen/config.toml" "$(readlink -f "${HOME}/.config/matugen/config.toml")"
printf '  %s -> %s\n' "${HOME}/.config/hypr/scripts/theme-apply.sh" "$(readlink -f "${HOME}/.config/hypr/scripts/theme-apply.sh")"

# --- Bundled wallpapers (D-39, THEME-1/4) -----------------------------------

WALLPAPER_DIR="${HOME}/.local/share/wallpapers"
echo
echo "Installing the bundled wallpapers into ${WALLPAPER_DIR}:"
mkdir -p "${WALLPAPER_DIR}"
shopt -s nullglob
wallpaper_files=("${WALLPAPER_ASSETS}"/*.png)
shopt -u nullglob
(( ${#wallpaper_files[@]} > 0 )) || die "no bundled wallpapers in ${WALLPAPER_ASSETS}"
for src in "${wallpaper_files[@]}"; do
    dst="${WALLPAPER_DIR}/$(basename "${src}")"
    if [[ -f "${dst}" ]] && cmp -s "${src}" "${dst}"; then
        echo "  $(basename "${src}"): up to date"
    else
        install -m 0644 "${src}" "${dst}"
        echo "  $(basename "${src}"): installed"
    fi
done

# --- Runtime state defaults (D-112, D-134) ----------------------------------

STATE_DIR="${HOME}/.config/quickshell-state"
echo
echo "Creating runtime state defaults in ${STATE_DIR}:"
mkdir -p "${STATE_DIR}"
# shell.sh wrote dnd/theme; keep them if present (Phase 6 state).
[[ -f "${STATE_DIR}/dnd" ]] || printf 'off\n' >"${STATE_DIR}/dnd"
[[ -f "${STATE_DIR}/theme" ]] || printf 'dark\n' >"${STATE_DIR}/theme"
if [[ ! -f "${STATE_DIR}/shell.json" ]]; then
    printf '{\n  "barStyle": "floating"\n}\n' >"${STATE_DIR}/shell.json"
fi
if [[ ! -f "${STATE_DIR}/settings.json" ]]; then
    jq -n --arg dir "${WALLPAPER_DIR}" '{
        transparency: true,
        blur: true,
        reduceMotion: false,
        highContrast: false,
        fontScale: 1.0,
        cursorSize: 24,
        clock24: true,
        timeFormat: "hh:mm",
        secondPrecision: false,
        audioProtection: false,
        audioProtectionMaxIncrease: 10,
        audioProtectionMaxAllowed: 99,
        batteryFullThreshold: 101,
        batteryAutomaticSuspend: true,
        batterySuspendThreshold: 3,
        batterySounds: false,
        uiLanguage: "auto",
        topLeftIcon: "distro",
        barAutoHide: false,
        barBorderless: false,
        barUnreadCount: false,
        barTooltipsClickToShow: false,
        trayMonochromeIcons: true,
        trayInvertPinnedItems: true,
        trayPinnedItems: ["Fcitx"],
        barUtilShowScreenSnip: true,
        barUtilShowColorPicker: false,
        barUtilShowMicToggle: false,
        barUtilShowDarkModeToggle: true,
        barUtilShowPerformanceProfileToggle: false,
        barUtilShowScreenRecord: false,
        workspaceShown: 10,
        workspaceShowAppIcons: true,
        workspaceMonochromeIcons: true,
        workspaceAlwaysShowNumbers: false,
        workspaceShowNumberDelay: 300,
        bgParallaxVertical: false,
        bgParallaxAutoVertical: false,
        bgParallaxEnableWorkspace: false,
        bgParallaxEnableSidebar: false,
        bgParallaxWorkspaceZoom: 1.07,
        bgParallaxWidgetsFactor: 1.2,
        bgClockEnable: true,
        bgClockShowOnlyWhenLocked: false,
        bgClockPlacementStrategy: "leastBusy",
        bgClockX: 100,
        bgClockY: 100,
        bgClockStyle: "cookie",
        bgClockStyleLocked: "cookie",
        bgCookieAiStyling: false,
        bgCookieSides: 14,
        bgCookieDialNumberStyle: "full",
        bgCookieHourHandStyle: "fill",
        bgCookieMinuteHandStyle: "medium",
        bgCookieSecondHandStyle: "dot",
        bgCookieDateStyle: "bubble",
        bgCookieTimeIndicators: true,
        bgCookieHourMarks: false,
        bgCookieDateInClock: true,
        bgCookieConstantlyRotate: false,
        bgCookieUseSineCookie: false,
        bgDigitalAdaptiveAlignment: true,
        bgDigitalShowDate: true,
        bgDigitalAnimateChange: true,
        bgDigitalVertical: false,
        bgDigitalFontFamily: "Google Sans Flex",
        bgDigitalFontWeight: 350,
        bgDigitalFontSize: 90,
        bgDigitalFontWidth: 100,
        bgDigitalFontRoundness: 0,
        bgClockQuoteEnable: false,
        bgClockQuoteText: "",
        bgWeatherEnable: false,
        bgWeatherPlacementStrategy: "free",
        bgWeatherX: 400,
        bgWeatherY: 100,
        weatherEnableGPS: true,
        weatherCity: "",
        weatherUseUSCS: false,
        weatherFetchInterval: 10,
        wallpaperDir: $dir,
        wallpaper: "",
        ocrTargetLang: "en",
        paletteScheme: "auto",
        paletteAccent: "",
        enableAppsAndShell: true,
        enableQtApps: true,
        enableTerminal: true,
        terminalForceDark: false,
        terminalHarmony: 0.6,
        terminalHarmonizeThreshold: 100,
        terminalFgBoost: 0.35,
        batteryLowThreshold: 15,
        batteryCriticalThreshold: 7,
        touchpadTapToClick: true,
        touchpadNaturalScroll: true,
        sensitivity: 0,
        repeatRate: 40,
        repeatDelay: 300,
        pinnedApps: ["foot", "google-chrome", "org.kde.dolphin"]
    }' >"${STATE_DIR}/settings.json"
fi
if [[ ! -f "${STATE_DIR}/monitors.json" ]]; then
    printf '{\n  "outputs": {}\n}\n' >"${STATE_DIR}/monitors.json"
fi
printf '{"recording": false}\n' >"${STATE_DIR}/recording.json"
ls -l "${STATE_DIR}" | sed 's/^/  /'

# --- First palette + appearance (THEME-2, DESIGN-16, D-131) -----------------

echo
echo "Generating the wallpaper-derived palette and applying the appearance:"
current_wallpaper="$(jq -r '.wallpaper // empty' "${STATE_DIR}/settings.json")"
if [[ -z "${current_wallpaper}" || ! -f "${current_wallpaper}" ]]; then
    current_wallpaper="${WALLPAPER_DIR}/aurora.png"
    [[ -f "${current_wallpaper}" ]] || current_wallpaper="${wallpaper_files[0]}"
fi
bash "${HYPR_SCRIPTS}/theme-apply.sh" "${current_wallpaper}"
echo "  wallpaper:  $(jq -r '.wallpaper // empty' "${STATE_DIR}/settings.json")"
if [[ -f "${HOME}/.cache/quickshell/palette-dark.json" ]]; then
    echo "  palette:    ~/.cache/quickshell/palette-{dark,light}.json generated by matugen"
fi
echo "  qt6ct:      $(grep '^color_scheme=' "${HOME}/.config/qt6ct/qt6ct.conf" 2>/dev/null || echo 'not generated')"
echo "  kdeglobals: $(grep '^widgetStyle=' "${HOME}/.config/kdeglobals" 2>/dev/null || echo 'not generated')"
echo "  gtk scheme: $(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || echo 'unavailable')"
echo "  gtk theme:  $(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null || echo 'unavailable')"
echo "  kitty:      $([[ -f "${HOME}/.config/kitty/kitty-theme.conf" ]] && echo 'theme generated' || echo 'not generated')"
echo "  konsole:    $([[ -f "${HOME}/.local/share/konsole/MaterialYou.colorscheme" ]] && echo 'MaterialYou scheme generated' || echo 'not generated')"

# --- Next steps -------------------------------------------------------------

echo
echo "Control center, menus and settings installed."
echo
echo "Log out and back in (or reload Hyprland) so the new keybinds, hyprpaper"
echo "and session-apply.sh start:"
echo "  hyprctl dispatch 'hl.dsp.exit()'   # logout to the greeter, then log in again"
echo "  # or in the running session (reload config, start hyprpaper, apply state):"
echo "  hyprctl reload; hyprpaper >/dev/null 2>&1 &"
echo "  bash ~/.config/hypr/scripts/session-apply.sh"
echo
echo "Then verify (from foot, Super+Return):"
echo "  cd $(printf '%q' "${REPO_ROOT}")"
echo "  bash common/scripts/verify-control-center.sh   # automated checks (incl. live session checks)"
echo "  bash common/scripts/control-center-checks.sh   # interactive checks (CC, WIFI, DISP, AUDIO, BT, THEME, OCR, REC, SETTINGS)"
echo
echo "New keybinds:"
echo "  Super+Comma settings · Super+Shift+W wallpaper selector · Ctrl+Super+Shift+D dark/light"
echo "  Super+Shift+X OCR · Super+Shift+T translate region · Super+Shift+R screen recording"
