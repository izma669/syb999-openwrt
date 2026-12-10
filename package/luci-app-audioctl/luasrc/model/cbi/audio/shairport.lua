local m = Map("shairport-sync", translate("AirPlay 接收"),
	translate("iPhone / iTunes 通过 AirPlay 推送到本机声卡（QCA AP123 AK4430）。"))

local s = m:section(NamedSection, "shairport_sync", "shairport-sync", translate("AirPlay 服务"))
s.addremove = false
s.anonymous = true

local o = s:option(Flag, "enabled", translate("启用"))
o.default = "1"
o.rmempty = false

o = s:option(Value, "name", translate("显示名称"))
o.placeholder = "PISEN WPR003N"
o.rmempty = true

o = s:option(Value, "alsa_output_device", translate("ALSA 输出设备"))
o.placeholder = "default"
o.default = "default"
o.rmempty = true

o = s:option(Value, "password", translate("密码（留空不加密）"))
o.password = true
o.rmempty = true

o = s:option(ListValue, "log_verbosity", translate("日志级别"))
o:value("", translate("默认"))
o:value("0", "0")
o:value("1", "1")
o:value("2", "2")
o:value("3", "3")
o.rmempty = true

local st = s:option(DummyValue, "_status", translate("运行状态"))
st.rawhtml = true
function st.cfgvalue(self, section)
	local pid = luci.sys.exec("pidof shairport-sync 2>/dev/null"):gsub("%s+$", "")
	if pid ~= "" then
		return '<span style="color:#1a7f37;font-weight:bold;">运行中 (PID ' .. pid .. ')</span>'
	end
	return '<span style="color:#c00;font-weight:bold;">未运行</span>'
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
local btn = s:option(Button, "_restart", translate("重启服务"))
btn.inputstyle = "reload"
function btn.write(self, section)
	luci.sys.call("/etc/init.d/shairport-sync restart >/dev/null 2>&1")
	luci.http.redirect(luci.dispatcher.build_url("admin", "services", "shairport"))
end

function m.on_after_commit(self)
	luci.sys.call("/etc/init.d/shairport-sync restart >/dev/null 2>&1")
end

return m

