#!/bin/sh
# Open-Box 低存储设备一键安装(适用于 /overlay 约 40MB、/tmp tmpfs 180MB+ 的 OpenWrt/LibWrt)
# 思路:精简包(排除可选 mihomo 内核,32.3MB)持久保存在 /overlay;运行目录放 /tmp(tmpfs,解压 76.4MB);
# 配置目录软链回 /overlay;开机由 /etc/init.d/openbox-ramrestore 自动恢复。
set -eu

REPO="${OPENBOX_REPO:-tools-lfre/Open-Box}"
TAG="${OPENBOX_INSTALL_VERSION:-v0.1.526}"
MIRROR="${OPENBOX_MIRROR_PREFIX:-https://gh-proxy.com}"
PKG="open-box-${TAG}-linux-arm64-slim.tar.gz"
PERSIST_DIR="/overlay/open-box-low"

if [ "$TAG" != "v0.1.526" ]; then
  echo "[open-box-low] 精简包目前仅提供 v0.1.526,当前指定:$TAG" >&2
  exit 1
fi

fetch() {
  _url="$1"; _out="$2"
  if curl -fsSL --retry 2 --connect-timeout 15 -o "$_out" "$MIRROR/$_url" 2>/dev/null; then
    return 0
  fi
  curl -fsSL --retry 2 --connect-timeout 15 -o "$_out" "$_url"
}

BASEURL="https://github.com/$REPO/releases/download/$TAG"
mkdir -p "$PERSIST_DIR"

echo "[open-box-low] 下载精简包 $PKG (约 32.3MB,仅排除可选 mihomo 内核)..."
fetch "$BASEURL/$PKG" "$PERSIST_DIR/$PKG" || { echo "[open-box-low] 下载失败,请检查镜像或网络" >&2; exit 1; }
echo "[open-box-low] 下载校验文件..."
fetch "$BASEURL/$PKG.sha256" "$PERSIST_DIR/$PKG.sha256" || { echo "[open-box-low] 下载校验文件失败" >&2; exit 1; }
( cd "$PERSIST_DIR" && sha256sum -c "$PKG.sha256" ) || { echo "[open-box-low] SHA256 校验失败,已中止" >&2; exit 1; }

echo "[open-box-low] 配置 /tmp 运行目录与持久配置目录..."
mkdir -p /tmp/open-box "$PERSIST_DIR/data"
[ -e /tmp/open-box/data ] || ln -s "$PERSIST_DIR/data" /tmp/open-box/data
if [ -L /opt/open-box ]; then
  :
elif [ -d /opt/open-box ]; then
  rmdir /opt/open-box 2>/dev/null || { echo "[open-box-low] /opt/open-box 非空,请先检查残留" >&2; exit 1; }
fi
[ -e /opt/open-box ] || ln -s /tmp/open-box /opt/open-box

echo "[open-box-low] 获取自有镜像的补丁版安装脚本..."
fetch "https://raw.githubusercontent.com/$REPO/main/scripts/install.sh" /tmp/open-box-install.sh || { echo "[open-box-low] 获取安装脚本失败" >&2; exit 1; }
sh -n /tmp/open-box-install.sh || { echo "[open-box-low] 安装脚本语法异常" >&2; exit 1; }

echo "[open-box-low] 开始离线包安装(运行目录在 /tmp,不占用 /overlay)..."
OPENBOX_TMPDIR=/tmp OPENBOX_HW_WARN_WAIT=0 \
  sh /tmp/open-box-install.sh --file "$PERSIST_DIR/$PKG"

echo "[open-box-low] 配置开机自动恢复..."
cat > /etc/init.d/openbox-ramrestore <<'EOF'
#!/bin/sh /etc/rc.common
# 开机把持久保存在 /overlay 的 Open-Box 精简包恢复到 /tmp(tmpfs)
START=90
STOP=10
start() {
  mkdir -p /tmp/open-box /overlay/open-box-low/data
  [ -e /tmp/open-box/data ] || ln -s /overlay/open-box-low/data /tmp/open-box/data
  [ -f /overlay/open-box-low/open-box-v0.1.526-linux-arm64-slim.tar.gz ] || return 0
  tar -xzf /overlay/open-box-low/open-box-v0.1.526-linux-arm64-slim.tar.gz -C /tmp/open-box
  for _f in update.sh uninstall.sh openwrt/bin/open-box debian/bin/open-box \
            openwrt/luci/htdocs/luci-static/resources/view/openbox/main.js \
            debian/systemd/openbox.service debian/systemd/openbox-panel.service; do
    [ -f "/tmp/open-box/$_f" ] && sed -i 's|liandu2024/Open-Box|tools-lfre/Open-Box|g' "/tmp/open-box/$_f" 2>/dev/null || true
  done
}
EOF
chmod +x /etc/init.d/openbox-ramrestore
/etc/init.d/openbox-ramrestore enable

echo "[open-box-low] 完成。面板地址: http://<路由器IP>:3036"
echo "[open-box-low] 注意:运行目录在内存盘,重启后由 openbox-ramrestore 自动恢复;配置保存在 /overlay/open-box-low/data。请勿使用面板一键升级(会下载完整包导致空间不足)。"
