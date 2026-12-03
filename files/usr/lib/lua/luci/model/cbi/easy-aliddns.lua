local sys = require 'luci.sys'
local initScript = '/etc/init.d/easy-aliddns'

local map = Map('easy-aliddns', '阿里云动态 DNS', '通过阿里云 DNS API 自动更新 A 记录。')
local section = map:section(TypedSection, 'easy_aliddns')
section.anonymous = true
section.addremove = false

section:tab('basic', '基本设置')
section:tab('log', '运行日志')

local status = section:taboption('basic', DummyValue, '_service_status', '服务运行状态')
status.template = 'easy-aliddns/service-status'
function status.cfgvalue()
    return sys.call(initScript .. ' running >/dev/null 2>&1') == 0
end

local enabled = section:taboption('basic', Flag, '_boot_enabled', '开机启动')
enabled.rmempty = false
enabled.description = '只控制系统开机启动项，不改变当前运行状态。'
function enabled.cfgvalue(self)
    return sys.init.enabled('easy-aliddns') and self.enabled or self.disabled
end
function enabled.write(self, sectionId, value)
    if value == self.enabled then
        sys.init.enable('easy-aliddns')
    else
        sys.init.disable('easy-aliddns')
    end
end

local wanInterface = section:taboption('basic', ListValue, 'wan_interface', 'WAN 接口')
wanInterface.default = 'wan'
wanInterface.rmempty = false
wanInterface.description = '用于读取 IPv4，并在接口上线时触发更新。'
local interfaceNames = {}
map.uci:foreach('network', 'interface', function(network)
    if network['.name'] ~= 'loopback' then
        interfaceNames[#interfaceNames + 1] = network['.name']
    end
end)
table.sort(interfaceNames)
for _, name in ipairs(interfaceNames) do
    wanInterface:value(name)
end

local interval = section:taboption('basic', Value, 'interval', '更新间隔（秒）')
interval.default = '300'
interval.datatype = 'and(uinteger,min(5))'
interval.rmempty = false
interval.description = '最小值为 5 秒。'

local domain = section:taboption('basic', Value, 'domain', '完整域名')
domain.placeholder = 'home.example.com'
domain.rmempty = false

local accessKeyId = section:taboption('basic', Value, 'aliyun_credential_id', 'AccessKey ID')
accessKeyId.rmempty = false

local accessKeySecret = section:taboption('basic', Value, 'aliyun_credential_secret', 'AccessKey Secret')
accessKeySecret.password = true
accessKeySecret.rmempty = false

local actions = section:taboption('basic', DummyValue, '_actions', '手动更新')
actions.template = 'easy-aliddns/actions'

local logs = section:taboption('log', DummyValue, '_logs', '最近日志')
logs.template = 'easy-aliddns/log'

return map
