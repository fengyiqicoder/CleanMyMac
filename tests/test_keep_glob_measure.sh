#!/usr/bin/env bash
# Tests for MODULE_KEEP_CMD, glob MODULE_PATHS entries, MODULE_MEASURE=df, the fixed registry
# rules and the narrowed diskmap /Developer/ heuristic. Only touches its own temp fixtures.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
SCRIPTS="$REPO/skills/cleanmymac/scripts"

PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); }
bad() { FAIL=$((FAIL+1)); echo "  ✗ $1" >&2; }
check() { local label="$1"; shift; if "$@"; then ok; else bad "$label"; fi; }

ROOT="$(cd "$(mktemp -d)" && pwd -P)"
mkdir -p "$ROOT/clones/code_sign_clone.KEEP" "$ROOT/clones/code_sign_clone.OLD" \
         "$ROOT/clones2/code_sign_clone.X" "$ROOT/db" "$ROOT/modules"
mkblob() { /bin/dd if=/dev/zero of="$1" bs=1024 count="$2" 2>/dev/null; }
mkblob "$ROOT/clones/code_sign_clone.KEEP/blob" 1024
mkblob "$ROOT/clones/code_sign_clone.OLD/blob" 1024
mkblob "$ROOT/clones2/code_sign_clone.X/blob" 64
mkblob "$ROOT/db/host.err" 512
mkblob "$ROOT/db/ibdata1" 512

printf '%s\n' "$ROOT/clones" "$ROOT/clones2" "$ROOT/db/*.err" > "$ROOT/whitelist.txt"
cat > "$ROOT/modules/keep.sh" <<EOF
MODULE_NAME="keep"; MODULE_DESCRIPTION="x"; MODULE_RISK="low"
MODULE_PATHS=("$ROOT/clones")
MODULE_KEEP_CMD='echo code_sign_clone.KEEP'
MODULE_MEASURE="df"
EOF
cat > "$ROOT/modules/glob.sh" <<EOF
MODULE_NAME="glob"; MODULE_DESCRIPTION="x"; MODULE_RISK="medium"
MODULE_PATHS=("$ROOT/db/*.err")
EOF
cat > "$ROOT/modules/failkeep.sh" <<EOF
MODULE_NAME="failkeep"; MODULE_DESCRIPTION="x"; MODULE_RISK="low"
MODULE_PATHS=("$ROOT/clones2")
MODULE_KEEP_CMD='exit 1'
EOF

export WHITELIST_FILE="$ROOT/whitelist.txt" MODULES_DIR="$ROOT/modules" LOG_FILE="$ROOT/run.log"
. "$SCRIPTS/lib.sh"

# ---- 1. keep list + sizing ----
load_module "$MODULES_DIR/keep.sh"
keep="$(module_keep_list)"
check "keep list names the in-use clone" [ "$keep" = "code_sign_clone.KEEP" ]
b=$(module_target_bytes "$keep")
check "sizing leaves the kept clone out ($b)" [ "$b" -ge 1048576 ] && check "sizing counts only one clone ($b)" [ "$b" -lt 2097152 ]
MODULE_KEEP_CMD='printf "%s\n" "$1"'
check "keep command gets MODULE_PATHS as \$1" [ "$(module_keep_list)" = "$ROOT/clones" ]
load_module "$MODULES_DIR/failkeep.sh"
if module_keep_list >/dev/null; then bad "failing keep check must return non-zero"; else ok; fi

# ---- 2. glob entries ----
load_module "$MODULES_DIR/glob.sh"
check "glob entry detected" is_glob_entry "${MODULE_PATHS[0]}"
if is_glob_entry "/a/b*c/d"; then bad "only the last component makes a glob entry"; else ok; fi
b=$(module_target_bytes)
check "glob sizing counts only *.err ($b)" [ "$b" -ge 524288 ] && check "glob sizing skips ibdata1 ($b)" [ "$b" -lt 1048576 ]
check "glob whitelist allows a match" is_whitelisted "$ROOT/db/host.err"
if is_whitelisted "$ROOT/db/ibdata1"; then bad "glob whitelist must reject non-matches"; else ok; fi
if is_whitelisted "$ROOT/db"; then bad "glob whitelist must not allow the parent dir"; else ok; fi

# ---- 3. scan ----
SCAN="$("$SCRIPTS/scan.sh" --json 2>/dev/null)"
line=$(echo "$SCAN" | grep '"module":"keep.sh"')
check "scan marks df-measured size as upper bound" grep -q '"human":"<=' <<<"$line"
check "scan reports measure=df" grep -q '"measure":"df"' <<<"$line"
check "scan skips module whose keep check fails" grep -q '"module":"failkeep.sh".*"reason":"in_use_check_failed"' <<<"$SCAN"
check "scan sizes glob module from *.err only" grep -q '"module":"glob.sh".*"bytes":5[0-9]\{5\},' <<<"$SCAN"

# ---- 4. execute: dry-run first, then for real (fixtures only) ----
DRY_RUN=1 "$SCRIPTS/execute.sh" --dry-run --tier all >/dev/null 2>&1
check "dry-run keeps OLD clone" [ -d "$ROOT/clones/code_sign_clone.OLD" ]
check "dry-run keeps host.err" [ -f "$ROOT/db/host.err" ]

EXEC="$(DRY_RUN=0 "$SCRIPTS/execute.sh" --yes --tier all 2>/dev/null)"
check "execute removes the stale clone" [ ! -e "$ROOT/clones/code_sign_clone.OLD" ]
check "execute keeps the in-use clone" [ -f "$ROOT/clones/code_sign_clone.KEEP/blob" ]
check "execute keeps the clones dir itself" [ -d "$ROOT/clones" ]
check "execute removes *.err" [ ! -e "$ROOT/db/host.err" ]
check "execute leaves database files alone" [ -f "$ROOT/db/ibdata1" ]
check "execute skips module whose keep check fails" [ -f "$ROOT/clones2/code_sign_clone.X/blob" ]
check "execute reports failkeep as skipped" grep -q '"module":"failkeep.sh".*"reason":"in_use_check_failed"' <<<"$EXEC"
check "execute reports measure=df" grep -q '"module":"keep.sh".*"measure":"df"' <<<"$EXEC"
check "execute counts glob removals" grep -q '"module":"glob.sh".*"items":1,' <<<"$EXEC"

# ---- 5. fixed registry rules (real modules) ----
rc=0
(
  unset WHITELIST_FILE MODULES_DIR
  . "$SCRIPTS/lib.sh"; . "$SCRIPTS/lib-registry.sh"
  build_registry
  t() { lookup_path "$1" | cut -d'|' -f1; }
  [[ "$(t /Library/Developer/CoreSimulator/Volumes/iOS_X/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS.simruntime/Contents/Resources/RuntimeRoot/System/Library/PrivateFrameworks)" == "never_touch" ]] || exit 1
  [[ "$(t /Library/Developer/CoreSimulator/Caches/dyld/25D2128)" == "review" ]] || exit 2
  [[ "$(t "$DARWIN_USER_DIR/X/com.google.Chrome.code_sign_clone")" == "auto_safe" ]] || exit 3
  [[ "$(t /usr/local/var/mysql)" == "never_touch" ]] || exit 4
  [[ "$(t "$HOME/Library/Developer/CoreSimulator/Devices/UUID/data/private/var/MobileAsset/AssetsV2")" == "review" ]] || exit 6
  for p in "${REGISTRY_PATH[@]}"; do case "$p" in *'*'*) exit 5 ;; esac; done
) || rc=$?
[[ $rc -eq 0 ]] && ok || bad "registry fixed rules (failed check #$rc)"

# ---- 6. diskmap /Developer/ heuristic only covers ~/Library/Developer ----
DM="$(cd "$(mktemp -d /private/tmp/cmm_diskmap.XXXXXX)" && pwd -P)"
mkdir -p "$DM/Library/Developer/SomeTool/data" "$DM/Developer/myproj/src"
mkblob "$DM/Library/Developer/SomeTool/data/blob" 2048
mkblob "$DM/Developer/myproj/src/blob" 2048
MAP="$(unset WHITELIST_FILE MODULES_DIR; HOME="$DM" "$SCRIPTS/diskmap.sh" "$DM" --threshold 1M --json 2>/dev/null)"
check "~/Library/Developer subtree is auto-safe" grep -q '"tier":"auto_safe".*"path":"'"$DM"'/Library/Developer/SomeTool/data"' <<<"$MAP"
check "~/Developer source tree is not auto-safe" grep -q '"tier":"review".*"path":"'"$DM"'/Developer/myproj/src"' <<<"$MAP"
check "diskmap json description has no name glued on" bash -c '! grep -q "\"description\":\"[^\"]*|" <<<"$1"' _ "$MAP"

rm -rf "$ROOT" "$DM"

echo ""
echo "Results: $PASS passed, $FAIL failed."
[[ $FAIL -eq 0 ]] || exit 1
echo "PASS"
