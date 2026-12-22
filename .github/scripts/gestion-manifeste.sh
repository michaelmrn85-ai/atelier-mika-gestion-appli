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
