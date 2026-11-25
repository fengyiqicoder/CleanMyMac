#!/usr/bin/env bash
# lib-registry.sh — builds a path→classification lookup table from all modules + safety rules.
# Used by diskmap.sh to annotate every folder it walks.

NEVER_TOUCH_PREFIXES=(
  "$HOME/Documents"
  "$HOME/Desktop"
  "$HOME/Pictures"
  "$HOME/Movies"
  "$HOME/Music"
  "$HOME/Library/Mobile Documents"
  "$HOME/Library/Mail"
  "$HOME/Library/Messages"
  "$HOME/Library/Keychains"
  "$HOME/Library/Calendars"
  "$HOME/Library/AddressBook"
  "$HOME/.ssh"
  "$HOME/.gnupg"
  "$HOME/.aws"
  "$HOME/.kube"
  "$HOME/.docker/config.json"
  "$HOME/.config/gcloud"
  "/System"
  "/usr"
  "/etc"
  "/var"
  "/private/var"
  "/Library/Application Support"
  "/Library/Frameworks"
  "/Library/Extensions"
)
NEVER_TOUCH_DESCS_EN=(
  "User documents — irreplaceable"
  "Active workspace — irreplaceable"
  "Photos library — irreplaceable"
  "Video library"
  "Music library"
  "iCloud Drive — sync surface, do not touch"
  "Mail database"
  "iMessage database"
  "Stored passwords and certificates"
  "Calendar data"
  "Contacts database"
  "SSH keys"
  "GPG keys"
  "AWS credentials"
  "Kubernetes credentials"
  "Docker registry credentials"
  "Google Cloud credentials"
  "macOS system files"
  "System binaries"
  "System config"
  "System runtime"
  "System runtime (mirrored)"
  "System-level application support"
  "System frameworks"
  "System extensions"
)
NEVER_TOUCH_DESCS_ZH=(
  "用户文档 — 无法恢复"
  "活跃工作区 — 无法恢复"
  "Photos 图库 — 无法恢复"
  "视频库"
  "音乐库"
  "iCloud Drive — 同步目录，不要碰"
  "Mail 邮件数据库"
  "iMessage 数据库"
  "钥匙串（密码和证书）"
  "日历数据"
  "通讯录数据库"
  "SSH 密钥"
  "GPG 密钥"
  "AWS 凭证"
  "Kubernetes 凭证"
  "Docker 凭证"
  "Google Cloud 凭证"
  "macOS 系统文件"
  "系统二进制"
  "系统配置"
  "系统运行时"
  "系统运行时（镜像）"
  "系统级应用支持"
  "系统框架"
  "系统扩展"
)
if [[ "${MAC_LANG:-en}" == "zh" ]]; then
  NEVER_TOUCH_DESCS=("${NEVER_TOUCH_DESCS_ZH[@]}")
else
  NEVER_TOUCH_DESCS=("${NEVER_TOUCH_DESCS_EN[@]}")
fi

# Fixed rules for big paths no module cleans, which diskmap's name heuristics would mislabel
# (an in-use simulator runtime once showed up as auto-safe "/Caches/" and "/Developer/" hits).
FIXED_PATHS=(
  "/Library/Developer/CoreSimulator/Volumes"
  "/Library/Developer/CoreSimulator/Caches/dyld"
  "/Library/Developer/CoreSimulator/Images"
  "$HOME/Library/Developer/CoreSimulator/Devices"
  "/usr/local/var/mysql"
  "/opt/homebrew/var/mysql"
)
FIXED_TIERS=(
  "never_touch"
  "review"
  "review"
  "review"
  "never_touch"
  "never_touch"
)
# Names show in diskmap's 38-column table (cut by bytes in a C locale): keep them <= 38 bytes.
FIXED_NAMES_EN=(
  "Sim runtime, mounted (simctl delete)"
  "Sim runtime dyld cache (simctl delete)"
  "Sim runtime images (simctl delete)"
  "Sim device data (simctl delete)"
  "Homebrew MySQL data"
  "Homebrew MySQL data"
)
FIXED_NAMES_ZH=(
  "模拟器 runtime（simctl 删）"
  "模拟器 dyld 缓存（simctl 删）"
  "模拟器镜像（simctl 删）"
  "模拟器设备数据（simctl 删）"
  "Homebrew MySQL 数据"
  "Homebrew MySQL 数据"
)
FIXED_DESCS_EN=(
  "In-use simulator runtime — delete it with xcrun simctl runtime delete. Read-only mount of the runtime image; the space itself is in the image file."
  "In-use simulator runtime — delete it with xcrun simctl runtime delete. Shared cache for that runtime; rebuilt at next simulator boot if removed alone."
  "In-use simulator runtime — delete it with xcrun simctl runtime delete, never rm."
  "Simulator devices (installed apps, settings, downloaded assets). Remove them with xcrun simctl delete <device> or xcrun simctl erase, not file by file."
  "MySQL databases. Only the *.err logs are cleanable — see the mysql_err_logs.sh review module."
  "MySQL databases. Only the *.err logs are cleanable — see the mysql_err_logs.sh review module."
)
FIXED_DESCS_ZH=(
  "在用的模拟器 runtime，删除请用 xcrun simctl runtime delete。这里是 runtime 镜像的只读挂载点，空间实际占在镜像文件上。"
  "在用的模拟器 runtime，删除请用 xcrun simctl runtime delete。这是该 runtime 的共享缓存，单独删掉会在下次启动模拟器时重建。"
  "在用的模拟器 runtime，删除请用 xcrun simctl runtime delete，不要直接 rm。"
  "模拟器设备数据（装的 app、设置、下载的资源）。删除请用 xcrun simctl delete <设备> 或 xcrun simctl erase，不要在设备目录里逐个删文件。"
  "MySQL 数据库。只有 *.err 日志可以清，见 review 模块 mysql_err_logs.sh。"
  "MySQL 数据库。只有 *.err 日志可以清，见 review 模块 mysql_err_logs.sh。"
)
if [[ "${MAC_LANG:-en}" == "zh" ]]; then
  FIXED_NAMES=("${FIXED_NAMES_ZH[@]}"); FIXED_DESCS=("${FIXED_DESCS_ZH[@]}")
else
  FIXED_NAMES=("${FIXED_NAMES_EN[@]}"); FIXED_DESCS=("${FIXED_DESCS_EN[@]}")
fi

REGISTRY_PATH=()
REGISTRY_TIER=()
REGISTRY_MODULE=()
REGISTRY_RISK=()
REGISTRY_DESC=()
REGISTRY_NAME=()

build_registry() {
  REGISTRY_PATH=(); REGISTRY_TIER=(); REGISTRY_MODULE=(); REGISTRY_RISK=(); REGISTRY_DESC=()
  local i=0
  while [[ $i -lt ${#NEVER_TOUCH_PREFIXES[@]} ]]; do
    REGISTRY_PATH+=("${NEVER_TOUCH_PREFIXES[$i]}")
    REGISTRY_TIER+=("never_touch")
    REGISTRY_MODULE+=("")
    REGISTRY_RISK+=("")
    REGISTRY_DESC+=("${NEVER_TOUCH_DESCS[$i]}")
    REGISTRY_NAME+=("${NEVER_TOUCH_DESCS[$i]}")
    i=$((i+1))
  done
  i=0
  while [[ $i -lt ${#FIXED_PATHS[@]} ]]; do
    REGISTRY_PATH+=("${FIXED_PATHS[$i]}")
    REGISTRY_TIER+=("${FIXED_TIERS[$i]}")
    REGISTRY_MODULE+=("")
    REGISTRY_RISK+=("")
    REGISTRY_DESC+=("${FIXED_DESCS[$i]}")
    REGISTRY_NAME+=("${FIXED_NAMES[$i]}")
    i=$((i+1))
  done
  shopt -s nullglob
  local mf base tier p
  for mf in "$MODULES_DIR"/*.sh; do
    base="$(basename "$mf")"
    case "$base" in _*) continue ;; esac
    if ! load_module "$mf" >/dev/null 2>&1; then continue; fi
    tier="auto_safe"
    case "${MODULE_RISK:-low}" in medium|high) tier="review" ;; esac
    for p in "${MODULE_PATHS[@]:-}"; do
      [[ -z "$p" ]] && continue
      # du only lists directories; a glob entry names files inside one, never a folder to label.
      is_glob_entry "$p" && continue
      p="${p/#\~/$HOME}"
      REGISTRY_PATH+=("$p")
      REGISTRY_TIER+=("$tier")
      REGISTRY_MODULE+=("$base")
      REGISTRY_RISK+=("$MODULE_RISK")
      if [[ "${MAC_LANG:-en}" == "zh" && -n "${MODULE_NAME_ZH:-}" ]]; then
        REGISTRY_NAME+=("$MODULE_NAME_ZH")
      else
        REGISTRY_NAME+=("$MODULE_NAME")
      fi
      if [[ "${MAC_LANG:-en}" == "zh" && -n "${MODULE_DESCRIPTION_ZH:-}" ]]; then
        REGISTRY_DESC+=("$MODULE_DESCRIPTION_ZH")
      else
        REGISTRY_DESC+=("$MODULE_DESCRIPTION")
      fi
    done
  done
}

lookup_path() {
  local target="$1"
  local n=${#REGISTRY_PATH[@]}
  local best_idx=-1 best_len=0
  local i=0 p plen
  while [[ $i -lt $n ]]; do
    p="${REGISTRY_PATH[$i]}"
    plen=${#p}
    case "$target" in
      "$p"|"$p"/*)
        if [[ $plen -gt $best_len ]]; then best_len=$plen; best_idx=$i; fi
        ;;
    esac
    i=$((i+1))
  done
  if [[ $best_idx -ge 0 ]]; then
    printf '%s|%s|%s|%s\n' "${REGISTRY_TIER[$best_idx]}" "${REGISTRY_MODULE[$best_idx]}" "${REGISTRY_RISK[$best_idx]}" "${REGISTRY_DESC[$best_idx]}"
  else
    printf 'unknown|||No matching rule — inspect manually.\n'
  fi
}
