package com.diangong.app

import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/// 原生 TTS 通道（懒人听题）：系统 TextToSpeech 朗读题目与解析，
/// 不引入第三方语音 SDK。无可用语音引擎时回传错误，App 侧如实提示。
class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingResult: MethodChannel.Result? = null
    private var pendingText: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "diangong/tts")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val text = call.argument<String>("text")?.trim().orEmpty()
                        if (text.isEmpty()) {
                            result.error("EMPTY", "朗读内容为空", null)
                        } else {
                            speak(text, result)
                        }
                    }
                    "stop" -> {
                        tts?.stop()
                        result.success(true)
                    }
                    "available" -> result.success(ttsReady)
                    else -> result.notImplemented()
                }
            }
    }

    private fun speak(text: String, result: MethodChannel.Result) {
        val engine = tts
        if (engine == null) {
            // 首次调用才初始化引擎，初始化完成后朗读待读文本。
            pendingResult = result
            pendingText = text
            tts = TextToSpeech(applicationContext, this)
            return
        }
        if (!ttsReady) {
            pendingResult = result
            pendingText = text
            return
        }
        doSpeak(engine, text, result)
    }

    private fun doSpeak(engine: TextToSpeech, text: String, result: MethodChannel.Result) {
        val code = engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "diangong-listen")
        if (code == TextToSpeech.SUCCESS) {
            result.success(true)
        } else {
            result.error("SPEAK_FAILED", "语音朗读启动失败", null)
        }
    }

    override fun onInit(status: Int) {
        val engine = tts
        val result = pendingResult
        val text = pendingText
        pendingResult = null
        pendingText = null
        if (status != TextToSpeech.SUCCESS || engine == null) {
            ttsReady = false
            result?.error("TTS_UNAVAILABLE", "系统语音引擎不可用，请检查手机文字转语音设置", null)
            return
        }
        val lang = engine.setLanguage(Locale.CHINA)
        if (lang == TextToSpeech.LANG_MISSING_DATA || lang == TextToSpeech.LANG_NOT_SUPPORTED) {
            // 中文语音包缺失时尝试系统默认语言，仍不行则如实报错。
            val fallback = engine.setLanguage(Locale.getDefault())
            if (fallback == TextToSpeech.LANG_MISSING_DATA ||
                fallback == TextToSpeech.LANG_NOT_SUPPORTED
            ) {
                ttsReady = false
                result?.error("TTS_NO_VOICE", "未找到可用语音包，请在系统设置中安装中文语音", null)
                return
            }
        }
        engine.setSpeechRate(0.95f)
        ttsReady = true
        if (result != null && text != null) {
            doSpeak(engine, text, result)
        }
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        super.onDestroy()
    }
}
