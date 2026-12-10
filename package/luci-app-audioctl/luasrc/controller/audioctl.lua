module("luci.controller.audioctl", package.seeall)

function index()
	entry({"admin", "services", "shairport"}, cbi("audio/shairport"), "AirPlay 接收").leaf = true
	entry({"admin", "services", "snapclient"}, cbi("audio/snapclient"), "Snapcast 客户端").leaf = true
	entry({"admin", "services", "audioctl_volume"}, call("volume"), nil).leaf = true
end

function volume()
	local v = tonumber(luci.http.formvalue("v")) or 15
	v = math.floor(v)
	if v < 0 then v = 0 end
	if v > 15 then v = 15 end
	luci.sys.call(string.format("amixer -c 0 cset numid=1 %d,%d >/dev/null 2>&1", v, v))
	luci.sys.call("amixer -c 0 cset numid=2 on,on >/dev/null 2>&1")
	luci.http.prepare_content("text/plain")
	luci.http.write("ok " .. v)
end

