package chat.fluffy.fluffychat

import android.content.Context
import android.os.Bundle
import chat.fluffy.fluffychat.HayChatApplication
import cx.ring.application.JamiApplication
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint

class MainActivity : FlutterFragmentActivity() {
    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Start the embedded Jami daemon inside the HayChat process.
        JamiApplication.instance?.startDaemon(this)
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine? =
        provideEngine(applicationContext)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // Engine configured by provideEngine.
    }

    override fun createFlutterFragment(): FlutterFragment =
        super.createFlutterFragment().apply {
            arguments?.putBoolean("destroy_engine_with_fragment", false)
        }

    companion object {
        var engine: FlutterEngine? = null
        fun provideEngine(context: Context): FlutterEngine {
            val eng = engine ?: FlutterEngine(context, emptyArray(), true, false)
            engine = eng
            return eng
        }

        fun provideRunningEngine(context: Context): FlutterEngine {
            var eng = engine
            if (eng == null) {
                eng = provideEngine(context)
                eng.getLocalizationPlugin().sendLocalesToFlutter(context.resources.configuration)
                eng.dartExecutor.executeDartEntrypoint(DartEntrypoint.createDefault())
            }
            return eng
        }
    }
}
