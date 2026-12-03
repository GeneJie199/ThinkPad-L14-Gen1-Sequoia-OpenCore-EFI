#!/bin/bash
set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP="$SCRIPT_DIR/睡眠修复前-pmset-$(date +%Y%m%d-%H%M%S).txt"

backup_status() {
  pmset -g custom > "$BACKUP" 2>&1 || true
  printf '已备份当前电源设置：%s\n' "$BACKUP"
}

show_status() {
  printf '\n===== 当前电源设置 =====\n'
  pmset -g custom
  printf '\n===== 睡眠总开关 =====\n'
  # macOS 在 pmset -g 里把 disablesleep 显示为 SleepDisabled，而不是 disablesleep
  if pmset -g | grep -i 'SleepDisabled' | grep -q '1'; then
    printf 'SleepDisabled = 1（手动睡眠和合盖睡眠已被拦截）\n'
  else
    printf 'SleepDisabled = 0 / 未启用（手动睡眠和合盖睡眠仍可能触发）\n'
  fi
}

run() {
  if ! sudo pmset "$@"; then
    printf '警告：pmset %s 执行失败，已跳过。\n' "$*"
  fi
}

apply_fix() {
  printf '\n开始应用“不睡眠，只关屏”修复。\n'
  backup_status

  if ! sudo -v; then
    printf '需要管理员密码，已取消。\n'
    exit 1
  fi

  run -b sleep 0 disksleep 10 standby 0 powernap 0 hibernatemode 0
  run -c sleep 0 disksleep 10 standby 0 powernap 0 hibernatemode 0 womp 1 proximitywake 0

  if sudo pmset -a disablesleep 1; then
    printf '已启用 disablesleep：手动睡眠和合盖睡眠也会被拦截。\n'
  else
    printf '警告：当前系统不接受 disablesleep。自动睡眠已关，但手动/合盖仍可能睡眠。\n'
  fi

  show_status
  printf '\n完成。以后主要靠关屏省电；合盖不会睡眠，放包里前请关机。\n'
}

test_sleep() {
  printf '\n切到“睡眠测试模式”：允许手动/合盖睡眠，但关闭 Standby 和深度休眠。\n'
  backup_status

  if ! sudo -v; then
    printf '需要管理员密码，已取消。\n'
    exit 1
  fi

  run -a disablesleep 0
  run -b sleep 5 disksleep 10 standby 0 powernap 0 hibernatemode 0 proximitywake 0
  run -c sleep 0 disksleep 10 standby 0 powernap 0 hibernatemode 0 womp 1 proximitywake 0

  show_status
  printf '\n测试模式下建议插一个外置键盘。睡醒后如果内置键盘/触控板失效，再运行本脚本选 1。\n'
}

restore_sleep() {
  printf '\n恢复到修复前的电源策略。\n'
  backup_status

  if ! sudo -v; then
    printf '需要管理员密码，已取消。\n'
    exit 1
  fi

  run -a disablesleep 0
  run -b displaysleep 5 sleep 10 disksleep 10 standby 1 powernap 0 hibernatemode 3 proximitywake 0
  run -c displaysleep 20 sleep 0 disksleep 10 standby 1 powernap 1 hibernatemode 3 womp 1 proximitywake 1

  show_status
  printf '\n已恢复。\n'
}

usage() {
  printf '用法：\n'
  printf '  bash "%s" apply    应用修复（不睡眠，只关屏）\n' "$0"
  printf '  bash "%s" test     切到睡眠测试模式\n' "$0"
  printf '  bash "%s" restore  恢复修复前策略\n' "$0"
  printf '  bash "%s" status   查看当前状态\n' "$0"
}

if [ "$#" -gt 0 ]; then
  case "$1" in
    apply|fix|1) apply_fix ;;
    test|2) test_sleep ;;
    restore|3) restore_sleep ;;
    status|4) show_status ;;
    *) usage ;;
  esac
  exit 0
fi

printf '\n===== ThinkPad L14 Gen1 睡眠唤醒修复 =====\n'
printf '问题：睡眠唤醒后内置键盘/触控板假死，重启恢复。\n'
printf '建议：选 1，彻底避开会触发假死的 S3 睡眠。\n'
printf '提醒：选 1 后合盖也不会睡，放包里前请关机。\n\n'

PS3='请选择 [1-5]: '
select choice in "应用修复：不睡眠，只关屏（推荐）" "睡眠测试模式" "恢复修复前设置" "查看当前状态" "退出"; do
  case "$REPLY" in
    1) apply_fix; break ;;
    2) test_sleep; break ;;
    3) restore_sleep; break ;;
    4) show_status; break ;;
    5) break ;;
    *) printf '请输入 1 到 5 的数字。\n' ;;
  esac
done
