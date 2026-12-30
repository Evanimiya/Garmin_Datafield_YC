#!/bin/bash
# 사용법:  ./build.sh            540용과 840용을 빌드. 530, 830 은 기기 파일이 있을 때만 함께 빌드
#          ./build.sh 540        한 기종만 빌드 (530, 540, 830, 840)
#          ./build.sh sim        540용을 빌드한 뒤 시뮬레이터 실행
#          ./build.sh sim 840    840용을 빌드한 뒤 시뮬레이터 실행
set -e
cd "$(dirname "$0")"
SIM=0
if [ "$1" = "sim" ]; then SIM=1; shift; set -- "${1:-540}"; fi
DEV="$HOME/Library/Application Support/Garmin/ConnectIQ/Devices"
if [ $# -eq 0 ]; then
  set -- 540 840
  for M in 530 830; do
    if [ -d "$DEV/edge$M" ]; then set -- "$@" "$M"; else echo "edge$M 기기 파일이 없어 건너뜁니다"; fi
  done
fi
for M in "$@"; do
  case "$M" in
    530|540|830|840) ;;
    *) echo "지원하지 않는 기종입니다: $M (530, 540, 830, 840)"; exit 1 ;;
  esac
done
CFG="$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg"
if [ ! -f "$CFG" ]; then
  echo "Connect IQ SDK 가 없습니다. SDK Manager 에서 SDK 와 Edge 540, 840 기기를 먼저 받아 주세요."; exit 1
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
OPT=(-r); [ $SIM = 1 ] && OPT=()
python3 tools/check_fonts.py
for M in "$@"; do
  "$SDK/bin/monkeyc" -d "edge$M" -f monkey.jungle -o "bin/Cockpit$M.prg" -y "$KEY" -l 0 "${OPT[@]}"
  echo "완료: bin/Cockpit$M.prg"
done
if [ $SIM = 1 ]; then
  "$SDK/bin/connectiq" & sleep 5
  "$SDK/bin/monkeydo" "bin/Cockpit$1.prg" "edge$1"
fi
