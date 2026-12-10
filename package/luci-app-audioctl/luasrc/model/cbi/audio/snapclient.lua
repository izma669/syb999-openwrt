local m = Map("snapclient", translate("Snapcast 客户端"),
	translate("从 Snapcast 服务器接收同步音频，输出到本机声卡。"))

local s = m:section(NamedSection, "main", "snapclient", translate("Snapcast 客户端"))
s.addremove = false
s.anonymous = true

local o = s:option(Flag, "enabled", translate("启用"))
o.default = "1"
o.rmempty = false

o = s:option(Value, "server", translate("服务器地址"))
o.placeholder = "192.168.0.254"
o.rmempty = true

o = s:option(Value, "port", translate("端口"))
o.default = "1704"
o.datatype = "port"
o.rmempty = true

o = s:option(Value, "soundcard", translate("ALSA 输出设备"))
o.placeholder = "default"
o.default = "default"
o.rmempty = true

o = s:option(ListValue, "logs", translate("日志级别"))
o:value("error", "error")
o:value("warning", "warning")
o:value("notice", "notice")
o:value("info", "info")
o:value("debug", "debug")
o.default = "notice"
o.rmempty = true

local st = s:option(DummyValue, "_status", translate("运行状态"))
st.rawhtml = true
function st.cfgvalue(self, section)
	local pid = luci.sys.exec("pidof snapclient 2>/dev/null"):gsub("%s+$", "")
	if pid ~= "" then
		return '<span style="color:#1a7f37;font-weight:bold;">运行中 (PID ' .. pid .. ')</span>'
	end
	return '<span style="color:#c00;font-weight:bold;">未运行</span>'
end

local info = s:option(DummyValue, "_info", translate("实时信息"))
info.rawhtml = true
function info.cfgvalue(self, section)
	local log = luci.sys.exec("logread 2>/dev/null | grep -a snapclient | tail -n 60")

	local function esc(v)
		if not v then return "-" end
		v = tostring(v)
		v = v:gsub("&", "&amp;")
		v = v:gsub("<", "&lt;")
		v = v:gsub(">", "&gt;")
		return v
	end

	local conn = log:match("Connected to ([%w%.%-]+)")
	local codec, fmt = log:match("Codec: ([%w]+), sampleformat: ([-%w:]+)")
	local buf, lat, vol, mute = log:match("buffer: (%d+), latency: (%d+), volume: (%d+), muted: (%d+)")
	local pcm, rate, ch = log:match("PCM name: ([^,]+), sample rate: (%d+) Hz, channels: (%d+)")
	local diff = log:match("diff to server %[ms%]: ([-%d%.eE+]+)")

	local state = "等待音频流"
	if log:find("First chunk", 1, true) or log:find("Sampleformat:", 1, true) then
		state = "已连接 / 收流中"
	end
	if log:find("No chunk received", 1, true) then
		state = "已连接 / 暂无数据"
	end

	local snd = "-"
	if pcm then
		snd = string.format("%s, %s Hz, %s ch", pcm, rate, ch)
	end

	local srv = "-"
	if conn then
		srv = string.format("%s:%s", conn, luci.sys.exec("uci -q get snapclient.main.port"):gsub("%s+$", ""))
	end

	local srvset = "-"
	if buf then
		srvset = string.format("buffer %sms / latency %sms / volume %s%% / %s",
			buf, lat, vol, mute == "1" and "静音" or "未静音")
	end

	local rows = {
		{ "连接状态", state },
		{ "服务器", srv },
		{ "音频编码", codec and string.format("%s %s", codec, fmt or "") or "-" },
		{ "服务器参数", srvset },
		{ "ALSA 输出", snd },
		{ "时钟差", diff and (diff .. " ms") or "-" },
	}

	local html = '<table class="table" style="width:100%;">'
	for _, r in ipairs(rows) do
		html = html .. string.format(
			'<tr><td style="width:30%%;color:#666;">%s</td><td>%s</td></tr>',
			esc(r[1]), esc(r[2]))
	end
	html = html .. '</table>'

	local tail = luci.sys.exec("logread 2>/dev/null | grep -a snapclient | tail -n 4")
	if tail and tail ~= "" then
		html = html .. '<pre style="margin-top:6px;white-space:pre-wrap;font-size:11px;color:#555;">'
			.. esc(tail) .. '</pre>'
	end

	return html
end

local vol = s:option(DummyValue, "_hwvol", translate("硬件音量"))
vol.rawhtml = true
function vol.cfgvalue(self, section)
	local cur = luci.sys.exec("amixer -c 0 cget numid=1 2>/dev/null"):match("values=(%d+)") or "15"
	local html =
		'<div style="display:flex;align-items:center;gap:10px;">' ..
		'<input id="hwvol" type="range" min="0" max="15" step="1" value="' .. cur .. '" style="width:260px;" oninput="hwvolSet(this.value)">' ..
		'<span id="hwvolv" style="min-width:3em;font-weight:bold;">' .. cur .. '</span>' ..
		'<span style="color:#888;font-size:12px;">0-15 硬件 Master</span>' ..
		'</div>' ..
		'<script>' ..
		'function hwvolSet(v){' ..
		'document.getElementById("hwvolv").textContent=v;' ..
		'var p=location.pathname;var i=p.indexOf("/admin/");var b=i>=0?p.substring(0,i):"";' ..
		'fetch(b+"/admin/services/audioctl_volume?v="+encodeURIComponent(v),{credentials:"same-origin"});' ..
		'}' ..
		'</script>'
	return html
end
local rf = s:option(Button, "_refresh", translate("刷新状态"))
rf.inputstyle = "apply"
function rf.write(self, section)
	luci.http.redirect(luci.dispatcher.build_url("admin", "services", "snapclient"))
end

local btn = s:option(Button, "_restart", translate("重启服务"))
btn.inputstyle = "reload"
function btn.write(self, section)
	luci.sys.call("/etc/init.d/snapclient restart >/dev/null 2>&1")
	luci.http.redirect(luci.dispatcher.build_url("admin", "services", "snapclient"))
end

function m.on_after_commit(self)
	luci.sys.call("/etc/init.d/snapclient restart >/dev/null 2>&1")
end

return m

