#!/bin/bash
# Empacota o PROTÓTIPO unificado VAI & VEM Integrado EXATAMENTE como está
# (mesmo HTML do artefato prototipo-vai-e-vem-integrado, sem redesenho).
# Pacote separado: instala ao lado dos apps atuais e do teste v1.3.1.
set -e
SDK="${SDK:-$HOME/workspace/apk-build/android-sdk}"
BT="$SDK/build-tools/34.0.0"
export JAVA_HOME="${JAVA_HOME:-$HOME/workspace/apk-build/jdk-17.0.21.1+2}"
export PATH="$JAVA_HOME/bin:$BT:$PATH"
B="$(cd "$(dirname "$0")" && pwd)"
cd "$B"
cp vai-e-vem-integrado-prototipo.html assets/vai-e-vem-integrado-prototipo.html
rm -f compiled-res.zip app-unsigned.apk app-with-dex.apk app-aligned.apk vai-e-vem-integrado-prototipo.apk
aapt2 compile --dir res -o compiled-res.zip
aapt2 link -o app-unsigned.apk -I "$SDK/platforms/android-34/android.jar" \
  --manifest AndroidManifest.xml --java gen -A assets compiled-res.zip
rm -rf classes dex; mkdir -p classes dex
javac -encoding UTF-8 -cp "$SDK/platforms/android-34/android.jar" -d classes \
  $(find src gen -name '*.java')
d8 --output dex $(find classes -name '*.class')
cp app-unsigned.apk app-with-dex.apk
zip -j app-with-dex.apk dex/classes.dex
zipalign -f -p 4 app-with-dex.apk app-aligned.apk
apksigner sign --ks "${KEYSTORE:-$HOME/workspace/apk-build/manual/debug.keystore}" \
  --ks-pass pass:android --key-pass pass:android \
  --out vai-e-vem-integrado-prototipo.apk app-aligned.apk
apksigner verify --verbose vai-e-vem-integrado-prototipo.apk
aapt2 dump badging vai-e-vem-integrado-prototipo.apk | head -5
echo "--- assets no APK ---"
unzip -l vai-e-vem-integrado-prototipo.apk | grep -i "assets/"
echo "OK: $B/vai-e-vem-integrado-prototipo.apk"
