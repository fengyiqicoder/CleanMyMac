# Homebrew MySQL writes its server error log as <hostname>.err inside the data directory.
# A crash-looping mysqld (e.g. an old Intel build left behind after moving to Apple Silicon)
# appends to it on every restart — 10.5 GB seen on one Mac.
#
# Only the *.err files are targets (glob entries); the databases next to them are never touched,
# and the whitelist allows nothing else in these directories.

MODULE_NAME="Homebrew MySQL error logs"
MODULE_DESCRIPTION="*.err server logs in the Homebrew MySQL data dir; databases untouched. A crash-looping mysqld can write GBs. Stop it first (brew services stop mysql), or the log regrows and a running mysqld keeps holding the space."
MODULE_RISK="medium"
MODULE_CATEGORY="dev"
MODULE_PATHS=(
  "/usr/local/var/mysql/*.err"
  "/opt/homebrew/var/mysql/*.err"
)
MODULE_NAME_ZH="Homebrew MySQL 错误日志"
MODULE_DESCRIPTION_ZH="Homebrew MySQL 数据目录里的 *.err 服务端日志，只删 .err，数据库文件不动。崩溃循环的 mysqld 能写出几个 GB。先停掉它（brew services stop mysql），否则日志会重新长回来，而且还在运行的 mysqld 会一直占着这部分空间。"
