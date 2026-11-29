#!/bin/sh
# voice-studio: wrapper quanh CLI `tts` cua runner.
# Khong eval, khong dynamic-exec, khong tai gi tu mang.
set -eu

usage() {
  cat <<'EOF'
usage: sh scripts/tts.sh --lang vi|en -o OUT.wav [--voice NAME] [TEXT ...]

Chuyen tiep y nguyen tham so sang `tts` cua runner, roi kiem file ra bang ffprobe.
Khong co TEXT (hoac TEXT la "-") => doc text tu stdin.

exit: 0 ok | 1 text rong | 2 tham so/voice sai | 3 ngon ngu khong co engine
      4 wrapper phat hien file ra sai | 5 thieu tts hoac ffprobe

Vi du:
  sh scripts/tts.sh --lang vi -o out/vi.wav "Xin chao"
  printf '%s\n' "Doan 1." "Doan 2." | sh scripts/tts.sh --lang vi -o out/vi.wav
EOF
}

die() {
  printf 'tts.sh: %s\n' "$1" >&2
  exit "$2"
}

TTS_BIN=${TTS_BIN:-tts}
command -v "$TTS_BIN" >/dev/null 2>&1 ||
  die "khong tim thay '$TTS_BIN' trong PATH (dat TTS_BIN=/duong/dan/tts neu o cho khac)" 5
command -v ffprobe >/dev/null 2>&1 || die "khong tim thay ffprobe trong PATH" 5

# Chi doc de biet sample rate ky vong; khong dung de chay lai lenh.
lang=""
out=""
parse_args() {
  while [ $# -gt 0 ]; do
    case $1 in
      --lang) [ $# -ge 2 ] || die "thieu gia tri sau --lang" 2; lang=$2; shift 2 ;;
      -o | --out) [ $# -ge 2 ] || die "thieu gia tri sau $1" 2; out=$2; shift 2 ;;
      --voice) [ $# -ge 2 ] || die "thieu gia tri sau --voice" 2; shift 2 ;;
      # tts khong nhan dang --opt=value; bao loi ro thay vi parse roi bo khong dung.
      --lang=* | --out=* | --voice=*) die "dang --opt=value khong duoc ho tro, dung '--opt value': $1" 2 ;;
      -h | --help) usage; exit 0 ;;
      --) shift; break ;;
      *) shift ;;
    esac
  done
}
parse_args "$@"

case $lang in
  vi) want_rate=24000 ;;
  en) want_rate=44100 ;;
  *) want_rate="" ;;
esac

set +e
"$TTS_BIN" "$@"
rc=$?
set -e
# Giu nguyen exit code cua tts (0/1/2/3); khong retry, khong fallback.
[ "$rc" -eq 0 ] || exit "$rc"

# tts exit 0 nhung thieu lang/out thi khong co gi de kiem.
[ -n "$want_rate" ] && [ -n "$out" ] || exit 0

[ -f "$out" ] || die "tts exit 0 nhung khong thay file ra: $out" 4
[ "$(wc -c <"$out")" -gt 0 ] || die "file ra rong (0 byte): $out" 4

info=$(ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_fmt,sample_rate,channels -of csv=p=0 "$out" 2>&1) ||
  die "ffprobe khong doc duoc $out: $info" 4

old_ifs=$IFS
IFS=,
set -- $info
IFS=$old_ifs
fmt=${1:-}
rate=${2:-}
ch=${3:-}

[ "$fmt" = "s16" ] || die "sample format sai: can s16, gap '${fmt:-?}' ($out)" 4
[ "$rate" = "$want_rate" ] || die "sample rate sai: can $want_rate cho '$lang', gap '${rate:-?}' ($out)" 4
[ "$ch" = "1" ] || die "phai la mono, gap '${ch:-?}' kenh ($out)" 4

exit 0
