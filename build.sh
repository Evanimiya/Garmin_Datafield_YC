#!/bin/bash
# 사용법:  ./build.sh        빌드만
#          ./build.sh sim    빌드 후 시뮬레이터 실행
set -e
cd "$(dirname "$0")"
CFG="$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg"
if [ ! -f "$CFG" ]; then
  echo "Connect IQ SDK 가 없습니다. SDK Manager 에서 SDK 와 Edge 540 기기를 먼저 받아 주세요."; exit 1
fi
SDK="$(tr -d '\r\n' < "$CFG")"; SDK="${SDK%/}"
KEY="$PWD/key/developer_key.der"
if [ ! -f "$KEY" ]; then
  mkdir -p "$(dirname "$KEY")"
  openssl genrsa -out "$KEY.pem" 4096 2>/dev/null
  openssl pkcs8 -topk8 -inform PEM -outform DER -in "$KEY.pem" -out "$KEY" -nocrypt
  chmod 600 "$KEY" "$KEY.pem"
  echo "서명용 개발자 키를 만들었습니다: $KEY"
fi
mkdir -p bin
OPT=(-r); [ "$1" = "sim" ] && OPT=()
python3 tools/check_fonts.py
"$SDK/bin/monkeyc" -d edge540 -f monkey.jungle -o bin/Cockpit540.prg -y "$KEY" -l 0 "${OPT[@]}"
echo "완료: bin/Cockpit540.prg"
if [ "$1" = "sim" ]; then
  "$SDK/bin/connectiq" & sleep 5
  "$SDK/bin/monkeydo" bin/Cockpit540.prg edge540
fi
