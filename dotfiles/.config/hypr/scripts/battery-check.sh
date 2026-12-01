#!/usr/bin/env bash

BAT_PATH="/sys/class/power_supply/BAT0"

if [ ! -d "$BAT_PATH" ]; then
  BAT_PATH=$(find /sys/class/power_supply/ -maxdepth 1 -name "BAT*" | head -n 1)
fi

[ -z "$BAT_PATH" ] && exit 1

play_alert_sound() {
  canberra-gtk-play -i alarm-clock-elapsed -V 5 >/dev/null 2>&1 &
}

alerted=false

while true; do
  capacity=$(cat "$BAT_PATH/capacity")
  status=$(cat "$BAT_PATH/status")

  if [[ "$status" == "Charging" || "$capacity" -gt 10 ]]; then
    alerted=false
  elif [[ "$capacity" -lt 6 ]]; then
    systemctl suspend
  elif [[ "$capacity" -le 10 && "$alerted" == false ]]; then
    play_alert_sound
    alerted=true
  fi

  sleep 60
done
