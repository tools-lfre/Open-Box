#!/bin/sh
# Open-Box 镜像本地修正脚本(仅用于已安装实例的本地部署脚本,不改动二进制与法律文件)。
#
# 发行包内的命令行工具、update.sh、LuCI 视图与 systemd 单元里仍写着上游仓库地址。
# 当原上游仓库不可访问时,这些入口的「检查更新」会失败。本脚本把本机已安装实例中的
# 部署脚本/页面地址指向备份镜像仓库,与 LICENSE 第 2 条「允许为自己的部署修改公开部署
# 脚本和模板」一致;不会改动 bin/openbox-panel、panel/dist 等专有二进制或打包资源。
#
# 用法: sh mirror-fixup.sh [owner/repo]
#  默认目标仓库: tools-lfre/Open-Box
#  可用环境变量 OPENBOX_REPO 覆盖。
set -eu

INSTALL_ROOT="${OPENBOX_INSTALL_ROOT:-/opt/open-box}"
REPO="${1:-${OPENBOX_REPO:-tools-lfre/Open-Box}}"
OLD="liandu2024/Open-Box"

case "$REPO" in
  *[!A-Za-z0-9._/-]*) echo "仓库名非法:$REPO" >&2; exit 1 ;;
esac
[ -d "$INSTALL_ROOT" ] || { echo "未找到安装目录:$INSTALL_ROOT" >&2; exit 1; }

# 只处理部署脚本/页面/单元文件,绝不动 LICENSE / COPYRIGHT.md / PRIVACY.md 与二进制文件
FILES="
update.sh
uninstall.sh
openwrt/bin/open-box
debian/bin/open-box
openwrt/luci/htdocs/luci-static/resources/view/openbox/main.js
debian/systemd/openbox.service
debian/systemd/openbox-panel.service
"

n=0
for rel in $FILES; do
  p="$INSTALL_ROOT/$rel"
  [ -f "$p" ] || continue
  if grep -q "$OLD" "$p" 2>/dev/null; then
    sed -i "s|$OLD|$REPO|g" "$p" 2>/dev/null || { echo "修改失败:$p" >&2; exit 1; }
    echo "已更新:$p"
    n=$((n + 1))
  fi
done
echo "完成:共更新 $n 个本机部署文件,仓库地址 → $REPO"
