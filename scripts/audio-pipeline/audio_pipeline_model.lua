local m, s, o

m = Map("audio_pipeline", translate("音频处理"),
	translate("多路音源会先用 SoX rate -v 统一采样，再混合成一条固定格式的流。客户端只需要连接 Snapserver 的 default 流，不需要手动切源。"))

s = m:section(NamedSection, "main", "pipeline", translate("处理链"))
s.anonymous = true

local back = s:option(DummyValue, "_back", "")
back.rawhtml = true
function back.cfgvalue(self, section)
	return '<a class="cbi-button" href="' .. luci.dispatcher.build_url("admin", "services", "snapcast") .. '">← 返回 Snapcast 服务端</a>'
end

o = s:option(Flag, "enabled", translate("启用音频处理"))
o.default = "0"
o.rmempty = false
o.description = translate("启用后 Snapserver 会切换为单流 default，输入由下面的音频处理链提供。")

o = s:option(ListValue, "rate", translate("输出采样率"))
o:value("44100", "44100 Hz")
o:value("48000", "48000 Hz")
o:value("96000", "96000 Hz")
o.default = "44100"
o.rmempty = false
o.description = translate("所有输入都会用 SoXR 重采样到这个采样率。")

o = s:option(Flag, "normalize", translate("混音自动归一化"))
o.default = "0"
o.rmempty = false
o.description = translate("多路同时出声时防止削波；单路播放会略微降低音量。")

local function source_section(title, prefix, default_path, default_rate)
	local sec = m:section(NamedSection, "main", "pipeline", title)
	sec.anonymous = true
	local e = sec:option(Flag, prefix .. "_enabled", translate("启用"))
	e.default = prefix == "owntone" and "1" or "0"
	e.rmempty = false
	local p = sec:option(Value, prefix .. "_path", translate("输入 FIFO"))
	p.default = default_path
	p.rmempty = true
	p.placeholder = default_path
	local r = sec:option(Value, prefix .. "_rate", translate("输入采样率"))
	r.default = default_rate
	r.datatype = "uinteger"
	r.rmempty = false
	return sec
end

source_section(translate("Owntone / 本地音源"), "owntone", "/tmp/snapfifo", "44100")
source_section(translate("AirPlay 2"), "airplay", "/tmp/snapfifo_airplay", "44100")
source_section(translate("GMediaRender / DLNA"), "dlna", "/tmp/snapfifo_dlna", "44100")

o = s:option(DummyValue, "_status", translate("运行状态"))
o.rawhtml = true
function o.cfgvalue(self, section)
	local running = luci.sys.call("pgrep -f 'ffmpeg .*snapfifo_pipeline' >/dev/null 2>&1") == 0
	local out = luci.sys.exec("cat /tmp/audio_pipeline.log 2>/dev/null | tail -n 6") or ""
	local html = '<div style="line-height:1.8;">'
	html = html .. '<div>' .. translate("处理进程") .. ': <b style="color:' .. (running and "#1a7f37" or "#c00") .. '">' .. (running and translate("运行中") or translate("未运行")) .. '</b></div>'
	html = html .. '<pre style="max-height:140px;overflow:auto;background:#f7f7f7;padding:8px;font-size:12px;">' .. luci.util.pcdata(out) .. '</pre>'
	html = html .. '</div>'
	return html
end

function m.on_commit(self)
	luci.sys.call("/usr/bin/audio_pipeline.sh apply >/tmp/audio_pipeline_apply.log 2>&1 &")
end

return m
