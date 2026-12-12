/* SPDX-License-Identifier: GPL-3.0-only */
package app.revanced.patches.youtube.reforge

import app.revanced.patcher.patch.bytecodePatch
import app.revanced.patches.all.misc.resources.addResources
import app.revanced.patches.all.misc.resources.addResourcesPatch
import app.revanced.patches.shared.misc.settings.preference.NonInteractivePreference
import app.revanced.patches.youtube.misc.settings.PreferenceScreen
import app.revanced.patches.youtube.misc.settings.settingsPatch

@Suppress("unused")
val reforgeUpdaterPatch = bytecodePatch(
    name = "ReForge updater",
    description = "Adds owner-authorized GitHub update checking to ReVanced Settings.",
) {
    compatibleWith("com.google.android.youtube"("20.40.45"))
    dependsOn(settingsPatch, addResourcesPatch)
    extendWith("extensions/reforge-updater.rve")

    apply {
        addResources("youtube", "misc.settings.reforgeUpdaterPatch")
        PreferenceScreen.MISC.addPreferences(
            NonInteractivePreference(
                key = "reforge_updater_check",
                titleKey = "reforge_updater_title",
                summaryKey = "reforge_updater_summary",
                tag = "app.youtube.reforge.updater.UpdaterPreference",
                selectable = true,
            ),
        )
    }
}
