module("luci.controller.audio_pipeline", package.seeall)

function index()
	entry({"admin", "services", "audio_pipeline"}, cbi("audio_pipeline"), _("音频处理")).leaf = true
end
