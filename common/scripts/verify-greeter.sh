#!/usr/bin/env bash
# verify-greeter.sh — check Phase 5 (Greeter and login)
#
# Decisions: D-04 (greetd + Quickshell greeter), D-24/D-171/D-185 (fonts), D-41
# (power confirmation), D-50 (no OSK), D-74/D-88 (gnome-keyring PAM unlock),
# D-103…D-108
# (Phase 5 HOW decisions).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash verify.sh                                 # entry point — Phases 1–5
#   bash common/scripts/verify-greeter.sh          # this script directly
#   # inside the Hyprland session started through the greeter (foot): the live
#   # LOGIN checks run too
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero if
# any fail. Checks the greeter packages, fonts, the deployed greeter config
# (identical to the repo copy, world-readable), /etc/greetd/config.toml, the
# PAM stacks, the polkit rule, the greeter user, greetd.service enabled and
# graphical.target default, and static properties of the greeter QML. Inside a
# session started through the greeter it also checks greetd active, the logind
# session type wayland, journal errors and the unlocked login keyring.
# Lists the interactive checks that remain (greeter-checks.sh).
#
# Output is also saved to docs/reports/<date>-verify-greeter.txt in the
# checkout, so the run can be committed and reviewed. NO_REPORT=1 skips this;
# REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/greeter.txt"
GREETER_SRC="${COMMON_DIR}/config/quickshell/.config/quickshell/greeter"
GREETER_DST="/etc/xdg/quickshell/greeter"
# The shared design-token module lives inside each Quickshell config root: the
# shell's copy is in the repo at .../quickshell/shell/shared and greeter.sh
# deploys it into the greeter's root (Quickshell blackholes QML imports that
# leave the config directory — D-121).
SHARED_SRC="${COMMON_DIR}/config/quickshell/.config/quickshell/shell/shared"
SHARED_DST="${GREETER_DST}/shared"
GREETD_CONFIG="/etc/greetd/config.toml"
PAM_FILE="/etc/pam.d/greetd"
PAM_GREETER_FILE="/etc/pam.d/greetd-greeter"
POLKIT_RULE="/etc/polkit-1/rules.d/49-greeter-power.rules"
FONT_DIR="/usr/local/share/fonts/greeter"
FONT_ASSETS="${COMMON_DIR}/assets/fonts"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — the session checks need your runtime directory"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"
[[ -d "${GREETER_SRC}" ]] ||
    die "missing greeter QML in ${GREETER_SRC} — run this from a checkout of the repo"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE5_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-greeter.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 5 — verify greeter and login\n'
            printf 'generated: %s\nscript: common/scripts/verify-greeter.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE5_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
        } 2>&1 | tee "${report_file}"
        status=${PIPESTATUS[0]}
        set -e
        printf '\nReport saved: %s\n' "${report_file}"
        printf 'Commit it and share for review.\n'
        exit "${status}"
    fi
fi

# --- Result helpers ---------------------------------------------------------

pass=0
fail=0

ok() {
    printf '  [PASS] %s\n' "$*"
    pass=$((pass + 1))
}

bad() {
    printf '  [FAIL] %s\n' "$*"
    fail=$((fail + 1))
}

note() {
    printf '  [NOTE] %s\n' "$*"
}

check() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        ok "${desc}"
    else
        bad "${desc}"
    fi
}

printf 'Verifying Phase 5 — Greeter and login\n'
echo

# --- Packages (D-103) -------------------------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

echo "Packages:"
if ! command -v pacman >/dev/null 2>&1; then
    bad "pacman available (not an Arch system?)"
else
    missing_pkgs="$(pacman -T "${packages[@]}" 2>/dev/null || true)"
    if [[ -z "${missing_pkgs}" ]]; then
        ok "greeter packages installed (${#packages[@]} from greeter.txt)"
    else
        bad "greeter packages installed (missing: ${missing_pkgs})"
    fi
fi

echo
echo "Tools and PAM module:"
for tool in greetd cage quickshell qs fc-list fc-cache; do
    check "tool available: ${tool}" command -v "${tool}"
done
check "pam_gnome_keyring module present: /usr/lib/security/pam_gnome_keyring.so" \
    test -f /usr/lib/security/pam_gnome_keyring.so

# --- Fonts (D-24, D-106, D-171, D-185) ---------------------------------------

echo
echo "Fonts (D-24/D-171/D-185, bundled in common/assets/fonts/):"
for entry in \
    "GoogleSansFlex|GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf" \
    "ReadexPro|ReadexPro[HEXP,wght].ttf" \
    "SpaceGrotesk|SpaceGrotesk[wght].ttf" \
    "Rubik|Rubik[wght].ttf" \
    "Rubik|Rubik-Italic[wght].ttf"; do
    family_dir="${entry%%|*}"
    font_file="${entry#*|}"
    asset="${FONT_ASSETS}/${family_dir}/${font_file}"
    if [[ -f "${asset}" ]]; then
        ok "repo font asset present: common/assets/fonts/${family_dir}/${font_file}"
    else
        bad "repo font asset present: common/assets/fonts/${family_dir}/${font_file}"
    fi
    if [[ -f "${asset}" && -f "${FONT_DIR}/${font_file}" ]] && cmp -s "${asset}" "${FONT_DIR}/${font_file}"; then
        ok "installed font matches the repo asset: ${font_file}"
    else
        bad "installed font matches the repo asset: ${font_file} (run: bash common/scripts/greeter.sh)"
    fi
    if [[ -f "${FONT_ASSETS}/${family_dir}/OFL.txt" && -f "${FONT_DIR}/OFL-${family_dir}.txt" ]]; then
        ok "OFL license installed next to ${font_file}: ${FONT_DIR}/OFL-${family_dir}.txt"
    else
        bad "OFL license installed next to ${font_file}: ${FONT_DIR}/OFL-${family_dir}.txt (run: bash common/scripts/greeter.sh)"
    fi
done
# Twemoji colour emoji fallback (D-185): font, both licenses, upstream
# fontconfig snippet and the resulting `emoji` family resolution.
if [[ -f "${FONT_ASSETS}/Twemoji/Twemoji-17.0.2.ttf" ]]; then
    ok "repo font asset present: common/assets/fonts/Twemoji/Twemoji-17.0.2.ttf"
else
    bad "repo font asset present: common/assets/fonts/Twemoji/Twemoji-17.0.2.ttf"
fi
if [[ -f "${FONT_ASSETS}/Twemoji/Twemoji-17.0.2.ttf" && -f "${FONT_DIR}/Twemoji-17.0.2.ttf" ]] &&
    cmp -s "${FONT_ASSETS}/Twemoji/Twemoji-17.0.2.ttf" "${FONT_DIR}/Twemoji-17.0.2.ttf"; then
    ok "installed font matches the repo asset: Twemoji-17.0.2.ttf"
else
    bad "installed font matches the repo asset: Twemoji-17.0.2.ttf (run: bash common/scripts/greeter.sh)"
fi
for lic in "LICENSE-GRAPHICS.txt:LICENSE-Twemoji-GRAPHICS.txt" \
    "LICENSE-BUILD.txt:LICENSE-Twemoji-BUILD.txt"; do
    lic_src="${lic%%:*}"
    lic_dst="${lic#*:}"
    if [[ -f "${FONT_ASSETS}/Twemoji/${lic_src}" && -f "${FONT_DIR}/${lic_dst}" ]]; then
        ok "Twemoji license installed next to Twemoji-17.0.2.ttf: ${FONT_DIR}/${lic_dst}"
    else
        bad "Twemoji license installed next to Twemoji-17.0.2.ttf: ${FONT_DIR}/${lic_dst} (run: bash common/scripts/greeter.sh)"
    fi
done
if [[ -f "${FONT_ASSETS}/Twemoji/75-twemoji.conf" && -f /etc/fonts/conf.d/75-twemoji.conf ]] &&
    cmp -s "${FONT_ASSETS}/Twemoji/75-twemoji.conf" /etc/fonts/conf.d/75-twemoji.conf; then
    ok "Twemoji fontconfig fallback installed: /etc/fonts/conf.d/75-twemoji.conf"
else
    bad "Twemoji fontconfig fallback installed: /etc/fonts/conf.d/75-twemoji.conf (run: bash common/scripts/greeter.sh)"
fi
font_families="$(fc-list : family 2>/dev/null || true)"
for family in "Google Sans Flex" "Readex Pro" "Space Grotesk" "Rubik" "Twemoji" "Material Symbols Rounded" "JetBrainsMono Nerd Font"; do
    if grep -qi -- "${family}" <<<"${font_families}"; then
        ok "fontconfig lists ${family}"
    else
        bad "fontconfig lists ${family} (run: bash common/scripts/greeter.sh)"
    fi
done
emoji_match="$(fc-match -f '%{family}' emoji 2>/dev/null || true)"
if grep -qi 'Twemoji' <<<"${emoji_match}"; then
    ok "emoji fallback resolves to Twemoji (fc-match emoji: ${emoji_match})"
else
    bad "emoji fallback resolves to Twemoji (fc-match emoji: ${emoji_match:-none}) (run: bash common/scripts/greeter.sh)"
fi

# --- Deployed greeter configuration (LOGIN-1, D-104) ------------------------

echo
echo "Greeter configuration (${GREETER_DST}):"
if [[ -d "${GREETER_DST}" ]]; then
    ok "greeter configuration directory exists"
else
    bad "greeter configuration directory exists (run: bash common/scripts/greeter.sh)"
fi
for qml_file in shell.qml GreeterButton.qml Icon.qml; do
    check "deployed file: ${qml_file}" test -f "${GREETER_DST}/${qml_file}"
done
check "deployed shared token module: shared/Tokens.js" test -f "${SHARED_DST}/Tokens.js"
check "shared token module sits inside the greeter config root (D-121)" \
    test -d "${SHARED_DST}"
if [[ -d "${GREETER_DST}" ]] && diff -rq --exclude=shared "${GREETER_SRC}" "${GREETER_DST}" >/dev/null 2>&1; then
    ok "deployed greeter configuration matches the repo copy (common/config/quickshell/.../greeter)"
else
    bad "deployed greeter configuration matches the repo copy (run: bash common/scripts/greeter.sh)"
fi
if [[ -d "${SHARED_DST}" ]] && diff -rq "${SHARED_SRC}" "${SHARED_DST}" >/dev/null 2>&1; then
    ok "deployed shared token module matches the repo copy (common/config/quickshell/.../shell/shared)"
else
    bad "deployed shared token module matches the repo copy (run: bash common/scripts/greeter.sh)"
fi
if [[ -d /etc/xdg/quickshell/shared ]]; then
    bad "no stale shared directory at /etc/xdg/quickshell/shared (D-121 — run: bash common/scripts/greeter.sh)"
else
    ok "no stale shared directory at /etc/xdg/quickshell/shared (D-121)"
fi
if [[ -d "${GREETER_DST}" && -d "${SHARED_DST}" ]]; then
    if [[ -z "$(find "${GREETER_DST}" "${SHARED_DST}" -type f ! -perm -004 2>/dev/null)" &&
        -z "$(find "${GREETER_DST}" "${SHARED_DST}" -type d ! -perm -005 2>/dev/null)" ]]; then
        ok "greeter configuration is world-readable (the greeter user can read it)"
    else
        bad "greeter configuration is world-readable for the greeter user"
    fi
    owner="$(stat -c '%U:%G' "${GREETER_DST}" 2>/dev/null || echo '?')"
    if [[ "${owner}" == "root:root" ]]; then
        ok "greeter configuration owned by root:root"
    else
        bad "greeter configuration owned by root:root (got ${owner})"
    fi
    shared_owner="$(stat -c '%U:%G' "${SHARED_DST}" 2>/dev/null || echo '?')"
    if [[ "${shared_owner}" == "root:root" ]]; then
        ok "shared token module owned by root:root"
    else
        bad "shared token module owned by root:root (got ${shared_owner})"
    fi
fi

# --- greetd configuration (LOGIN-1, LOGIN-9, D-104) -------------------------

echo
echo "greetd configuration (${GREETD_CONFIG}):"
if [[ -f "${GREETD_CONFIG}" ]]; then
    ok "${GREETD_CONFIG} exists"
    grep -Eq '^[[:space:]]*vt[[:space:]]*=[[:space:]]*1[[:space:]]*$' "${GREETD_CONFIG}" &&
        ok "greeter runs on vt 1" || bad "greeter runs on vt 1"
    grep -Eq '^[[:space:]]*user[[:space:]]*=[[:space:]]*"greeter"' "${GREETD_CONFIG}" &&
        ok "greeter runs as user greeter" || bad "greeter runs as user greeter"
    grep -Eq 'cage -s -- quickshell -c greeter' "${GREETD_CONFIG}" &&
        ok "greeter command is cage -s -- quickshell -c greeter (kiosk compositor + Quickshell, VT switching kept)" ||
        bad "greeter command is cage -s -- quickshell -c greeter"
    grep -Eq 'QT_QPA_PLATFORM=wayland' "${GREETD_CONFIG}" &&
        ok "Quickshell runs on the Wayland platform" || bad "Quickshell runs on the Wayland platform"
    if grep -Eq '^[[:space:]]*\[initial_session\]' "${GREETD_CONFIG}"; then
        bad "no auto-login: [initial_session] must not be set (D-04, LOGIN-9)"
    else
        ok "no auto-login ([initial_session] absent — D-04, LOGIN-9)"
    fi
else
    bad "${GREETD_CONFIG} exists (run: bash common/scripts/greeter.sh)"
fi

# --- Service, default target and greeter user (LOGIN-1, LOGIN-10, D-107) ----

echo
echo "Login service, default target and greeter user:"
if systemctl is-enabled --quiet greetd.service 2>/dev/null; then
    ok "greetd.service enabled at boot"
else
    bad "greetd.service enabled at boot (run: bash common/scripts/greeter.sh)"
fi
if [[ -L /etc/systemd/system/display-manager.service ]] &&
    [[ "$(basename "$(readlink /etc/systemd/system/display-manager.service)")" == "greetd.service" ]]; then
    ok "display-manager.service points to greetd.service"
else
    bad "display-manager.service points to greetd.service (run: sudo systemctl enable greetd.service)"
fi
default_target="$(systemctl get-default 2>/dev/null || echo unknown)"
if [[ "${default_target}" == "graphical.target" ]]; then
    ok "default target is graphical.target (the greeter is the boot entry point)"
else
    bad "default target is graphical.target (got '${default_target}' — run: sudo systemctl set-default graphical.target)"
fi
if id greeter >/dev/null 2>&1; then
    ok "greeter user exists"
    if id -nG greeter 2>/dev/null | tr ' ' '\n' | grep -qx video; then
        ok "greeter user is in the video group (GPU access for the greeter compositor)"
    else
        bad "greeter user is in the video group (run: sudo gpasswd -a greeter video)"
    fi
else
    bad "greeter user exists (greetd sysusers — reinstall greetd)"
fi

# --- PAM (LOGIN-3, LOGIN-7, D-74, D-88, D-105) ------------------------------

echo
echo "PAM stacks:"
if [[ -f "${PAM_FILE}" ]]; then
    grep -Eq '^[[:space:]]*auth[[:space:]]+optional[[:space:]]+pam_gnome_keyring\.so([[:space:]]|$)' "${PAM_FILE}" &&
        ok "${PAM_FILE}: auth optional pam_gnome_keyring.so (unlocks the login keyring, D-74)" ||
        bad "${PAM_FILE}: auth optional pam_gnome_keyring.so (run: bash common/scripts/greeter.sh)"
    grep -Eq '^[[:space:]]*session[[:space:]]+optional[[:space:]]+pam_gnome_keyring\.so[[:space:]]+auto_start' "${PAM_FILE}" &&
        ok "${PAM_FILE}: session optional pam_gnome_keyring.so auto_start (D-88)" ||
        bad "${PAM_FILE}: session optional pam_gnome_keyring.so auto_start (run: bash common/scripts/greeter.sh)"
    grep -Eq '^[[:space:]]*auth[[:space:]]+include[[:space:]]+system-local-login' "${PAM_FILE}" &&
        ok "${PAM_FILE}: auth includes system-local-login" ||
        bad "${PAM_FILE}: auth includes system-local-login"
else
    bad "${PAM_FILE} exists (greetd package)"
fi
if [[ -f "${PAM_GREETER_FILE}" ]]; then
    ok "${PAM_GREETER_FILE} exists (greeter session PAM stack)"
    grep -Eq '^[[:space:]]*auth[[:space:]]+include[[:space:]]+system-local-login' "${PAM_GREETER_FILE}" &&
        ok "greeter session stack includes system-local-login" ||
        bad "greeter session stack includes system-local-login"
    if grep -q 'pam_gnome_keyring\.so' "${PAM_GREETER_FILE}"; then
        bad "greeter session stack does not run pam_gnome_keyring (the greeter user has no keyring)"
    else
        ok "greeter session stack does not run pam_gnome_keyring"
    fi
else
    bad "${PAM_GREETER_FILE} exists (run: bash common/scripts/greeter.sh)"
fi

# --- Polkit rule for greeter power actions (LOGIN-6, D-107) -----------------

echo
echo "Polkit rule (${POLKIT_RULE}):"
# The polkit package ships /etc/polkit-1/rules.d as 0750 root:polkitd, so a
# plain user cannot read the rule (D-145): greeter.sh makes the dir 0755, and
# when it is not readable this falls back to `sudo -n` (non-interactive; no
# password prompt in verify).
polkit_text=""
polkit_mode=""
if [[ -r "${POLKIT_RULE}" ]]; then
    polkit_text="$(cat "${POLKIT_RULE}" 2>/dev/null || true)"
    polkit_mode="$(stat -c '%a' "${POLKIT_RULE}" 2>/dev/null || echo '?')"
elif command -v sudo >/dev/null 2>&1 && sudo -n cat "${POLKIT_RULE}" >/dev/null 2>&1; then
    polkit_text="$(sudo -n cat "${POLKIT_RULE}" 2>/dev/null || true)"
    polkit_mode="$(sudo -n stat -c '%a' "${POLKIT_RULE}" 2>/dev/null || echo '?')"
fi
if [[ -n "${polkit_text}" ]]; then
    ok "polkit rule file exists"
    for action in "org.freedesktop.login1.power-off" "org.freedesktop.login1.reboot" "org.freedesktop.login1.suspend"; do
        grep -q -- "\"${action}\"" <<<"${polkit_text}" &&
            ok "rule allows ${action}" || bad "rule allows ${action} (run: bash common/scripts/greeter.sh)"
    done
    grep -Eq 'subject\.user[[:space:]]*(!==|===|==|=)[[:space:]]*"greeter"' <<<"${polkit_text}" &&
        ok "rule is scoped to the greeter user" || bad "rule is scoped to the greeter user"
    [[ "${polkit_mode}" == "644" || "${polkit_mode}" == "444" ]] && ok "polkit rule is world-readable (${polkit_mode})" ||
        bad "polkit rule is world-readable (got ${polkit_mode})"
else
    bad "polkit rule file readable (${POLKIT_RULE} — run: bash common/scripts/greeter.sh; the rules.d dir is 0750 root:polkitd by default)"
fi

# --- Static greeter QML checks (LOGIN-2…9, D-108) ---------------------------

echo
echo "Greeter QML (static checks):"

qml_grep() { # $1 = description, $2 = extended regex
    local desc="$1" pattern="$2"
    if [[ -d "${GREETER_DST}" && -d "${SHARED_DST}" ]] &&
        grep -REqs -- "${pattern}" "${GREETER_DST}" "${SHARED_DST}"; then
        ok "${desc}"
    else
        bad "${desc} (pattern '${pattern}' not found in ${GREETER_DST} or ${SHARED_DST})"
    fi
}

qml_grep "Quickshell greetd module imported (Quickshell.Services.Greetd)" \
    'Quickshell\.Services\.Greetd'
qml_grep "PAM authentication started with Greetd.createSession" \
    'Greetd\.createSession'
qml_grep "a path to a new session exists only when greetd is Inactive (D-109: no cancel/ create race)" \
    'GreetdState\.Inactive'
qml_grep "password answers PAM with Greetd.respond" \
    'Greetd\.respond'
qml_grep "selected session handed to greetd with Greetd.launch" \
    'Greetd\.launch'
qml_grep "auth failure handled (inline error + retry) — LOGIN-3" \
    'function onAuthFailure'
qml_grep "greetd's cancel-after-failure error is ignored (D-111)" \
    'unable to send message'
qml_grep "auth message handler present" \
    'function onAuthMessage'
qml_grep "successful auth launches the session — LOGIN-7" \
    'function onReadyToLaunch'
qml_grep "password field is cleared and refocused on failure — LOGIN-3" \
    'passwordField\.text = ""'
qml_grep "users read from /etc/passwd — LOGIN-2" \
    '"/etc/passwd"'
qml_grep "installed Wayland sessions listed from /usr/share/wayland-sessions — LOGIN-4" \
    '/usr/share/wayland-sessions'
qml_grep "Hyprland preselected in the session list — LOGIN-4" \
    'hyprland'
qml_grep "KDE/Plasma sessions hidden from the session list (D-235)" \
    'split\(";"\)\.indexOf\("KDE"\)'
qml_grep "session selector hidden when only one session is available (D-236)" \
    'visible: root\.sessions\.length > 1'
qml_grep "hostname branding from /etc/hostname — LOGIN-2" \
    '"/etc/hostname"'
qml_grep "power actions: systemctl suspend/reboot/poweroff — LOGIN-6" \
    'systemctl.*"(suspend|reboot|poweroff)"'
qml_grep "power actions ask for confirmation — D-41" \
    'function requestPower'
qml_grep "power confirmation uses the shared dialog sizes — D-335" \
    'Tokens\.dialogRadius'
qml_grep "keyboard submission on Enter (onAccepted)" \
    'onAccepted'
qml_grep "arrow keys cycle sessions — LOGIN-5" \
    'Keys\.onLeftPressed'
qml_grep "greeter window is a fullscreen Quickshell window" \
    'FloatingWindow'
qml_grep "greeter entry point is a ShellRoot" \
    'ShellRoot'
qml_grep "keyboard focus ring on focusable buttons (activeFocusOnTab)" \
    'activeFocusOnTab'
qml_grep "touch/mouse clicks handled (MouseArea onClicked)" \
    'onClicked'
qml_grep "touch targets are 44 px (DESIGN-15)" \
    'touchTarget = 44'
qml_grep "shared token module imported by the greeter (DESIGN-2, D-113)" \
    'import "shared/Tokens\.js" as Tokens'
if [[ -d "${GREETER_DST}" ]] && grep -REqs -- '^import "\.\./' "${GREETER_DST}"; then
    bad "greeter QML imports stay inside its config root (D-121)"
else
    ok "greeter QML imports stay inside its config root (D-121)"
fi
qml_grep "primary colour is the static design-system default #8FCFD9 (D-95)" \
    'primary: "#8FCFD9"'
qml_grep "title font Google Sans Flex (D-24, D-171)" \
    'fontTitle = "Google Sans Flex"'
qml_grep "main font Google Sans Flex (D-24, D-171)" \
    'fontMain = "Google Sans Flex"'
qml_grep "expressive font Space Grotesk (D-24, D-171)" \
    'fontExpressive = "Space Grotesk"'
qml_grep "reading font Readex Pro (D-24, D-171)" \
    'fontReading = "Readex Pro"'
qml_grep "icon font Material Symbols Rounded (D-24)" \
    'fontIcon = "Material Symbols Rounded"'

if [[ -d "${GREETER_DST}" ]] && grep -REqs 'VirtualKeyboard|QtVirtualKeyboard|InputPanel' "${GREETER_DST}"; then
    bad "no on-screen keyboard (D-50): no VirtualKeyboard/InputPanel in the greeter QML"
else
    ok "no on-screen keyboard (D-50): no VirtualKeyboard/InputPanel in the greeter QML"
fi

# TextInput has no placeholderText/placeholderTextColor (they belong to
# QtQuick.Controls.TextField); using them fails at load time. Only the
# greeter's own top-level QML is plain QtQuick — the deployed shared/ widget
# library legitimately contains QtQuick.Controls text fields (D-219).
if [[ -d "${GREETER_DST}" ]] && grep -Es 'placeholderText' "${GREETER_DST}"/*.qml >/dev/null 2>&1; then
    bad "plain QtQuick only: no Controls-only placeholderText properties in the greeter QML"
else
    ok "plain QtQuick only: no Controls-only placeholderText properties in the greeter QML"
fi

# --- Live checks (session started through the greeter) ----------------------

echo
echo "Live greeter session:"
in_session=0
if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    in_session=1
fi

if (( in_session == 0 )); then
    note "no running Hyprland session found — live checks skipped"
    note "reboot into the greeter, log in, then run this script from foot (Super+Return)"
else
    if systemctl is-active --quiet greetd.service 2>/dev/null; then
        ok "greetd.service active (this session was started through the greeter — LOGIN-7)"
    else
        bad "greetd.service active (session started from a TTY, not through greetd — sudo systemctl start greetd or reboot; LOGIN-1)"
    fi

    if command -v journalctl >/dev/null 2>&1 && journalctl -b -n 1 >/dev/null 2>&1; then
        greetd_errors="$(journalctl -b -u greetd.service --no-pager 2>/dev/null | grep -c "unable to start greeter" || true)"
        if [[ "${greetd_errors}" -eq 0 ]]; then
            ok "journal: no 'unable to start greeter' errors this boot"
        else
            bad "journal: no 'unable to start greeter' errors this boot (${greetd_errors} found: journalctl -b -u greetd.service)"
        fi
        pam_failures="$(journalctl -b --no-pager 2>/dev/null | grep -c 'pam_unix(greetd:auth): authentication failure' || true)"
        if (( pam_failures > 0 )); then
            note "journal: ${pam_failures} rejected greeter password attempt(s) (LOGIN-3 evidence)"
        else
            note "journal: no rejected greeter password recorded this boot (test a wrong password to record LOGIN-3 evidence)"
        fi
    else
        note "system journal not readable as $(id -un) — check with: sudo journalctl -b -u greetd.service"
    fi

    # logind session type: wayland means XDG_SESSION_TYPE was passed before PAM
    # opened the session (the greeter's launch environment, LOGIN-7).
    session_id="${XDG_SESSION_ID:-}"
    if [[ -z "${session_id}" ]] && command -v loginctl >/dev/null 2>&1; then
        session_id="$(loginctl --no-legend list-sessions 2>/dev/null | awk -v u="$(id -un)" '$3 == u { print $1; exit }' || true)"
    fi
    if [[ -n "${session_id}" ]]; then
        session_type="$(loginctl show-session "${session_id}" -p Type --value 2>/dev/null || true)"
        session_class="$(loginctl show-session "${session_id}" -p Class --value 2>/dev/null || true)"
        if [[ "${session_type}" == "wayland" && "${session_class}" == "user" ]]; then
            ok "logind session ${session_id} is a wayland user session (greeter passed XDG_SESSION_TYPE=wayland — LOGIN-7)"
        else
            bad "logind session ${session_id} is a wayland user session (got type '${session_type}', class '${session_class}')"
        fi
    else
        bad "logind session id found (loginctl list-sessions)"
    fi

    # Keyring unlocked by PAM at login (D-74, D-88): the login collection reports
    # Locked = false once pam_gnome_keyring unlocked it with the login password.
    if pgrep -u "$(id -u)" -f 'gnome-keyring-daemon' >/dev/null 2>&1; then
        ok "gnome-keyring-daemon running in the session (D-88)"
    else
        bad "gnome-keyring-daemon running in the session (D-88 — modules/autostart.lua and PAM auto_start)"
    fi
    if command -v busctl >/dev/null 2>&1; then
        locked="$(busctl --user get-property org.freedesktop.secrets \
            /org/freedesktop/secrets/collection/login \
            org.freedesktop.Secret.Collection Locked 2>/dev/null || true)"
        if [[ "${locked}" == *"false"* ]]; then
            ok "login keyring unlocked by PAM at login (Locked=false — D-74, D-88)"
        else
            bad "login keyring unlocked by PAM at login (got '${locked:-no reply}' — log in through the greeter; check ${PAM_FILE})"
        fi
    else
        bad "busctl available for the keyring check"
    fi
fi

# --- Manual checks still required -------------------------------------------

echo
echo "Interactive checks still required (docs/how/05-greeter.md):"
echo "  [ ] Greeter appearance at boot, wrong password inline error + retry,"
echo "      correct password starts Hyprland, logout returns to the greeter,"
echo "      session selector, power actions, keyboard-only and touch:"
echo "        bash common/scripts/greeter-checks.sh"
echo "  [ ] Cold boot lands on the greeter (LOGIN-1, LOGIN-10)"
echo "  [ ] No on-screen keyboard (D-50); touch drives the greeter"
echo "  [ ] Shell (Phase 6) and hypridle/hyprlock (Phase 9) are not part of Phase 5"

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 && "${in_session}" -eq 1 ]]; then
    echo "Done: ${pass} automated checks passed, 0 failed — complete the interactive checks above to close Phase 5."
    exit 0
elif [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} static checks passed, 0 failed — the live greeter session checks did not run."
    echo "Reboot into the greeter, log in through it, and run this script inside Hyprland to complete Phase 5 verification."
    exit 1
fi
echo "Done: ${pass} automated checks passed, ${fail} failed — Phase 5 greeter and login is not complete yet."
exit 1
