#!/usr/bin/env bash
# Installs cmdlog for the current user. Safe to run again.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bin=$HOME/.local/bin
apps=$HOME/.local/share/applications
icons=$HOME/.local/share/icons/hicolor/scalable/apps
rc=$HOME/.bashrc
line="[ -f \"$here/hook.bash\" ] && . \"$here/hook.bash\"  # cmdlog"

command -v python3 >/dev/null || { echo "cmdlog needs python3" >&2; exit 1; }
(( BASH_VERSINFO[0] >= 5 )) || { echo "cmdlog needs bash 5 or newer, this is $BASH_VERSION" >&2; exit 1; }

chmod +x "$here/cmdlog"
mkdir -p "$bin" "$apps" "$icons"
ln -sfn "$here/cmdlog" "$bin/cmdlog"

touch "$rc"
if ! grep -qF "# cmdlog" "$rc"; then
  cp "$rc" "$rc.before-cmdlog"
  printf '\n%s\n' "$line" >> "$rc"
  echo "Added the hook to $rc (backup: $rc.before-cmdlog)"
fi

cat > "$icons/cmdlog.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <rect width="64" height="64" rx="14" fill="#17212b"/>
  <path d="M16 22l12 10-12 10" fill="none" stroke="#7fb0ff" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M34 44h14" stroke="#e3e9ef" stroke-width="6" stroke-linecap="round"/>
</svg>
SVG

cat > "$apps/cmdlog.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Command Log
Comment=Every shell command you ran, with time and folder
Exec=$bin/cmdlog ui
Icon=cmdlog
Terminal=false
Categories=Utility;Development;
DESKTOP
update-desktop-database "$apps" >/dev/null 2>&1 || true

if [[ -f $HOME/.bash_history ]]; then
  "$here/cmdlog" import-history
fi
command -v fzf >/dev/null || echo "Tip: install fzf to get the Alt+H picker."
case ":$PATH:" in *":$bin:"*) ;; *) echo "Add $bin to your PATH to run cmdlog by name." ;; esac
echo "Done. Open a new terminal to start logging."
