# easy-aliddns

用于 OpenWrt 的阿里云动态 DNS 扩展。使用 POSIX Shell 调用阿里云 DNS API 更新 IPv4 A 记录，并提供 LuCI 管理页面。

## 功能

- 固定周期、WAN 接口 `ifup` 和命令行手动触发更新。
- 从所选 WAN 逻辑接口读取 IPv4。
- IP 未变化时不调用更新接口。
- HTTP 请求失败时自动每隔 5 秒重试，最多尝试 3 次，适配 WAN 拨号刚完成但外网尚未就绪的情况。
- LuCI 分为“基本设置”和“运行日志”；服务、网络和 DNS 解析配置都在“基本设置”中。日志读取和立即更新不会提交表单。
- 打开“运行日志”时自动刷新，停留期间每 3 秒检查一次。焦点离开日志框后，有新日志时自动滚到底部；焦点在框内时保留滚动位置和选区。仍可手动刷新或清空日志。
- 日志框随浏览器可用高度调整，为 LuCI 的“保存并应用 / 保存 / 复位”按钮区预留空间。
- 每条日志独占一行，使用 `YYYY-MM-DD HH:MM:SS` 精确记录到秒，并保存在内存中的专用日志文件，读取不会扫描系统日志。

## 安装

将生成的 `luci-app-easy-aliddns-1.0.YYMMDDHHMMSS.ipk` 上传至路由器后安装。安装完成后进入 LuCI 的“服务 → 阿里云动态 DNS”配置。

## 配置

1. 填写阿里云 AccessKey ID、AccessKey Secret 与完整域名，例如 `home.example.com`。凭据字段使用独立配置标识，避免被浏览器识别为登录账号和密码。
2. 从下拉框选择 WAN 逻辑接口（通常为 `wan`），它同时用于读取 IPv4 和触发接口上线更新。
3. 填写更新间隔（最小 5 秒）并点击“保存并应用”。正在运行的服务会自动重启，立即按新配置检查一次。
4. “开机启动”只控制系统启动项。“服务运行状态”旁的“启动 / 停止”按钮立即控制当前服务，不保存表单，也不改变开机启动项。

## 手动更新与日志

- 命令行更新：`/usr/bin/easy-aliddns update`
- 查询日志：`cat /tmp/easy-aliddns.log`；每轮更新以一条带时间戳的空格日志分隔。日志也会写入系统日志，可使用 `logread | grep easy-aliddns` 查询。

更新前会精确匹配完整域名对应的默认线路 A 记录，再比较当前 IP。若记录不存在，程序仅写日志并退出，不自动创建记录；不会误用同一根域名下其他主机记录。

## 打包

### 在 OpenWrt 源码树中

将本目录放入 OpenWrt 的 `package/easy-aliddns`，选择软件包后构建。软件包名为 `luci-app-easy-aliddns`，版本格式为 `1.0.YYMMDDHHMMSS`。

### 在本机 VS Code 中打包

在 VS Code 中执行“任务：运行生成任务”，选择“打包 luci-app-easy-aliddns IPK”。任务会在本机执行 `build-ipk.py`，将整个 `files/` 目录按其目标安装路径打入 `dist/luci-app-easy-aliddns-1.0.YYMMDDHHMMSS.ipk`，不需要 OpenWrt SDK、`ipkg-build` 或路由器环境。

安装新包时使用 `opkg install --force-reinstall /路径/luci-app-easy-aliddns-1.0.YYMMDDHHMMSS.ipk`。

## 注意事项

- 初版仅更新 IPv4 A 记录。
- 完整域名当前按第一个点拆分主机记录与根域名，适用于如 `home.example.com` 的常见形式。
- AccessKey Secret 不会写入系统日志。
- 详细日志会记录配置状态、IP 来源、域名拆分、记录 ID、HTTP 客户端、退出码、错误输出、阿里云错误码、错误信息、请求 ID、原始参数、规范化参数、待签名字符串、签名与完整请求地址；不会记录 AccessKey Secret。
- API 签名参数以 BusyBox `tr` 和 `sed` 拼接，避免设备环境中 `paste` 参数兼容性造成空请求参数。
- HTTP 客户端即使因 API 的 4xx/5xx 返回非零状态，也会先将响应写入临时文件、记录响应正文并回传给 API 错误解析逻辑。
- 传输层失败（例如拨号后短暂无法建立外网连接）会自动重试；每次尝试均会记录次数、退出码和等待时间。阿里云已返回的 4xx/5xx 也会按相同规则重试，最终仍保留响应正文供排障。
- 当根域名存在多个 A 记录时，程序按主机记录、`A` 类型和 `default` 解析线路筛选目标记录，避免更新到列表中的第一条无关记录。
