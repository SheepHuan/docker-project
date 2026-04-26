#!/usr/bin/env bash
set -Eeuo pipefail

trap 'echo "!!! 构建失败：第 ${LINENO} 行命令退出，状态码 $?" >&2' ERR

log() {
  echo
  echo ">>> $*"
}

die() {
  echo
  echo "!!! $*" >&2
  exit 1
}

export HTTP_PROXY="${HTTP_PROXY:-}"
export HTTPS_PROXY="${HTTPS_PROXY:-}"
export http_proxy="${http_proxy:-${HTTP_PROXY}}"
export https_proxy="${https_proxy:-${HTTPS_PROXY}}"
export NO_PROXY="${NO_PROXY:-localhost,127.0.0.1,::1}"
export no_proxy="${no_proxy:-${NO_PROXY}}"

REPO_URL="${REPO_URL:-https://github.com/immortalwrt/immortalwrt.git}"
REPO_BRANCH="${REPO_BRANCH:-openwrt-24.10}"

# 你的 R619AC 当前 rootfs 是 64MiB，默认必须用 64M profile
DEVICE_PROFILE="${DEVICE_PROFILE:-p2w_r619ac-64m}"

JOBS="${JOBS:-$(nproc)}"
EXTRA_PACKAGES="${EXTRA_PACKAGES:-}"

BUILD_DIR="${BUILD_DIR:-/work/openwrt}"
OUTPUT_DIR="${OUTPUT_DIR:-/output}"
DL_DIR="${DL_DIR:-/work/dl}"
CCACHE_DIR="${CCACHE_DIR:-/work/.ccache}"

export CCACHE_DIR

# OpenWrt 不建议 root 编译，所以容器入口先用 root 修权限，再切 builder 用户
if [[ "$(id -u)" == "0" ]]; then
  mkdir -p /work /output "${DL_DIR}" "${CCACHE_DIR}"
  chown -R builder:builder /work /output
  exec sudo -E -H -u builder /usr/local/bin/build-openwrt "$@"
fi

mkdir -p /work "${OUTPUT_DIR}" "${DL_DIR}" "${CCACHE_DIR}"

echo "============================================================"
echo "R619AC ImmortalWrt 自动编译"
echo "------------------------------------------------------------"
echo "源码仓库     : ${REPO_URL}"
echo "源码分支     : ${REPO_BRANCH}"
echo "设备 Profile : ${DEVICE_PROFILE}"
echo "编译线程     : ${JOBS}"
echo "HTTP 代理    : ${HTTP_PROXY}"
echo "HTTPS 代理   : ${HTTPS_PROXY}"
echo "源码目录     : ${BUILD_DIR}"
echo "下载缓存     : ${DL_DIR}"
echo "输出目录     : ${OUTPUT_DIR}"
echo "额外包       : ${EXTRA_PACKAGES:-无}"
echo "============================================================"

if [[ "${DEVICE_PROFILE}" != "p2w_r619ac-64m" ]]; then
  echo
  echo "!!! 警告：你当前机器检测到的是 64MiB rootfs/UBI 布局。"
  echo "!!! 不建议使用 ${DEVICE_PROFILE}。"
  echo "!!! 如果你不是非常确定已经改过 MIBIB / Bootloader，请停止。"
  echo
fi

log "配置 git 代理"
git config --global http.proxy "${HTTP_PROXY}"
git config --global https.proxy "${HTTPS_PROXY}"

log "获取 ImmortalWrt 源码"

if [[ ! -d "${BUILD_DIR}/.git" ]]; then
  rm -rf "${BUILD_DIR}"

  git clone \
    -b "${REPO_BRANCH}" \
    --single-branch \
    --depth=1 \
    --filter=blob:none \
    "${REPO_URL}" \
    "${BUILD_DIR}"
else
  cd "${BUILD_DIR}"

  git remote set-url origin "${REPO_URL}"
  git fetch --depth=1 origin "${REPO_BRANCH}"
  git checkout -B "${REPO_BRANCH}" "origin/${REPO_BRANCH}"
  git reset --hard "origin/${REPO_BRANCH}"

  # 清理上次生成的 feeds / package symlink / patch 结果，但保留 dl 下载缓存
  git clean -ffd -e dl -e .ccache
fi

cd "${BUILD_DIR}"

log "挂载持久化 dl 下载缓存"

if [[ -e "${BUILD_DIR}/dl" && ! -L "${BUILD_DIR}/dl" ]]; then
  mv "${BUILD_DIR}/dl" "${DL_DIR}.backup.$(date +%s)"
fi

ln -sfn "${DL_DIR}" "${BUILD_DIR}/dl"

log "给 R619AC 64M 镜像添加旧 board_name 兼容名"

# 你的旧系统 board_name 是 p2w,r619ac。
# 新源码设备名是 p2w,r619ac-64m。
# 这里给 64M 镜像加 SUPPORTED_DEVICES += p2w,r619ac，
# 尽量避免 sysupgrade -T 提示 Device not supported。
if [[ "${DEVICE_PROFILE}" == "p2w_r619ac-64m" ]]; then
  python3 - <<'PY'
from pathlib import Path

path = Path("target/linux/ipq40xx/image/generic.mk")
if not path.exists():
    raise SystemExit("未找到 target/linux/ipq40xx/image/generic.mk")

text = path.read_text()
device = "define Device/p2w_r619ac-64m"

start = text.find(device)
if start < 0:
    raise SystemExit("未找到 Device/p2w_r619ac-64m，请确认源码分支是否正确")

end = text.find("\nendef", start)
if end < 0:
    raise SystemExit("Device/p2w_r619ac-64m block 不完整")

end = end + len("\nendef")
block = text[start:end]

if "SUPPORTED_DEVICES" in block and "p2w,r619ac" in block:
    print("旧 board_name 兼容名已存在，跳过")
    raise SystemExit(0)

lines = block.splitlines(keepends=True)
inserted = False

for idx, line in enumerate(lines):
    if "DEVICE_VARIANT" in line:
        lines.insert(idx + 1, "\tSUPPORTED_DEVICES += p2w,r619ac\n")
        inserted = True
        break

if not inserted:
    lines.insert(1, "\tSUPPORTED_DEVICES += p2w,r619ac\n")

new_block = "".join(lines)
path.write_text(text[:start] + new_block + text[end:])

print("已添加：SUPPORTED_DEVICES += p2w,r619ac")
PY
fi

log "更新 feeds"
./scripts/feeds update -a

log "安装 feeds"
./scripts/feeds install -a

DEVICE_CONFIG="CONFIG_TARGET_ipq40xx_generic_DEVICE_${DEVICE_PROFILE}"

log "写入 .config"

cat > .config <<EOF
CONFIG_TARGET_ipq40xx=y
CONFIG_TARGET_ipq40xx_generic=y
${DEVICE_CONFIG}=y

CONFIG_CCACHE=y

CONFIG_PACKAGE_luci=y
CONFIG_LUCI_LANG_zh_Hans=y

CONFIG_PACKAGE_kmod-macvlan=y
CONFIG_PACKAGE_ppp=y
CONFIG_PACKAGE_ppp-mod-pppoe=y

CONFIG_PACKAGE_mwan3=y
CONFIG_PACKAGE_luci-app-mwan3=y
CONFIG_PACKAGE_luci-app-syncdial=y

CONFIG_PACKAGE_luci-i18n-mwan3-zh-cn=y
CONFIG_PACKAGE_luci-i18n-syncdial-zh-cn=y
EOF

if [[ -n "${EXTRA_PACKAGES}" ]]; then
  log "写入额外固件包"
  for pkg in ${EXTRA_PACKAGES}; do
    echo "CONFIG_PACKAGE_${pkg}=y" >> .config
  done
fi

log "生成完整配置"
make defconfig

log "检查关键配置是否生效"

REQUIRED_CONFIGS=(
  "CONFIG_TARGET_ipq40xx"
  "CONFIG_TARGET_ipq40xx_generic"
  "${DEVICE_CONFIG}"
  "CONFIG_PACKAGE_luci"
  "CONFIG_PACKAGE_kmod-macvlan"
  "CONFIG_PACKAGE_ppp"
  "CONFIG_PACKAGE_ppp-mod-pppoe"
  "CONFIG_PACKAGE_mwan3"
  "CONFIG_PACKAGE_luci-app-mwan3"
  "CONFIG_PACKAGE_luci-app-syncdial"
)

for cfg in "${REQUIRED_CONFIGS[@]}"; do
  if ! grep -q "^${cfg}=y" .config; then
    die "关键配置未生效：${cfg}"
  fi
done

log "关键配置确认完成"
grep -E "CONFIG_TARGET_ipq40xx|${DEVICE_CONFIG}|CONFIG_PACKAGE_(luci|kmod-macvlan|ppp|ppp-mod-pppoe|mwan3|luci-app-mwan3|luci-app-syncdial)=y" .config || true

log "保存 diffconfig"
./scripts/diffconfig.sh | tee "${OUTPUT_DIR}/r619ac-${DEVICE_PROFILE}.diffconfig" >/dev/null
cp -f .config "${OUTPUT_DIR}/r619ac-${DEVICE_PROFILE}.full.config"

log "下载源码依赖"

DOWNLOAD_OK=0

for attempt in 1 2 3; do
  echo
  echo ">>> make download 尝试 ${attempt}/3"

  if make download -j"${JOBS}" V=s; then
    DOWNLOAD_OK=1
    break
  fi

  echo
  echo "!!! make download 第 ${attempt} 次失败，准备重试"
done

if [[ "${DOWNLOAD_OK}" != "1" ]]; then
  die "依赖下载失败，请检查 .env 中的代理配置是否正常：HTTP_PROXY=${HTTP_PROXY:-未设置}"
fi

find "${DL_DIR}" -type f -size 0 -print -delete || true

log "开始编译固件"

if ! make -j"${JOBS}" V=s; then
  echo
  echo "!!! 并行编译失败，切换到单线程详细日志"
  make -j1 V=s
fi

TARGET_DIR="bin/targets/ipq40xx/generic"

if [[ ! -d "${TARGET_DIR}" ]]; then
  die "未找到目标输出目录：${TARGET_DIR}"
fi

log "复制固件到输出目录"

find "${TARGET_DIR}" -maxdepth 1 -type f \
  \( \
    -name "*${DEVICE_PROFILE}*" \
    -o -name "sha256sums" \
    -o -name "profiles.json" \
  \) \
  -exec cp -v {} "${OUTPUT_DIR}/" \;

SYSUPGRADE_COUNT="$(find "${OUTPUT_DIR}" -maxdepth 1 -type f -name "*${DEVICE_PROFILE}*squashfs-sysupgrade.bin" | wc -l)"

if [[ "${SYSUPGRADE_COUNT}" -eq 0 ]]; then
  die "没有找到 ${DEVICE_PROFILE} 的 sysupgrade.bin，编译可能没有正确产出固件"
fi

echo
echo "============================================================"
echo "编译完成"
echo "------------------------------------------------------------"
echo "输出目录：./output"
echo
echo "建议刷机文件："
find "${OUTPUT_DIR}" -maxdepth 1 -type f -name "*${DEVICE_PROFILE}*squashfs-sysupgrade.bin" -printf "  %f\n"
echo
echo "刷机建议："
echo "  1. 先备份：sysupgrade -b /tmp/r619ac-backup.tar.gz"
echo "  2. 上传固件到 /tmp"
echo "  3. 先测试：sysupgrade -T /tmp/固件名.bin"
echo "  4. 不保留配置刷入：sysupgrade -n /tmp/固件名.bin"
echo "============================================================"
echo

ls -lh "${OUTPUT_DIR}" | sed 's/^/  /'
