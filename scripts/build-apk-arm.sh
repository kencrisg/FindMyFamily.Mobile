#!/usr/bin/env bash
#
# Compila un APK de release.
#
# Uso:
#   ./scripts/build-apk.sh                      # arm64-v8a (celulares actuales)
#   ARCHS=arm64-v8a,x86_64 ./scripts/build-apk.sh   # añade emulador x86_64
#   ./scripts/build-apk.sh --install            # compila e instala por USB con adb
#
# La URL de la API se hornea en el APK: si cambia el backend, hay que recompilar.
# Toma EXPO_PUBLIC_API_URL del entorno o del archivo .env (ignorado por git).

set -euo pipefail

cd "$(dirname "$0")/.."

ARCHS="${ARCHS:-arm64-v8a}"
INSTALL=0

for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    *) echo "❌ Argumento desconocido: $arg" >&2; exit 1 ;;
  esac
done

# Solo se aceptan arquitecturas conocidas por React Native.
for arch in ${ARCHS//,/ }; do
  case "$arch" in
    arm64-v8a|armeabi-v7a|x86|x86_64) ;;
    *) echo "❌ Arquitectura no válida: $arch" >&2; exit 1 ;;
  esac
done

# --- URL de la API ---------------------------------------------------------
API_URL="${EXPO_PUBLIC_API_URL:-}"

if [ -z "$API_URL" ] && [ -f .env ]; then
  API_URL="$(grep -E '^EXPO_PUBLIC_API_URL=' .env | tail -1 | cut -d= -f2- | tr -d '"' | tr -d "'")"
fi

if [ -z "$API_URL" ]; then
  echo "❌ Falta EXPO_PUBLIC_API_URL. Defínela en el entorno o en .env." >&2
  exit 1
fi

case "$API_URL" in
  https://*) ;;
  *) echo "❌ EXPO_PUBLIC_API_URL debe empezar por https:// (actual: $API_URL)." >&2
     exit 1 ;;
esac

# --- SDK de Android --------------------------------------------------------
if [ ! -f android/local.properties ]; then
  printf 'sdk.dir=%s\n' "${ANDROID_HOME:-$HOME/Library/Android/sdk}" > android/local.properties
fi

# --- Compilación -----------------------------------------------------------
export EXPO_PUBLIC_API_URL="$API_URL"
export NODE_ENV=production

echo "🔨 Compilando APK ($ARCHS) contra: $API_URL"
echo "   (el primer build tarda varios minutos)"

cd android
./gradlew assembleRelease \
  -PreactNativeArchitectures="$ARCHS" \
  --console=plain
cd ..

APK="android/app/build/outputs/apk/release/app-release.apk"

if [ ! -f "$APK" ]; then
  echo "❌ No se generó el APK esperado en $APK" >&2
  exit 1
fi

echo
echo "✅ APK listo: $APK"
ls -lh "$APK"

# --- Instalación opcional --------------------------------------------------
if [ "$INSTALL" -eq 1 ]; then
  if ! command -v adb >/dev/null 2>&1; then
    echo "❌ adb no está en el PATH. Instala Android platform-tools." >&2
    exit 1
  fi
  echo
  echo "📲 Instalando en el dispositivo conectado..."
  adb install -r "$APK"
fi