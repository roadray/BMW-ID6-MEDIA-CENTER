#!/bin/ksh
# mapsvc.sh - the map player as a service for the CarPlay cluster stream (visit-2 test: started by hand from the laptop).
#   ksh mapsvc.sh start [minutes]   checks, temporary network alias, player in service mode (restarted after every stream)
#   ksh mapsvc.sh stop              stops it and removes the alias (also done by itself after the minutes run out)
#   ksh mapsvc.sh boot              at boot (boot.sh): waits for the cluster network, then starts with no time limit
# The hook in Connectivity connects to the player on 127.0.0.1:34980 whenever the iPhone sends the cluster stream.
D=/fs/sda1/mapproject
ALIAS=160.48.199.120
IF=vlan73
export LD_LIBRARY_PATH=/opt/mm/lib:/opt/conn/lib/carplay:/opt/conn/lib/carplay/mmedia:/boot/lib:/lib:/usr/lib:/opt/os/lib:/opt/sys/lib:/opt/core/lib:/opt/car/lib:/lib/graphics/omap5430
say() { echo "$*"; echo "$*" >> /dev/shmem/mapsvc.log; }
has_alias() { ifconfig -a 2>/dev/null | grep -qE "inet (alias )?$ALIAS "; }

svc_stop() {
  echo 1 > $D/svc_stop
  for f in svc.pid timer.pid player.pid; do
    [ -f $D/$f ] && for p in $(cat $D/$f); do kill -TERM $p 2>/dev/null; done
  done
  sleep 4
  for f in svc.pid timer.pid player.pid; do
    [ -f $D/$f ] && for p in $(cat $D/$f); do kill -0 $p 2>/dev/null && kill -KILL $p 2>/dev/null; done
    rm -f $D/$f
  done
  has_alias && ifconfig $IF inet $ALIAS -alias && say "alias removed"
  rm -f /dev/shmem/nbt-aad-kombi-video.active
  say "MAPSVC_STOPPED"
}

svc_start() {
  mins=${1:-30}
  ifconfig $IF 2>/dev/null | grep -q "inet 160.48.199.119 " || { say "FAIL: $IF missing"; exit 1; }
  has_alias && { say "alias already there: run stop first"; exit 1; }
  rm -f $D/svc_stop
  ifconfig $IF inet $ALIAS netmask 255.255.255.255 alias || { say "FAIL: alias"; exit 1; }
  say "alias $ALIAS added; player service for $mins minutes"
  (
    while [ ! -f $D/svc_stop ]; do
      # the M frame player only while the file "mframe" (cluster frame) or "mhud" (HUD instruments) exists; if it ever crashes, back to the original player
      so=$D/libmapplayer.so
      { [ -f $D/mframe ] || [ -f $D/mhud ]; } && [ -s $D/libmapplayer-m.so ] && so=$D/libmapplayer-m.so
      mf=$(cat $D/mframe 2>/dev/null)
      ( export MAP_MODE=service; export MAP_FRAME=${mf:-off}; export MAP_HUD=$(cat $D/mhud 2>/dev/null); LD_PRELOAD=$so exec /bin/cat < /dev/null ) >> /dev/shmem/mapsvc.log 2>&1 &
      echo $! > $D/player.pid
      wait $!
      rc=$?
      if [ $rc -gt 128 ] && [ $so = $D/libmapplayer-m.so ] && [ ! -f $D/svc_stop ] && [ ! -f $D/mframe.switching ]; then
        rm -f $D/mframe $D/mhud; echo "M frame player ended with $rc: M frame and HUD instruments off, original player" >> /dev/shmem/mapsvc.log
      fi
      rm -f $D/mframe.switching
      sleep 1
    done
    has_alias && ifconfig $IF inet $ALIAS -alias
    rm -f /dev/shmem/nbt-aad-kombi-video.active
    echo "service loop ended, alias removed" >> /dev/shmem/mapsvc.log
  ) < /dev/null > /dev/null 2>&1 &
  echo $! > $D/svc.pid
  if [ "$mins" -gt 0 ]; then
    ( sleep $((mins * 60)); ksh $D/mapsvc.sh stop ) < /dev/null > /dev/null 2>&1 &
    echo $! > $D/timer.pid
    say "MAPSVC_STARTED (stops by itself after $mins minutes)"
  else
    rm -f $D/timer.pid
    say "MAPSVC_STARTED (no time limit)"
  fi
}

svc_boot() {  # at boot (from boot.sh): wait up to 3 minutes for the cluster network, then start without a time limit
  i=0
  while [ $i -lt 90 ]; do
    ifconfig $IF 2>/dev/null | grep -q "inet 160.48.199.119 " && break
    sleep 2; i=$((i + 1))
  done
  sleep 5
  svc_start 0
}

svc_mframe() {  # a design of src/ours/m_frame.hpp, or off: the running player is restarted by the loop above; the hook reconnects by itself
  case "$1" in
    m|msport|toro|id8|gold|pearl|neon|aurora|ambient|ocean|sakura|star|id7|id7live|id7cockpit|id8cockpit) [ -s $D/libmapplayer-m.so ] || { echo "FAIL: libmapplayer-m.so is not installed"; exit 1; }; echo $1 > $D/mframe ;;
    off) rm -f $D/mframe ;;
    *) exit 2 ;;
  esac
  svc_switch
  echo "MFRAME_$1"
}
svc_mhud() {  # the HUD's map window (src/ours/hud.hpp): instruments, or the map with a rev bar; off: the map alone
  case "$1" in
    id7|id8|bar) [ -s $D/libmapplayer-m.so ] || { echo "FAIL: libmapplayer-m.so is not installed"; exit 1; }; echo $1 > $D/mhud ;;
    off) rm -f $D/mhud ;;
    *) exit 2 ;;
  esac
  svc_switch
  echo "MHUD_$1"
}
svc_switch() { if [ -f $D/player.pid ] && kill -0 $(cat $D/player.pid) 2>/dev/null; then echo 1 > $D/mframe.switching; kill -TERM $(cat $D/player.pid); fi; }

case "$1" in
  mframe) svc_mframe "$2" ;;
  mhud) svc_mhud "$2" ;;
  start) svc_start "$2" ;;
  boot) svc_boot ;;
  stop) svc_stop ;;
  live) ( export MAP_MODE=live; LD_PRELOAD=$D/libmapplayer-m.so exec /bin/cat < /dev/null ) 2>&1 | grep LIVE_CHECK ;;  # read-only: speed and rpm readable?
  *) echo "usage: $0 start [minutes] | stop | mframe m|msport|...|id7|id7live|id7cockpit|id8cockpit|off | mhud id7|id8|bar|off | live"; exit 2 ;;
esac
