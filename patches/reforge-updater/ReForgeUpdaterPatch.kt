/* SPDX-License-Identifier: GPL-3.0-only */
package app.revanced.patches.youtube.reforge

import app.revanced.patcher.patch.bytecodePatch
import app.revanced.patcher.patch.resourcePatch
import app.revanced.patches.all.misc.resources.addResources
import app.revanced.patches.all.misc.resources.addResourcesPatch
import app.revanced.patches.shared.misc.settings.preference.NonInteractivePreference
import app.revanced.patches.youtube.misc.settings.PreferenceScreen
import app.revanced.patches.youtube.misc.settings.settingsPatch
import app.revanced.util.asSequence
import org.w3c.dom.Element

private val reforgeUpdaterManifestPatch = resourcePatch {
    apply {
        document("AndroidManifest.xml").use { document ->
            val manifest = document.getElementsByTagName("manifest").item(0)
                ?: error("AndroidManifest.xml has no manifest root.")
            val application = document.getElementsByTagName("application").item(0) as? Element
                ?: error("AndroidManifest.xml has no application element.")

            val permissionNames = setOf(
                "android.permission.ACCESS_NETWORK_STATE",
                "android.permission.REQUEST_INSTALL_PACKAGES",
            )
            val existingPermissions = document.getElementsByTagName("uses-permission").asSequence()
                .mapNotNull { (it as? Element)?.getAttribute("android:name") }
                .toSet()
            permissionNames.forEach { permissionName ->
                if (permissionName !in existingPermissions) {
                    val permission = document.createElement("uses-permission")
                    permission.setAttribute("android:name", permissionName)
                    manifest.insertBefore(permission, application)
                }
            }

            val receiverName = "app.youtube.reforge.updater.UpdateInstallReceiver"
            val receivers = document.getElementsByTagName("receiver").asSequence()
                .filterIsInstance<Element>()
                .filter { it.getAttribute("android:name") == receiverName }
                .toList()
            if (receivers.isEmpty()) {
                val receiver = document.createElement("receiver")
                receiver.setAttribute("android:name", receiverName)
                receiver.setAttribute("android:exported", "false")
                application.appendChild(receiver)
            } else if (receivers.size != 1 || receivers.single().getAttribute("android:exported") != "false") {
                error("The updater install receiver must be unique and non-exported.")
            }
        }
    }
}

@Suppress("unused")
val reforgeUpdaterPatch = bytecodePatch(
    name = "ReForge updater",
    description = "Adds owner-authorized GitHub update checking to ReVanced Settings.",
) {
    compatibleWith("com.google.android.youtube"("20.40.45"))
    dependsOn(settingsPatch, addResourcesPatch, reforgeUpdaterManifestPatch)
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
