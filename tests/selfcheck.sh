#!/bin/sh
# Self-check voice-studio. Chay duoc khi runner co `tts` + `ffprobe`.
# In PASS/FAIL tung ca kem ly do; exit != 0 neu co FAIL.
set -u

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TTS_SH="$ROOT/scripts/tts.sh"
SRC_HOME=${TTS_HOME:-/usr/local/lib/pi-runner/tts}
TTS_BIN=${TTS_BIN:-tts}

fail=0
ok() { printf 'PASS  %s\n' "$1"; }
bad() {
  printf 'FAIL  %s\n' "$1"
  [ -n "${2:-}" ] && printf '      %s\n' "$2"
  fail=1
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# --- Ca 0: moi truong ---
if command -v "$TTS_BIN" >/dev/null 2>&1; then ok "tts co trong PATH ($(command -v "$TTS_BIN"))"; else bad "thieu tts trong PATH — khong chay duoc ca nao"; printf '\n1 FAIL\n'; exit 1; fi
if command -v ffprobe >/dev/null 2>&1; then ok "ffprobe co trong PATH"; else bad "thieu ffprobe"; printf '\n1 FAIL\n'; exit 1; fi

rate_of() {
  ffprobe -v error -select_streams a:0 -show_entries stream=sample_rate -of csv=p=0 "$1" 2>/dev/null
}
fmt_of() {
  ffprobe -v error -select_streams a:0 -show_entries stream=sample_rate,sample_fmt,channels -of csv=p=0 "$1" 2>/dev/null
}
dur_of() {
  ffprobe -v error -show_entries format=duration -of csv=p=0 "$1" 2>/dev/null
}

# --- Ca duong tinh qua wrapper: vi + en ---
positive() {
  lang=$1 want=$2 text=$3 out=$TMP/$1.wav
  err=$(sh "$TTS_SH" --lang "$lang" -o "$out" "$text" 2>&1)
  rc=$?
  if [ "$rc" -ne 0 ]; then bad "wrapper $lang exit $rc (mong 0)" "$err"; return; fi
  if [ ! -s "$out" ]; then bad "wrapper $lang khong sinh file" ""; return; fi
  got=$(fmt_of "$out")
  d=$(dur_of "$out")
  case $got in
    "s16,$want,1")
      if awk "BEGIN{exit !($d > 0)}"; then ok "wrapper $lang: s16/${want}Hz/mono, duration ${d}s"; else bad "wrapper $lang duration <= 0 ($d)"; fi ;;
    *) bad "wrapper $lang dinh dang sai: can s16,$want,1 — gap '$got'" "" ;;
  esac
}
positive vi 24000 "Xin chao, day la ban kiem tra giong noi tieng Viet."
positive en 44100 "Hello, this is an English voice check."

# --- Ca duong tinh qua stdin: text dai khong truyen lam tham so ---
out=$TMP/vi-stdin.wav
err=$(printf '%s\n' "Dong mot cua kich ban." "Dong hai cua kich ban." | sh "$TTS_SH" --lang vi -o "$out" 2>&1)
rc=$?
if [ "$rc" -eq 0 ] && [ -s "$out" ] && [ "$(fmt_of "$out")" = "s16,24000,1" ]; then
  ok "stdin vi: doc text tu stdin, s16/24000/mono"
else
  bad "stdin vi: exit $rc, dinh dang '$(fmt_of "$out")'" "$err"
fi

# --- Ca am tinh: ngon ngu khong co engine => exit 3, khong sinh file, khong fallback ---
# dung TTS_HOME gia chi co engine cua ngon ngu kia; voices symlink de khong copy model.
make_home_without() {
  drop=$1 h=$TMP/home-without-$1
  mkdir -p "$h"
  while read -r l e m; do
    case $l in ''|'#'*) continue ;; esac
    [ "$l" = "$drop" ] || printf '%s %s %s\n' "$l" "$e" "$m" >>"$h/engines.conf"
  done <"$SRC_HOME/engines.conf"
  ln -s "$SRC_HOME/voices" "$h/voices"
}
missing_engine() {
  lang=$1 other=$2
  make_home_without "$lang"
  h=$TMP/home-without-$lang out=$TMP/missing-$lang.wav
  if ! grep -q "^$other " "$h/engines.conf"; then
    bad "thieu-engine $lang: TTS_HOME gia khong co dong $other, ca test vo nghia" ""; return
  fi
  # qua wrapper, khong goi thang tts: ca nay kiem ca viec wrapper giu nguyen exit code
  err=$(TTS_HOME="$h" sh "$TTS_SH" --lang "$lang" -o "$out" "test" 2>&1)
  rc=$?
  if [ "$rc" -ne 3 ]; then bad "thieu-engine $lang (qua wrapper): exit $rc (mong 3)" "$err"
  elif [ -e "$out" ]; then bad "thieu-engine $lang: exit 3 nhung van sinh file $out (fallback?)" ""
  else ok "thieu-engine $lang (qua wrapper): exit 3, khong sinh file, khong fallback"; fi
}
missing_engine vi en
missing_engine en vi

# --- Ca am tinh: text rong => exit 1, khong sinh file (qua wrapper) ---
out=$TMP/empty.wav
err=$(sh "$TTS_SH" --lang vi -o "$out" "" 2>&1)
rc=$?
if [ "$rc" -eq 1 ] && [ ! -e "$out" ]; then ok "text rong (qua wrapper): exit 1, khong sinh file"
else bad "text rong (qua wrapper): exit $rc (mong 1), file ton tai? $([ -e "$out" ] && echo co || echo khong)" "$err"; fi

# --- Ca am tinh: voice khong ton tai => exit 2, khong sinh file (qua wrapper) ---
out=$TMP/badvoice.wav
err=$(sh "$TTS_SH" --lang vi -o "$out" --voice "Khong Co Giong Nay" "test" 2>&1)
rc=$?
if [ "$rc" -eq 2 ] && [ ! -e "$out" ]; then ok "voice khong ton tai (qua wrapper): exit 2, khong sinh file"
else bad "voice khong ton tai (qua wrapper): exit $rc (mong 2)" "$err"; fi

# --- Ca am tinh: lang khong hop le => exit 2, khong sinh file (qua wrapper) ---
out=$TMP/badlang.wav
err=$(sh "$TTS_SH" --lang fr -o "$out" "test" 2>&1)
rc=$?
if [ "$rc" -eq 2 ] && [ ! -e "$out" ]; then ok "lang khong hop le (qua wrapper): exit 2, khong sinh file"
else bad "lang khong hop le (qua wrapper): exit $rc (mong 2)" "$err"; fi

# --- Ca am tinh: wrapper tra DUNG code cua tts, khong nuot (exit 1,2,3) ---
# chay ca hai duong tren cung input va so sanh: lech = wrapper nuot code.
cmp_case() {
  label=$1 want=$2 home=$3
  shift 3
  if [ -n "$home" ]; then
    TTS_HOME=$home "$TTS_BIN" "$@" -o "$TMP/cmp-tts.wav" >/dev/null 2>&1
  else
    "$TTS_BIN" "$@" -o "$TMP/cmp-tts.wav" >/dev/null 2>&1
  fi
  a=$?
  if [ -n "$home" ]; then
    TTS_HOME=$home sh "$TTS_SH" "$@" -o "$TMP/cmp-wrap.wav" >/dev/null 2>&1
  else
    sh "$TTS_SH" "$@" -o "$TMP/cmp-wrap.wav" >/dev/null 2>&1
  fi
  b=$?
  if [ "$a" -eq "$want" ] && [ "$b" -eq "$a" ]; then
    ok "wrapper giu nguyen exit $want cua tts ($label)"
  else
    bad "wrapper lech exit o ca $label: tts=$a wrapper=$b (mong ca hai $want)" ""
  fi
  rm -f "$TMP/cmp-tts.wav" "$TMP/cmp-wrap.wav"
}
cmp_case "text rong" 1 "" --lang vi ""
cmp_case "voice sai" 2 "" --lang vi --voice "Khong Co Giong Nay" "test"
cmp_case "thieu engine vi" 3 "$TMP/home-without-vi" --lang vi "test"

# --- Ca am tinh: wrapper phat hien file ra sai => exit 4, khong ghi de file ---
# stub 'tts' sinh WAV 16kHz stereo, sai ca sample rate lan kenh.
stub=$TMP/stub-tts
cat >"$stub" <<'EOF'
#!/bin/sh
out=""
while [ $# -gt 0 ]; do case $1 in -o|--out) out=$2; shift 2 ;; *) shift ;; esac; done
[ -n "$out" ] || exit 2
ffmpeg -nostdin -v error -f lavfi -i "sine=frequency=440:duration=0.3:sample_rate=16000" \
  -ac 2 -c:a pcm_s16le -y "$out" || exit 2
EOF
chmod +x "$stub"
out=$TMP/stub-out.wav
err=$(TTS_BIN="$stub" sh "$TTS_SH" --lang vi -o "$out" "test" 2>&1)
rc=$?
if [ "$rc" -eq 4 ] && [ -e "$out" ] && [ "$(fmt_of "$out")" = "s16,16000,2" ]; then
  ok "wrapper chan file sai dinh dang: exit 4, file giu nguyen (khong ghi de)"
else
  bad "wrapper file sai dinh dang: exit $rc (mong 4), dinh dang '$(fmt_of "$out")'" "$err"
fi

# --- Ca am tinh: thieu tts => exit 5 ---
err=$(TTS_BIN="$TMP/khong-ton-tai" sh "$TTS_SH" --lang vi -o "$TMP/x.wav" "test" 2>&1)
rc=$?
if [ "$rc" -eq 5 ] && [ ! -e "$TMP/x.wav" ]; then ok "thieu tts: exit 5, bao ro rang"
else bad "thieu tts: exit $rc (mong 5)" "$err"; fi

printf '\n'
if [ "$fail" -eq 0 ]; then printf 'OK — tat ca ca PASS\n'; exit 0; fi
printf 'CO CA FAIL\n'; exit 1
