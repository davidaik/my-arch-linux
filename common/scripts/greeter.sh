#!/usr/bin/env bash
# greeter.sh — Phase 5: Greeter and login
#
# Decisions: D-04 (greetd + Quickshell greeter), D-07 (Quickshell UIs), D-13
# (repo-deployed config; system files written by script), D-24/D-171/D-185
# (fonts), D-41
# (power actions with confirmation), D-50 (no on-screen keyboard), D-74/D-88
# (gnome-keyring PAM unlock), D-103…D-108 (Phase 5 HOW decisions).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash common/scripts/greeter.sh   (or: bash install.sh)
#
# Installs the greeter packages from common/dependencies/greeter.txt, installs
# the design-system fonts (Google Sans Flex, Readex Pro and Space Grotesk from
# common/assets/fonts/ with a sha256 check and their OFL licenses, plus the
# legacy Rubik family and the Twemoji emoji fallback — D-185; Material Symbols
# Rounded and JetBrains Mono NF from packages),
# deploys the Quickshell greeter configuration to /etc/xdg/quickshell/greeter,
# writes /etc/greetd/config.toml (cage + Quickshell, no auto-login), configures
# the PAM stacks (/etc/pam.d/greetd unlocks gnome-keyring; greetd-greeter for
# the greeter user), installs the polkit rule for the greeter's power actions,
# sets graphical.target as default and enables greetd.service. Idempotent.
# System steps use sudo. greetd is enabled, not started: reboot (or log out of
# the session) to reach the greeter.
#
# Output is also saved to docs/reports/<date>-greeter.txt in the checkout, so
# the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/greeter.txt"
GREETER_SRC="${COMMON_DIR}/config/quickshell/.config/quickshell/greeter"
GREETER_DST="/etc/xdg/quickshell/greeter"
# Shared design-token module (Phase 6, DESIGN-2): the greeter imports
# "shared/Tokens.js". Quickshell blackholes QML imports that leave the config
# directory (D-121), so the shared directory is deployed INSIDE the greeter's
# config root (/etc/xdg/quickshell/greeter/shared).
SHARED_SRC="${COMMON_DIR}/config/quickshell/.config/quickshell/shell/shared"
SHARED_DST="${GREETER_DST}/shared"
GREETD_CONFIG="/etc/greetd/config.toml"
PAM_FILE="/etc/pam.d/greetd"
PAM_GREETER_FILE="/etc/pam.d/greetd-greeter"
POLKIT_RULE="/etc/polkit-1/rules.d/49-greeter-power.rules"
FONT_DIR="/usr/local/share/fonts/greeter"
FONT_ASSETS="${COMMON_DIR}/assets/fonts"
TWEMOJI_CONF="/etc/fonts/conf.d/75-twemoji.conf"

# Design-system fonts not in the official repositories (D-24, D-106, D-171,
# D-185), bundled in common/assets/fonts/ (license next to each font). The
# pinned sha256 values guard against a corrupted checkout; verify-greeter.sh
# checks again.
GOOGLE_SANS_FLEX_SHA256="2510a8b7a24beb1fe8163e9a49813ccfe96b5453444b9443d42665ca4fa320c9"
READEX_PRO_SHA256="268bba7e1e8f3b14d798b3fb0e40ebaa3fc39308c9ac0020e2faf6df181cc30e"
SPACE_GROTESK_SHA256="acad6de1fc93436f5c0f1f4137751ef04f1aea3063e7036535970ffcfbd79f72"
RUBIK_SHA256="1b3a7437ba2af80e465e773ed60c5036d1ba6ace492d89046dbcf18fb31e4e88"
RUBIK_ITALIC_SHA256="08c6c4018a5ada8b517407b46897e46cf6ebb106853fbd3e89addb51d3b59c62"
TWEMOJI_SHA256="795b1c0fb2b89e9341826aa36fdee6510edcdee2ad6226e0d386130ab0ea2910"
TWEMOJI_CONF_SHA256="a77a7775557efc1c17781c0fc35a0f7ec5ccd58f233573f8875032fb8575680e"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE5_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-greeter.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 5 — Greeter and login\n'
            printf 'generated: %s\nscript: common/scripts/greeter.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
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

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"
[[ -f "${GREETER_SRC}/shell.qml" ]] ||
    die "missing greeter QML in ${GREETER_SRC} — run this from a checkout of the repo"
[[ -f "${SHARED_SRC}/Tokens.js" ]] ||
    die "missing shared token module in ${SHARED_SRC} — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — system steps use sudo"
command -v pacman >/dev/null 2>&1 || die "pacman not found — not an Arch system?"
command -v sudo >/dev/null 2>&1 || die "sudo not found — run this as the sudo user"

echo "Phase 5 — Greeter and login"
echo

# --- Packages (D-103) -------------------------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

(( ${#packages[@]} > 0 )) || die "no packages listed in ${DEPS}"

echo "Installing greeter packages from common/dependencies/greeter.txt (${#packages[@]}):"
printf '  %s\n' "${packages[@]}"
echo

sudo pacman -Syu --needed "${packages[@]}"

# --- Fonts (D-24, D-106, D-171) ---------------------------------------------

echo
echo "Installing the design-system fonts into ${FONT_DIR} (D-24, D-106, D-171):"
command -v fc-cache >/dev/null 2>&1 || die "fc-cache is missing — install fontconfig (part of ${DEPS})"
[[ -d "${FONT_ASSETS}" ]] ||
    die "missing ${FONT_ASSETS} — run this from a checkout of the repo"

install_font() { # $1 = family dir, $2 = file name, $3 = sha256, [$4 = license file, $5 = installed license name]
    local family="$1" name="$2" sum="$3"
    local license="${4:-OFL.txt}" license_name="${5:-OFL-${family}.txt}"
    local src="${FONT_ASSETS}/${family}/${name}"
    local dest="${FONT_DIR}/${name}"
    [[ -f "${src}" ]] || die "missing font asset ${src} — run this from a checkout of the repo"
    printf '%s  %s\n' "${sum}" "${src}" | sha256sum -c --status - ||
        die "font asset ${src} does not match its pinned sha256 — the checkout is corrupt"
    if [[ -f "${dest}" ]] && cmp -s "${src}" "${dest}"; then
        echo "  ${family}/${name}: already installed (matches the repo asset)"
    else
        sudo install -Dm644 "${src}" "${dest}"
        echo "  ${family}/${name}: installed from common/assets/fonts/${family}"
    fi
    sudo install -Dm644 "${FONT_ASSETS}/${family}/${license}" "${FONT_DIR}/${license_name}"
}

install_font "GoogleSansFlex" \
    "GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf" \
    "${GOOGLE_SANS_FLEX_SHA256}"
install_font "ReadexPro" "ReadexPro[HEXP,wght].ttf" "${READEX_PRO_SHA256}"
install_font "SpaceGrotesk" "SpaceGrotesk[wght].ttf" "${SPACE_GROTESK_SHA256}"
# Legacy Rubik family and Twemoji colour emoji fallback (dots-hyprland ships
# `ttf-rubik-vf` and `ttf-twemoji` from the AUR; we bundle the same files,
# D-185). Twemoji uses its own licenses (CC-BY-4.0 graphics, Apache-2.0 build).
install_font "Rubik" "Rubik[wght].ttf" "${RUBIK_SHA256}"
install_font "Rubik" "Rubik-Italic[wght].ttf" "${RUBIK_ITALIC_SHA256}"
install_font "Twemoji" "Twemoji-17.0.2.ttf" "${TWEMOJI_SHA256}" \
    "LICENSE-GRAPHICS.txt" "LICENSE-Twemoji-GRAPHICS.txt"
sudo install -Dm644 "${FONT_ASSETS}/Twemoji/LICENSE-BUILD.txt" "${FONT_DIR}/LICENSE-Twemoji-BUILD.txt"
# Upstream fontconfig snippet: Twemoji as the emoji fallback for the generic
# families (the AUR package leaves it to the user to link).
printf '%s  %s\n' "${TWEMOJI_CONF_SHA256}" "${FONT_ASSETS}/Twemoji/75-twemoji.conf" |
    sha256sum -c --status - ||
    die "fontconfig asset ${FONT_ASSETS}/Twemoji/75-twemoji.conf does not match its pinned sha256 — the checkout is corrupt"
if [[ -f "${TWEMOJI_CONF}" ]] && cmp -s "${FONT_ASSETS}/Twemoji/75-twemoji.conf" "${TWEMOJI_CONF}"; then
    echo "  75-twemoji.conf: already installed (matches the repo asset)"
else
    sudo install -Dm644 "${FONT_ASSETS}/Twemoji/75-twemoji.conf" "${TWEMOJI_CONF}"
    echo "  75-twemoji.conf: installed to ${TWEMOJI_CONF}"
fi
sudo chmod 0755 "${FONT_DIR}"
sudo fc-cache -fs

# Read the family list once: `fc-list | grep -q` with `set -o pipefail` fails
# on SIGPIPE (141) as soon as grep finds a match, which reported installed
# fonts as missing (D-24).
font_families="$(fc-list : family 2>/dev/null || true)"
for family in "Google Sans Flex" "Readex Pro" "Space Grotesk" "Rubik" "Twemoji" "Material Symbols Rounded" "JetBrainsMono Nerd Font"; do
    if grep -q "^${family}" <<<"${font_families}"; then
        echo "  fontconfig sees: ${family}"
    else
        echo "  [warn] fontconfig does not list '${family}' — check fc-list (D-24)"
    fi
done

# --- Deploy the greeter configuration (LOGIN-1, D-104) ----------------------

echo
echo "Deploying the Quickshell greeter to ${GREETER_DST} (readable by the greeter user):"
sudo install -d -m 0755 "$(dirname "${GREETER_DST}")"
sudo rm -rf "${GREETER_DST}"
sudo install -d -m 0755 "${GREETER_DST}"
for src in "${GREETER_SRC}"/*; do
    [[ -f "${src}" ]] || continue
    sudo install -m 0644 "${src}" "${GREETER_DST}/$(basename "${src}")"
    printf '  %s\n' "${GREETER_DST}/$(basename "${src}")"
done
sudo chown -R root:root "${GREETER_DST}"
# Earlier Phase 6 deploys put shared at /etc/xdg/quickshell/shared; the greeter
# can only import inside its own config root (D-121), so remove the stale copy.
sudo rm -rf /etc/xdg/quickshell/shared
sudo rm -rf "${SHARED_DST}"
sudo install -d -m 0755 "${SHARED_DST}"
for src in "${SHARED_SRC}"/*; do
    [[ -f "${src}" ]] || continue
    sudo install -m 0644 "${src}" "${SHARED_DST}/$(basename "${src}")"
    printf '  %s\n' "${SHARED_DST}/$(basename "${src}")"
done
sudo chown -R root:root "${SHARED_DST}"

# --- greetd configuration (LOGIN-1, D-104) ----------------------------------

echo
echo "Writing ${GREETD_CONFIG} (cage + Quickshell greeter, no auto-login):"
sudo install -d -m 0755 /etc/greetd
sudo tee "${GREETD_CONFIG}" >/dev/null <<'EOF'
# /etc/greetd/config.toml — written by common/scripts/greeter.sh (Phase 5, D-104).
# System file (not stowed): edit common/scripts/greeter.sh and re-run it.
#
# greetd starts the Quickshell greeter on tty1 as the unprivileged `greeter`
# user inside cage, a kiosk Wayland compositor (-s keeps VT switching). The
# greeter configuration is /etc/xdg/quickshell/greeter (Quickshell's `greeter`
# config name, read through XDG_CONFIG_DIRS). No auto-login (D-04, LOGIN-9).

[terminal]
vt = 1

[default_session]
# The greeter user has no home directory; keep Quickshell's state/cache in the
# runtime directory. QT_QPA_PLATFORM=wayland makes Quickshell draw on cage.
command = "env QT_QPA_PLATFORM=wayland XDG_STATE_HOME=${XDG_RUNTIME_DIR:-/tmp}/quickshell-greeter-state XDG_CACHE_HOME=${XDG_RUNTIME_DIR:-/tmp}/quickshell-greeter-cache cage -s -- quickshell -c greeter"
user = "greeter"
EOF
sudo chmod 0644 "${GREETD_CONFIG}"
grep -E '^(vt|user|command)' "${GREETD_CONFIG}" | sed 's/^/  /'

# --- PAM: keyring unlock for the user session (D-74, D-88) ------------------

echo
echo "Configuring PAM (${PAM_FILE} and ${PAM_GREETER_FILE}):"
[[ -f "${PAM_FILE}" ]] ||
    die "missing ${PAM_FILE} — is greetd installed? (part of ${DEPS})"

if grep -q 'pam_gnome_keyring\.so' "${PAM_FILE}"; then
    echo "  ${PAM_FILE}: pam_gnome_keyring already configured"
else
    pam_tmp="$(mktemp)"
    sudo cat "${PAM_FILE}" | awk '
        { lines[NR] = $0 }
        /^[[:space:]]*auth[[:space:]]/ { last_auth = NR }
        /^[[:space:]]*session[[:space:]]/ { last_session = NR }
        END {
            for (i = 1; i <= NR; i++) {
                print lines[i]
                if (i == last_auth) print "auth       optional     pam_gnome_keyring.so"
                if (i == last_session) print "session    optional     pam_gnome_keyring.so auto_start"
            }
        }' >"${pam_tmp}"
    if ! grep -q 'pam_gnome_keyring\.so' "${pam_tmp}"; then
        rm -f "${pam_tmp}"
        die "could not add pam_gnome_keyring lines to ${PAM_FILE} (no auth/session lines?)"
    fi
    sudo install -m 0644 "${pam_tmp}" "${PAM_FILE}"
    rm -f "${pam_tmp}"
    echo "  ${PAM_FILE}: added pam_gnome_keyring auth + session auto_start (D-74, D-88)"
fi

sudo tee "${PAM_GREETER_FILE}" >/dev/null <<'EOF'
#%PAM-1.0
# /etc/pam.d/greetd-greeter — written by common/scripts/greeter.sh (Phase 5, D-105).
#
# greetd runs the greeter user's session with this PAM service when the file
# exists (otherwise it falls back to /etc/pam.d/greetd). It is kept separate so
# the greeter user never starts a keyring; the user session (service `greetd`)
# unlocks gnome-keyring with the login password (D-74, D-88).
auth       include      system-local-login
account    include      system-local-login
password   include      system-local-login
session    include      system-local-login
EOF
sudo chmod 0644 "${PAM_GREETER_FILE}"
echo "  ${PAM_GREETER_FILE}: greeter-session PAM stack written"

# --- Polkit rule: greeter power actions (LOGIN-6, D-107) --------------------

echo
echo "Installing the polkit rule for the greeter's power actions (${POLKIT_RULE}):"
# The rule is 0644; keep rules.d traversable/readable too (the polkit package
# creates it 0750 root:polkitd) so verify-greeter.sh can check the rule as the
# user (D-145). install -d sets the mode of an existing directory as well.
sudo install -d -m 0755 /etc/polkit-1/rules.d
sudo tee "${POLKIT_RULE}" >/dev/null <<'EOF'
// /etc/polkit-1/rules.d/49-greeter-power.rules — written by common/scripts/greeter.sh
// (Phase 5, LOGIN-6, D-107).
//
// Allow the greetd greeter user (`greeter`) to suspend, restart and shut down
// from the login screen: the greeter session has no polkit authentication agent.
polkit.addRule(function(action, subject) {
    if (subject.user !== "greeter") {
        return;
    }
    if (action.id === "org.freedesktop.login1.power-off" ||
        action.id === "org.freedesktop.login1.power-off-multiple-sessions" ||
        action.id === "org.freedesktop.login1.reboot" ||
        action.id === "org.freedesktop.login1.reboot-multiple-sessions" ||
        action.id === "org.freedesktop.login1.suspend" ||
        action.id === "org.freedesktop.login1.suspend-multiple-sessions") {
        return polkit.Result.YES;
    }
});
EOF
sudo chmod 0644 "${POLKIT_RULE}"
echo "  ${POLKIT_RULE} written (login1 suspend/reboot/power-off for user greeter)"

# --- Greeter user, default target and greetd service (LOGIN-1, LOGIN-10) ----

echo
echo "Greeter user, default target and greetd.service:"
if ! id greeter >/dev/null 2>&1; then
    sudo systemd-sysusers /usr/lib/sysusers.d/greetd.conf
fi
id greeter
if ! id -nG greeter 2>/dev/null | tr ' ' '\n' | grep -qx video; then
    sudo gpasswd -a greeter video
fi
echo "  greeter groups: $(id -nG greeter)"

default_target="$(systemctl get-default 2>/dev/null || true)"
if [[ "${default_target}" != "graphical.target" ]]; then
    echo "  default target was '${default_target:-unknown}' — setting graphical.target"
    sudo systemctl set-default graphical.target
else
    echo "  default target: graphical.target"
fi

sudo systemctl daemon-reload
sudo systemctl enable greetd.service
systemctl is-enabled greetd.service | sed 's/^/  greetd.service: /'
if [[ -L /etc/systemd/system/display-manager.service ]]; then
    echo "  display-manager.service -> $(readlink /etc/systemd/system/display-manager.service)"
fi
if systemctl is-active --quiet greetd.service 2>/dev/null; then
    echo "  greetd.service is active"
else
    echo "  greetd.service is enabled — it starts at the next boot"
fi

# --- Next steps -------------------------------------------------------------

echo
echo "Greeter and login installed."
echo
echo "Reboot to boot into the greeter (LOGIN-1):"
echo "  sudo systemctl reboot"
echo
echo "After logging in through the greeter, verify (from a terminal in Hyprland):"
echo "  cd $(printf '%q' "${REPO_ROOT}")"
echo "  bash common/scripts/verify-greeter.sh     # automated checks (incl. live session checks)"
echo "  bash common/scripts/greeter-checks.sh     # interactive checks (LOGIN-1…9)"
echo
echo "Notes:"
echo "  - no on-screen keyboard (D-50); keyboard, mouse and touch all drive the greeter"
echo "  - wrong password: inline error, field cleared and refocused, retry allowed (LOGIN-3)"
echo "  - PAM unlocks gnome-keyring with the login password (D-74, D-88)"
echo "  - greeter power actions ask for confirmation (D-41); suspend/restart/shutdown are"
echo "    authorised for the greeter user by ${POLKIT_RULE} (D-107)"
echo "  - shared design-token module (Phase 6, DESIGN-2); live wallpaper palette in Phase 7 (DESIGN-4)"
