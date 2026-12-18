#!/usr/bin/env bash
# Existing Step 8B Flutter test, run on the disposable Android emulator only.
set -euo pipefail
out=build/p2-evidence
mkdir -p "$out"
serial="$(adb get-serialno)"
[[ "$serial" =~ ^emulator-[0-9]+$ ]]
test "$(adb -s "$serial" shell getprop sys.boot_completed | tr -d '\r')" = 1
[[ "$(adb -s "$serial" shell getprop ro.boot.qemu | tr -d '\r')" = 1 || \
   "$(adb -s "$serial" shell getprop ro.kernel.qemu | tr -d '\r')" = 1 ]]
adb -s "$serial" shell cmd connectivity airplane-mode enable
adb -s "$serial" shell svc wifi disable
adb -s "$serial" shell svc data disable
ok=false
for attempt in {1..20}; do
  if [[ "$(adb -s "$serial" shell settings get global airplane_mode_on | tr -d '\r')" = 1 ]] &&
     adb -s "$serial" shell dumpsys connectivity | tr -d '\r' |
       grep -Ei '^[[:space:]]*Active default network: (none|null)[[:space:]]*$' > "$out/emulator-network.txt"; then
    ok=true; break
  fi
  sleep 1
done
test "$ok" = true
{
  printf 'authority=EMULATOR_ONLY_NOT_PHYSICAL_OR_STORE\nnetwork=airplane-mode/no-default-network\n'
  printf 'device=%s\nsource=%s\ntree=%s\n' "$serial" "$(git rev-parse HEAD)" "$(git rev-parse 'HEAD^{tree}')"
  printf 'api=%s\n' "$(adb -s "$serial" shell getprop ro.build.version.sdk | tr -d '\r')"
} | tee "$out/emulator-identity.txt"
timeout 720 flutter test --no-pub -d "$serial" --reporter expanded \
  --dart-define=FRAMELAB_QA_ANDROID_APP_STORAGE=true \
  integration_test/step_8b_app_ui_journey_test.dart | tee "$out/emulator-step8c.log"
grep -qF 'critical user journey survives a complete app reconstruction' "$out/emulator-step8c.log"
grep -qF 'persisted archive and profile reopened at Android app_flutter storage (no OS backup/restore proof)' "$out/emulator-step8c.log"
grep -Eq '(^|[[:blank:]])(All tests passed!|1 tests? passed\.)' "$out/emulator-step8c.log"
printf 'FRAME_LAB_STEP8C_EMULATOR_PASS (API35, exact source; not ARM64 physical QA)\n'
