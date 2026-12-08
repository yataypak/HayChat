package chat.fluffy.fluffychat

import cx.ring.application.JamiApplication
import dagger.hilt.android.HiltAndroidApp

@HiltAndroidApp
class HayChatApplication : JamiApplication() {
    override val pushToken: Pair<String, String>? = null
    override val pushPlatform: String = ""
}
