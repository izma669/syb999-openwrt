module("luci.controller.audioctl", package.seeall)

function index()
	entry({"admin", "services", "snapclient"}, cbi("audio/snapclient"), "Snapcast 客户端").leaf = true
	entry({"admin", "services", "audioctl_volume"}, call("volume"), nil).leaf = true
	entry({"admin", "services", "audioctl_snapvol"}, call("snapvol"), nil).leaf = true
	entry({"admin", "services", "audioctl_ping"}, call("ping"), nil).leaf = true
	entry({"admin", "services", "audioctl_snapinfo"}, call("snapinfo"), nil).leaf = true
	entry({"admin", "services", "audioctl_volstatus"}, call("volstatus"), nil).leaf = true
	entry({"admin", "services", "audioctl_hwcap"}, call("hwcap"), nil).leaf = true
end

function hwcap()
	local sys = require "luci.sys"
	sys.call("/etc/init.d/snapclient stop >/dev/null 2>&1")
	sys.call("/etc/init.d/shairport-sync stop >/dev/null 2>&1")
	sys.call("sleep 1")
	local out = sys.exec("aplay -D hw:0,0 --dump-hw-params -d 1 /dev/zero 2>&1") or ""
	sys.call("/etc/init.d/snapclient start >/dev/null 2>&1")
	sys.call("/etc/init.d/shairport-sync start >/dev/null 2>&1")
	luci.http.prepare_content("text/plain")
	luci.http.write(out)
end

function snapinfo()
	local sys = require "luci.sys"
	local function last(pat)
		return sys.exec("logread 2>/dev/null | grep -a '" .. pat .. "' | tail -n1") or ""
	end
	local l, codec, fmt, pcm, rate, ch, stream, buf, lat, vol, mute
	l = last("Codec:")
	if l ~= "" then codec, fmt = l:match("Codec: ([%w]+), sampleformat: ([-%w:]+)") end
	l = last("PCM name")
	if l ~= "" then pcm, rate, ch = l:match("PCM name: (.-), sample rate: (%d+) Hz, channels: (%d+)") end
	l = last("STREAM")
	if l ~= "" then stream = l:match('"STREAM":"([^"]+)"') end
	l = last("ServerSettings")
	if l ~= "" then buf, lat, vol, mute = l:match("buffer: (%d+), latency: (%d+), volume: (%d+), muted: (%d+)") end
	local log = sys.exec("logread 2>/dev/null | grep -a snapclient | tail -n 20") or ""
	local state = "等待音频流"
	for line in log:gmatch("[^\r\n]+") do
		if line:find("No chunk received", 1, true) then
			state = "已连接 / 暂无数据"
		elseif line:find("XRUN", 1, true) or line:find("Not enough frames", 1, true) or line:find("Failed to get chunk", 1, true) then
			state = "已连接 / 数据断续"
		elseif line:find("First chunk", 1, true) or line:find("Sampleformat:", 1, true) then
			state = "已连接 / 收流中"
		end
	end
	luci.http.prepare_content("application/json")
	luci.http.write_json({
		codec = codec, fmt = fmt, pcm = pcm, rate = rate, ch = ch,
		stream = stream, buf = buf, lat = lat, vol = vol, mute = mute,
		state = state,
	})
end

function volstatus()
	local fs = require "nixio.fs"
	local txt = fs.readfile("/tmp/airplay_volume") or ""
	local p, db = txt:match("^(%d+)%s+([-%d%.]+)")
	local out = luci.sys.exec("amixer -c 0 sget 'Master' 2>/dev/null")
	local cur = out:match("Front Left: Playback (%d+)") or out:match("Mono: Playback (%d+)") or "15"
	luci.http.prepare_content("text/plain")
	luci.http.write((p or "-") .. "|" .. (db or "-") .. "|" .. cur)
end

function ping()
	local host = luci.http.formvalue("host") or "192.168.0.254"
	if not host:match("^[%d%.]+$") then host = "192.168.0.254" end
	local out = luci.sys.exec("ping -c 3 -W 1 " .. host .. " 2>/dev/null") or ""
	local avg = out:match("= [%d%.]+/([%d%.]+)/")
	local one = out:match("time=([%d%.]+)")
	local loss = out:match("([%d]+)%% packet loss")
	luci.http.prepare_content("text/plain")
	luci.http.write((avg or one or "-") .. "|" .. (loss or "-"))
end

function volume()
	local v = tonumber(luci.http.formvalue("v")) or 15
	v = math.floor(v)
	if v < 0 then v = 0 end
	if v > 15 then v = 15 end
	luci.sys.call("amixer -c 0 sset 'Master' " .. v .. " >/dev/null 2>&1")
	luci.sys.call("amixer -c 0 sset 'Master' on >/dev/null 2>&1")
	luci.http.prepare_content("text/plain")
	luci.http.write("ok " .. v)
end

function snapvol()
	local v = tonumber(luci.http.formvalue("v")) or 100
	v = math.floor(v)
	if v < 0 then v = 0 end
	if v > 100 then v = 100 end
	local body = string.format(
		'{"id":1,"jsonrpc":"2.0","method":"Client.SetVolume","params":{"id":"3c:40:4f:07:bb:dd","volume":{"percent":%d,"muted":false}}}',
		v)
	luci.sys.call("wget -q -O /dev/null --post-data='" .. body .. "' http://192.168.0.254:1780/jsonrpc 2>/dev/null")
	luci.http.prepare_content("text/plain")
	luci.http.write("ok " .. v)
end
