# R619AC ImmortalWrt 编译与刷机说明

这个目录用于给 R619AC 编译 ImmortalWrt 固件，默认目标是 64M rootfs/UBI 布局：

```text
p2w_r619ac-64m
```

当前默认代理地址为：

```text
http://192.168.101.18:7897
```

代理、源码分支、设备 Profile、线程数等默认配置都集中在 `.env` 文件里。

## 文件作用

- `Dockerfile`：定义编译环境，安装 OpenWrt/ImmortalWrt 编译所需依赖。
- `.env`：集中保存代理、源码分支、设备 Profile、线程数和额外包配置。
- `docker-compose.yml`：读取 `.env`，启动编译容器，并传入构建参数、运行环境变量和目录挂载。
- `build.sh`：容器内实际执行的自动编译脚本，负责拉源码、更新 feeds、生成配置、下载依赖并编译固件。
- `prepare-image.sh`：删除同名旧镜像，然后单独生产编译环境镜像。
- `compile.sh`：基于已生产的镜像创建临时容器，并自动进入容器执行编译。
- `work/`：编译过程目录，会保存源码、下载缓存和中间文件。
- `output/`：编译完成后的固件输出目录。

## 编译

进入本目录：

```bash
cd r619ac-openwrt-builder
```

先给脚本赋权：

```bash
chmod +x build.sh prepare-image.sh compile.sh
```

第一步，删除同名旧镜像，并单独生产编译环境镜像：

```bash
./prepare-image.sh
```

第二步，基于镜像创建临时容器，并自动进入容器编译：

```bash
./compile.sh
```

等价的原始命令是：

```bash
docker compose build builder
docker compose run --rm builder
```

编译完成后查看输出：

```bash
ls -lh output/
```

要刷入的是类似下面这个文件：

```text
immortalwrt-*-ipq40xx-generic-p2w_r619ac-64m-squashfs-sysupgrade.bin
```

## 刷机前备份

在路由器上先备份当前配置：

```bash
sysupgrade -b /tmp/r619ac-backup.tar.gz
```

把 `/tmp/r619ac-backup.tar.gz` 下载到电脑保存好，然后再把新固件上传到路由器的 `/tmp` 目录。

## 刷机测试

先做兼容性测试：

```bash
sysupgrade -T /tmp/immortalwrt-*-ipq40xx-generic-p2w_r619ac-64m-squashfs-sysupgrade.bin
```

测试通过后再刷入。

## 正式刷入

旧系统是 4.14 内核、R9 系列，和新固件跨度很大，不建议保留旧配置。

使用 `-n` 不保留配置刷入：

```bash
sysupgrade -n /tmp/immortalwrt-*-ipq40xx-generic-p2w_r619ac-64m-squashfs-sysupgrade.bin
```

刷完后重新配置：

- LAN
- WAN
- PPPoE
- syncdial
- mwan3

## 注意事项

- 确认设备确实是 64M rootfs/UBI 布局后再刷 `p2w_r619ac-64m` 固件。
- 刷机前务必保存备份文件到电脑，不要只留在路由器 `/tmp`。
- 如果 `sysupgrade -T` 测试失败，不要继续执行正式刷入命令。
- 如果代理地址、源码分支、编译线程数或额外包变化，优先修改 `.env`。
