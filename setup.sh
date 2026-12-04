#!/data/data/com.termux/files/usr/bin/bash
# ============================================================
#  Termux auto setup script
#  Usage:  bash setup.sh
# ============================================================

# ===== Links and commands =====
TERMUX_API_APK_URL="https://f-droid.org/repo/com.termux.api_1002.apk"
TERMUX_API_APK_SHA256="4497dbbf81906df52e59ed387a5223d225aa0de3aca817cc557a621e4dadda44"
TERMUX_ADB_INSTALL_CMD='curl -s https://raw.githubusercontent.com/nohajc/termux-adb/master/install.sh | bash'
MI_UNLOCK_INSTALL_CMD='curl -sS https://raw.githubusercontent.com/MiForge/MiUnlockTool/main/.install | bash'
# =====================================

APK_NAME="termux-api.apk"
APK_PATH="$HOME/storage/downloads/$APK_NAME"

# Never get stuck on prompts
export DEBIAN_FRONTEND=noninteractive
# confnew = when a config-file prompt appears, always take the maintainer's new version
# (do NOT combine with confdef/confold - they can override confnew)
APT_OPTS=(-y -o Dpkg::Options::="--force-confnew")

# Make apt/pkg auto-answer "yes" everywhere, including inside the nested
# installer scripts (they run via curl|bash, so they cannot read our input).
# This file is removed automatically when the script exits.
APT_CONF="${PREFIX:-/data/data/com.termux/files/usr}/etc/apt/apt.conf.d/99-setup-assume-yes"
mkdir -p "$(dirname "$APT_CONF")"
cat > "$APT_CONF" << 'CONF'
APT::Get::Assume-Yes "true";
Dpkg::Options { "--force-confnew"; };
CONF
trap 'rm -f "$APT_CONF"' EXIT

C_CYAN='\033[1;36m'; C_GREEN='\033[1;32m'; C_RED='\033[1;31m'; C_YEL='\033[1;33m'; C_OFF='\033[0m'

step()  { echo -e "\n${C_CYAN}=== $1 ===${C_OFF}"; }
ok()    { echo -e "${C_GREEN}[OK] $1${C_OFF}"; }
warn()  { echo -e "${C_YEL}[!] $1${C_OFF}"; }
fail()  { echo -e "${C_RED}[X] $1${C_OFF}"; }
pause() { echo; read -r -p ">> Press Enter to continue (Ctrl+C to quit)... " _ </dev/tty; }

# If a step fails, ask instead of silently stopping
ask_continue() {
  read -r -p "Step failed. Continue anyway? [y/N] " ans </dev/tty
  [[ "$ans" =~ ^[Yy]$ ]] || exit 1
}

is_placeholder() { [[ -z "$1" || "$1" == PUT_* ]]; }

# ------------------------------------------------------------
# Step 1: update and upgrade
# ------------------------------------------------------------
step "1) pkg update and upgrade"
apt-get update "${APT_OPTS[@]}" && apt-get upgrade "${APT_OPTS[@]}" \
  && ok "Update finished" || { fail "Update failed"; ask_continue; }

# ------------------------------------------------------------
# Step 2: Python
# ------------------------------------------------------------
step "2) Install Python"
pkg install python curl -y \
  && ok "Python installed: $(python --version 2>&1)" \
  || { fail "Python install failed"; ask_continue; }

# ------------------------------------------------------------
# Step 3: termux-api package, APK download, hash check
# ------------------------------------------------------------
step "3) Install termux-api package"
pkg install termux-api -y && ok "termux-api package installed" \
  || { fail "termux-api install failed"; ask_continue; }

step "4) Download Termux:API APK"
if [ ! -d "$HOME/storage/downloads" ]; then
  warn "Storage permission needed - tap Allow in the popup"
  termux-setup-storage
  for i in $(seq 1 30); do
    [ -d "$HOME/storage/downloads" ] && break
    sleep 1
  done
fi

if is_placeholder "$TERMUX_API_APK_URL"; then
  fail "APK link not set in the script"; ask_continue
elif [ -d "$HOME/storage/downloads" ]; then
  if curl -L --fail --progress-bar -o "$APK_PATH" "$TERMUX_API_APK_URL"; then
    ok "Downloaded: $APK_PATH"

    if ! is_placeholder "$TERMUX_API_APK_SHA256"; then
      GOT="$(sha256sum "$APK_PATH" | awk '{print $1}')"
      if [ "${GOT,,}" = "${TERMUX_API_APK_SHA256,,}" ]; then
        ok "Hash matches"
      else
        fail "Hash MISMATCH!"
        echo "  expected: $TERMUX_API_APK_SHA256"
        echo "  got:      $GOT"
        ask_continue
      fi
    else
      warn "No hash provided, skipping check"
    fi
  else
    fail "Download failed"; ask_continue
  fi
else
  fail "storage/downloads not found"; ask_continue
fi

# Android does the APK install itself - this just opens the installer
echo
echo "Now install the APK (opening installer)."
[ -f "$APK_PATH" ] && termux-open "$APK_PATH" 2>/dev/null
pause

# ------------------------------------------------------------
# Step 5: termux-adb
# ------------------------------------------------------------
step "5) Install termux-adb"
if is_placeholder "$TERMUX_ADB_INSTALL_CMD"; then
  fail "termux-adb command not set in the script"; ask_continue
else
  # 'yes |' auto-answers any extra y/n questions
  yes | bash -c "$TERMUX_ADB_INSTALL_CMD" \
    && ok "termux-adb step finished" || { fail "termux-adb step had problems"; ask_continue; }
fi
pause

# ------------------------------------------------------------
# Step 6: Mi Unlock tool
# ------------------------------------------------------------
step "6) Install Mi Unlock tool"
if is_placeholder "$MI_UNLOCK_INSTALL_CMD"; then
  fail "Mi Unlock command not set in the script"; ask_continue
else
  yes | bash -c "$MI_UNLOCK_INSTALL_CMD" \
    && ok "Mi Unlock step finished" || { fail "Mi Unlock step had problems"; ask_continue; }
fi

echo
ok "All steps done"
