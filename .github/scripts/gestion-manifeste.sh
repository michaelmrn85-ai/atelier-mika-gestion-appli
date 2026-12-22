#!/bin/bash
# Autorisations et nom de l'appli dans le manifeste Android généré par « flutter create »
# (sans la permission INTERNET, la version « release » ne peut joindre aucun serveur)
set -e
cd gestion-appli
f=android/app/src/main/AndroidManifest.xml
grep -q 'android.permission.INTERNET' "$f" || sed -i '0,/<application/s##<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$f"
# Caméra : lecteur de QR code des commandes (bouton QR de la barre)
grep -q 'android.permission.CAMERA' "$f" || sed -i '0,/<application/s##<uses-permission android:name="android.permission.CAMERA"/>\n    <application#' "$f"
sed -i 's#android:label="[^"]*"#android:label="Gestion Atelier Mika"#' "$f"
# Icône des notifications reçues quand l'appli est fermée : le M blanc (drawable ic_stat_m) au lieu de l'icône colorée de l'appli
grep -q 'default_notification_icon' "$f" || sed -i 's#</application>#    <meta-data android:name="com.google.firebase.messaging.default_notification_icon" android:resource="@drawable/ic_stat_m"/>\n    </application>#' "$f"
# Charte 2027 : notifications en noir (#0D0F0D) avec le M blanc, aussi quand l'appli est fermée
mkdir -p android/app/src/main/res/values
printf '<?xml version="1.0" encoding="utf-8"?>\n<resources><color name="notif_charte">#0D0F0D</color></resources>\n' > android/app/src/main/res/values/notif_couleur.xml
grep -q 'default_notification_color' "$f" || sed -i 's#</application>#    <meta-data android:name="com.google.firebase.messaging.default_notification_color" android:resource="@color/notif_charte"/>\n    </application>#' "$f"
# Gestion 2.0 : radio qui continue en veille, avec lecture / pause dans la barre de notification (just_audio_background)
sed -i 's#android:name=".MainActivity"#android:name="com.ryanheise.audioservice.AudioServiceActivity"#' "$f"
for p in WAKE_LOCK FOREGROUND_SERVICE FOREGROUND_SERVICE_MEDIA_PLAYBACK; do
  grep -q "android.permission.$p\"" "$f" || sed -i "0,/<application/s##<uses-permission android:name=\"android.permission.$p\"/>\n    <application#" "$f"
done
grep -q 'com.ryanheise.audioservice.AudioService"' "$f" || sed -i 's#</application>#    <service android:name="com.ryanheise.audioservice.AudioService" android:foregroundServiceType="mediaPlayback" android:exported="true" tools:ignore="Instantiatable"><intent-filter><action android:name="android.media.browse.MediaBrowserService"/></intent-filter></service>\n        <receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver" android:exported="true" tools:ignore="Instantiatable"><intent-filter><action android:name="android.intent.action.MEDIA_BUTTON"/></intent-filter></receiver>\n    </application>#' "$f"
grep -n 'INTERNET\|android:label' "$f"
# Aucune autorisation « photos et vidéos / fichiers » : l'appli n'en a pas besoin (le module d'ouverture de fichiers les ajoute sinon, et Google Play demande de les justifier)
grep -q 'xmlns:tools' "$f" || sed -i '0,/<manifest /s##<manifest xmlns:tools="http://schemas.android.com/tools" #' "$f"
for p in READ_MEDIA_IMAGES READ_MEDIA_VIDEO READ_MEDIA_AUDIO READ_MEDIA_VISUAL_USER_SELECTED READ_EXTERNAL_STORAGE WRITE_EXTERNAL_STORAGE; do
  grep -q "android.permission.$p\" tools:node" "$f" || sed -i "0,/<application/s##<uses-permission android:name=\"android.permission.$p\" tools:node=\"remove\"/>\n    <application#" "$f"
done
grep -n 'tools:node' "$f" | head
# Maquette AS : sur Chromebook, l'appli s'ouvre en plein écran et à l'horizontale (fenêtre redimensionnable) au lieu d'une fenêtre de téléphone
grep -q 'FreeformWindowSize' "$f" || sed -i '0,/<\/activity>/s##    <meta-data android:name="WindowManagerPreference:FreeformWindowSize" android:value="maximize"/>\n            <meta-data android:name="WindowManagerPreference:FreeformWindowOrientation" android:value="landscape"/>\n        </activity>#' "$f"
grep -q 'android:resizeableActivity' "$f" || sed -i '0,/<activity /s##<activity android:resizeableActivity="true" #' "$f"
grep -q 'android.hardware.touchscreen' "$f" || sed -i '0,/<application/s##<uses-feature android:name="android.hardware.touchscreen" android:required="false"/>\n    <uses-feature android:name="android.hardware.camera" android:required="false"/>\n    <application#' "$f"
grep -n 'FreeformWindow\|resizeable\|uses-feature' "$f"
