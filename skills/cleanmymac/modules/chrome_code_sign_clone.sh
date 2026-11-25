# At launch Chrome clones its whole app bundle to
#   $(getconf DARWIN_USER_CACHE_DIR)/../X/com.google.Chrome.code_sign_clone/code_sign_clone.XXXXXX
# so its helpers keep a valid code signature if Chrome.app is updated while running. Stale clones
# are not always removed and pile up (19 seen on one Mac).
#
# Size caveat: clones of the same Chrome version share APFS data blocks, but du counts every copy
# in full. Measured: du showed 33 GB, deleting freed 4.2 GB. Scan therefore shows du as an upper
# bound ("<=X") and execute reports freed space as the df delta (MODULE_MEASURE=df).
#
# The clone a running Chrome uses shows up in lsof and is kept. If Chrome is running but no clone
# is visible there, the module is skipped rather than guessing.

MODULE_NAME="Chrome code-sign clones"
MODULE_DESCRIPTION="Stale Chrome.app clones from past launches; du overstates (APFS clones share blocks: 33 GB by du freed 4.2 GB), so freed space is measured by df. The clone a running Chrome uses (seen in lsof) is kept; Chrome makes a new one at next launch."
MODULE_RISK="low"
MODULE_CATEGORY="browser"
# $DARWIN_USER_DIR (lib.sh) = parent of `getconf DARWIN_USER_CACHE_DIR`, /var symlink resolved.
MODULE_PATHS=("$DARWIN_USER_DIR/X/com.google.Chrome.code_sign_clone")
MODULE_KEEP_CMD='in_use=$(/usr/sbin/lsof -nP -Fn 2>/dev/null | grep -oE "code_sign_clone\.[A-Za-z0-9_]+" | sort -u)
if [ -n "$in_use" ]; then printf "%s\n" "$in_use"; exit 0; fi
/usr/bin/pgrep -x "Google Chrome" >/dev/null 2>&1 && exit 1
exit 0'
MODULE_MEASURE="df"
MODULE_NOTES="Size is a du upper bound; real reclaim is usually far smaller (shared APFS blocks)."
MODULE_NAME_ZH="Chrome 代码签名克隆"
MODULE_DESCRIPTION_ZH="Chrome 启动时克隆到临时目录的整份 Chrome.app，旧克隆会越攒越多。同一版本的多份克隆共用 APFS 数据块，du 严重高估（实测 du 显示 33 GB，实际只腾出 4.2 GB），所以腾出的空间按删除前后 df 的差值算。正在运行的 Chrome 用的那份（lsof 里能看到）会保留，下次启动会再生成。"
