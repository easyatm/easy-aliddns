# 工作区说明

修改项目功能或结构时，必须同步更新本文件、`README.md` 与相关测试文件。

- `方案规划.md`：当前确定的功能、配置、目标文件结构、打包和验证规则。
- `files/etc/config/easy-aliddns`：UCI 默认配置。
- `files/etc/init.d/easy-aliddns`：procd 定时服务，间隔最小为 5 秒；配置应用触发重载并重启运行中的服务，停止时向运行中的更新或休眠子进程转发信号。
- `files/etc/hotplug.d/iface/99-easy-aliddns`：定时服务运行时，所选 WAN 接口 `ifup` 会触发更新。
- `files/usr/bin/easy-aliddns`：更新时先循环读取所选 WAN 逻辑接口的公网 IPv4（自动排除内网及保留地址，失败每 5 秒重试），取得后记录日志并调用阿里云 DNS API（失败每 5 秒重试，最多 10 次）检查并更新默认线路 A 记录；通过带 PID 存活检查的锁目录防重入并在异常中止后自动恢复，每轮更新首条日志为空格分隔行。
- `files/usr/lib/lua/luci/`：CBI 基本设置与日志页；服务状态旁可立即启停，不修改开机启动项。日志页仅在可见时自动刷新，未聚焦时跟随新日志，日志框按浏览器高度伸缩并预留 LuCI 按钮区。控制器提供受 POST 校验的服务启停，以及后台手动更新、日志读取和清空接口。
- `README.md`：安装、配置、使用和排障说明。
- `tests/`：脚本功能的模拟测试。
- `build-ipk.py`：在 Windows 本机打包 `files/` 为 `luci-app-easy-aliddns` IPK，版本为 `1.0.YYMMDDHHMMSS`；安装脚本保留开机启动项，只重启已运行的服务。
- `.vscode/tasks.json`：VS Code 的“打包 luci-app-easy-aliddns IPK”生成任务定义。
