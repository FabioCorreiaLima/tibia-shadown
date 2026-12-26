#!/usr/bin/env bash
# Runs every Godot test of the project and fails if any of them fails.
#
#   GODOT=/path/to/godot tools/ci/run_godot_tests.sh [api_url]
#
# api_url is where tests/api_client_test.gd finds the API. Start one with
#   (cd tibia-back-end && npx tsx tests/e2e/memory-server.ts 3456)
# Without api_url that test is skipped.
set -u
GODOT="${GODOT:-godot}"
API_URL="${1:-}"
cd "$(dirname "$0")/../.."

# Imports textures and builds the class cache once, like opening the editor.
"$GODOT" --headless --editor --quit --path . >/dev/null 2>&1 || true

failed=0
run() {
  local label="$1" marker="$2"; shift 2
  local out
  out="$(timeout 300 "$GODOT" --headless --path . --audio-driver Dummy "$@" 2>&1)"
  local code=$?
  if [[ $code -eq 0 ]] && grep -q "$marker" <<<"$out" && ! grep -qE "SCRIPT ERROR|Parse Error|_FAILED" <<<"$out"; then
    echo "ok    $label"
  else
    echo "FAIL  $label (exit $code)"
    grep -E "FAIL|ERROR|Error" <<<"$out" | grep -v "resources still in use\|ObjectDB instances" | head -20
    failed=1
  fi
}

for t in bestiary vip gem_shop training_points quests friends loot_filter bans_window docs_catalog hunt_end elements basic_attack ui_readability town_hud npc_window online_only combat_sfx stage_atmosphere loyalty outfit duel duel_arena world_raid raid_arena stamina stage_boss stage_balance monster_rage hunt_speed stage_info touch_taps update_notice install_button feedback server_link font item_catalog mage_basic_attack timed_events ranking player_market guilds unlocks enchantments forge wear bank roulette daily_boss idle_training server_level chat_channels daily_tasks daily_creature stage_danger stage_spells content_phase3 player_components inventory \
         ui_navigation town_portal_training church_stage boss_npc content_service icon_resources base_architecture enemy_attack_profile enemy_figure login_screen character_select game_hud bag_and_talents spell_looks ui_windows; do
  case $t in
    content_service) marker="CONTENT_TEST_PASSED" ;;
    ui_navigation) marker="UI_NAVIGATION_PASSED" ;;
    *) marker="$(tr '[:lower:]' '[:upper:]' <<<"$t")_TEST_PASSED" ;;
  esac
  run "$t" "$marker" --script "res://tests/${t}_test.gd"
done
run base "Base test passed." --script res://tests/run_test.gd -- res://tests/base_test.gd
run base_part2 "Base test (part 2) passed." --script res://tests/run_test.gd -- res://tests/base_test_part2.gd
run architecture_smoke "Architecture smoke test passed." --quit-after 2000 res://tests/architecture_smoke_test.tscn
if [[ -n "$API_URL" ]]; then
  run api_client "API_CLIENT_TEST_PASSED" --script res://tests/api_client_test.gd -- "$API_URL"
fi

exit $failed
