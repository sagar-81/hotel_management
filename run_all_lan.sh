#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAN_IP="${1:-$(ipconfig getifaddr en0 || ipconfig getifaddr en1 || echo '127.0.0.1')}"
API_URL="http://${LAN_IP}:3000/api/v1"

echo "=================================================="
echo " HotelFlow LAN Launcher (Wi-Fi IP: ${LAN_IP})"
echo "--------------------------------------------------"
echo " Backend API  : http://${LAN_IP}:3000/api/v1"
echo " User App     : http://${LAN_IP}:8080"
echo " Vendor App   : http://${LAN_IP}:8081"
echo " Admin App    : http://${LAN_IP}:8082"
echo "=================================================="

# Update CUSTOMER_WEB_URL in backend/.env to match current Wi-Fi IP
ENV_FILE="${ROOT_DIR}/backend/.env"
if [ -f "${ENV_FILE}" ]; then
  if grep -q "^CUSTOMER_WEB_URL=" "${ENV_FILE}"; then
    sed -i '' "s|^CUSTOMER_WEB_URL=.*|CUSTOMER_WEB_URL=http://${LAN_IP}:8080/#|" "${ENV_FILE}"
  else
    printf "\nCUSTOMER_WEB_URL=http://%s:8080/#\n" "${LAN_IP}" >> "${ENV_FILE}"
  fi
fi

PIDS=()
cleanup() {
  echo ""
  echo "Stopping HotelFlow services..."
  for pid in "${PIDS[@]:-}"; do
    kill "$pid" 2>/dev/null || true
  done
}
trap cleanup EXIT INT TERM

# Start Backend if port 3000 isn't already listening
if ! lsof -i :3000 -sTCP:LISTEN >/dev/null 2>&1; then
  (cd "${ROOT_DIR}/backend" && npm run dev) &
  PIDS+=($!)
fi

cd "${ROOT_DIR}/hotel_management"

flutter run -t lib/main_user.dart -d web-server --web-hostname 0.0.0.0 --web-port 8080 --dart-define="API_BASE_URL=${API_URL}" &
PIDS+=($!)

flutter run -t lib/main_vendor.dart -d web-server --web-hostname 0.0.0.0 --web-port 8081 --dart-define="API_BASE_URL=${API_URL}" &
PIDS+=($!)

flutter run -t lib/main_admin.dart -d web-server --web-hostname 0.0.0.0 --web-port 8082 --dart-define="API_BASE_URL=${API_URL}" &
PIDS+=($!)

wait
