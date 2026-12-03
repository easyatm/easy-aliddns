module('luci.controller.easy-aliddns', package.seeall)

function index()
    if not nixio.fs.access('/etc/config/easy-aliddns') then
        return
    end

    local page = entry({'admin', 'services', 'easy-aliddns'}, cbi('easy-aliddns'), _('阿里云动态 DNS'), 90)
    page.dependent = true

    local servicePage = entry({'admin', 'services', 'easy-aliddns', 'service_action'}, post('serviceAction'))
    servicePage.leaf = true

    local updatePage = entry({'admin', 'services', 'easy-aliddns', 'run_update'}, call('runUpdate'))
    updatePage.leaf = true

    local logPage = entry({'admin', 'services', 'easy-aliddns', 'get_logs'}, call('getLogs'))
    logPage.leaf = true

    local clearLogPage = entry({'admin', 'services', 'easy-aliddns', 'clear_logs'}, call('clearLogs'))
    clearLogPage.leaf = true
end

local function readApplicationLogs()
    local fs = require 'nixio.fs'
    local content = fs.readfile('/tmp/easy-aliddns.log') or ''
    local lines = {}

    for line in content:gmatch('[^\n]+') do
        lines[#lines + 1] = line
        if #lines > 200 then
            table.remove(lines, 1)
        end
    end

    return table.concat(lines, '\n')
end

function serviceAction()
    local http = require 'luci.http'
    local jsonc = require 'luci.jsonc'
    local sys = require 'luci.sys'
    local action = http.formvalue('action')
    local initScript = '/etc/init.d/easy-aliddns'
    if action ~= 'start' and action ~= 'stop' then
        http.status(400, 'Bad Request')
        return
    end

    local status = sys.call(initScript .. ' ' .. action .. ' >/dev/null 2>&1')
    local running = sys.call(initScript .. ' running >/dev/null 2>&1') == 0
    http.prepare_content('application/json')
    http.write(jsonc.stringify({
        running = running,
        success = status == 0 and running == (action == 'start')
    }))
end

function runUpdate()
    local http = require 'luci.http'
    local jsonc = require 'luci.jsonc'
    local sys = require 'luci.sys'
    -- 后台触发更新，避免无 WAN IP 等待或多次重试阻塞 LuCI 请求超时
    local status = sys.call('/usr/bin/easy-aliddns update >/dev/null 2>&1 &')

    http.prepare_content('application/json')
    http.write(jsonc.stringify({
        success = status == 0,
        result = status == 0 and '已触发更新任务，请在运行日志中查看结果。' or '触发更新任务失败，请查看运行日志。'
    }))
end

function getLogs()
    local http = require 'luci.http'
    local jsonc = require 'luci.jsonc'

    http.prepare_content('application/json')
    http.write(jsonc.stringify({
        logs = readApplicationLogs()
    }))
end

function clearLogs()
    local http = require 'luci.http'
    local jsonc = require 'luci.jsonc'
    local fs = require 'nixio.fs'
    local success = fs.writefile('/tmp/easy-aliddns.log', '')

    http.prepare_content('application/json')
    http.write(jsonc.stringify({
        success = success and true or false,
        result = success and '运行日志已清空。' or '清空运行日志失败。'
    }))
end
