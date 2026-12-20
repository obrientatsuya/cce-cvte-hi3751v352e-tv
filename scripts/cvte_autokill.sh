#!/system/bin/sh
# cvte_autokill.sh - ao trocar de app, fecha o app anterior com force-stop.
# NUNCA fecha: HOME/Aerial e atividades de sistema/Google/CVTE.
# Apps de musica (Spotify) so ficam protegidos ENQUANTO estao tocando; pausados, fecham normal.
HOME_PKG=app.orchard.tv
MUSIC_PKGS=" com.spotify.tv.android com.spotify.music com.spotify.lite com.spotify.kids "
last=""

is_music() { case "$MUSIC_PKGS" in *" $1 "*) return 0;; esac; return 1; }

is_playing() {
  # 1) MediaSession em reproducao (STATE_PLAYING=3 ou STATE_BUFFERING=6)
  if /system/bin/dumpsys media_session 2>/dev/null | /system/bin/grep -F "package=$1" -A10 | /system/bin/grep -q -E 'state=PlaybackState \{state=(3|6)\('; then
    return 0
  fi
  # 2) AudioTrack ativo (state:started) de algum processo do pacote
  players=$(/system/bin/dumpsys audio 2>/dev/null | /system/bin/grep 'AudioPlaybackConfiguration' | /system/bin/grep 'state:started')
  [ -z "$players" ] && return 1
  pids=$(/system/bin/ps -A -o PID,NAME 2>/dev/null | /system/bin/grep -F "$1" | /system/bin/awk '{print $1}')
  for pid in $pids; do
    case "$players" in *"/$pid "*) return 0;; esac
  done
  return 1
}

leave_last() {
  # $1 = pacote que acabou de assumir a tela
  [ -z "$last" ] && return 0
  [ "$last" = "$1" ] && return 0
  if is_music "$last" && is_playing "$last"; then
    /system/bin/log -t AutoKill "mantendo musica tocando: $last"
    return 0
  fi
  /system/bin/log -t AutoKill "app anterior fechado: $last"
  /system/bin/cmd activity force-stop "$last" >/dev/null 2>&1
}

sweep_music() {
  # $1 = pacote recem-resumido (nunca mexer nele). Fecha musica que ficou rodando em segundo plano jA PAUSADA.
  for m in $MUSIC_PKGS; do
    [ "$m" = "$1" ] && continue
    /system/bin/ps -A -o NAME 2>/dev/null | /system/bin/grep -qF "$m" || continue
    if ! is_playing "$m"; then
      /system/bin/log -t AutoKill "musica pausada fechada: $m"
      /system/bin/cmd activity force-stop "$m" >/dev/null 2>&1
    fi
  done
}

/system/bin/logcat -b events -v brief -s wm_set_resumed_activity -T 1 2>/dev/null | while IFS= read -r line; do
  comp=$(printf '%s\n' "$line" | /system/bin/sed -n 's/.*\[0,\([^,]*\),.*/\1/p')
  [ -z "$comp" ] && continue
  pkg=${comp%%/*}
  case "$pkg" in
    com.android.vending) helper=0 ;;
    com.android.*|com.google.*|com.cvte.*|com.hisilicon.*|com.vendor.*|android) helper=1 ;;
    *) helper=0 ;;
  esac
  if [ "$helper" = "1" ]; then continue; fi
  leave_last "$pkg"
  sweep_music "$pkg"
  if [ "$pkg" = "$HOME_PKG" ]; then
    last=""
  else
    last="$pkg"
  fi
done
