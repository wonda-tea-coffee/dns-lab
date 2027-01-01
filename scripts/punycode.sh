#!/usr/bin/env bash
# RFC 3492 §6.3。正規化済みのラベルを受け取る。IDNA の妥当性検査は別処理。
set -euo pipefail
export LC_ALL=C.UTF-8

encode_label() {
  local label=$1 digits=abcdefghijklmnopqrstuvwxyz0123456789 out=''
  local n=128 bias=72 delta=0 i c m h b q k t d
  local -a points=()
  (( ${#label} >= 1 && ${#label} <= 63 )) || return 1
  [[ $label != -* && $label != *- ]] || return 1

  # ASCII は元の順にコピーし、残りはコードポイント順に処理する。
  for ((i=0; i<${#label}; i++)); do
    local ch=${label:i:1}
    printf -v c '%d' "'$ch" || return 1
    (( c <= 0x10ffff && (c < 0xd800 || c > 0xdfff) )) || return 1
    [[ $ch != [[:space:][:cntrl:]] ]] || return 1
    if (( c < 128 )); then
      [[ $ch == [a-zA-Z0-9-] ]] || return 1
      out+=${ch,}
    fi
    points+=("$c")
  done
  b=${#out}
  h=$b
  if (( h == ${#points[@]} )); then
    printf '%s' "$out"
    return
  fi
  if (( b > 0 )); then out+='-'; fi

  while (( h < ${#points[@]} )); do
    m=1114112
    for c in "${points[@]}"; do
      if (( c >= n && c < m )); then m=$c; fi
    done
    # 既に出力した h 文字の間と両端に h+1 通りの挿入位置がある。
    delta=$((delta + (m - n) * (h + 1)))
    n=$m
    for c in "${points[@]}"; do
      if (( c < n )); then delta=$((delta + 1)); fi
      (( c == n )) || continue

      # §3.3 可変長整数。しきい値 t は 1〜26。
      q=$delta
      for ((k=36; ; k+=36)); do
        t=$((k <= bias ? 1 : k >= bias + 26 ? 26 : k - bias))
        (( q >= t )) || break
        d=$((t + (q - t) % (36 - t)))
        out+=${digits:d:1}
        q=$(((q - t) / (36 - t)))
      done
      out+=${digits:q:1}

      # §6.1 次の差分に合わせて bias を調整する。
      d=$((delta / (h == b ? 700 : 2)))
      d=$((d + d / (h + 1)))
      k=0
      while (( d > 455 )); do
        d=$((d / 35))
        k=$((k + 36))
      done
      bias=$((k + 36 * d / (d + 38)))
      delta=0
      h=$((h + 1))
    done
    delta=$((delta + 1))
    n=$((n + 1))
  done
  (( ${#out} + 4 <= 63 )) || return 1
  printf 'xn--%s' "$out"
}

if (( $# != 1 )); then
  echo "使い方: bash $0 日本語.jp." >&2
  exit 2
fi
name=${1//[。．｡]/.}
name=${name%.}
[[ $name != *$'\n'* && $name != *. && ${#name} -le 253 ]] || exit 2
IFS=. read -r -a labels <<< "$name"
result=''
for label in "${labels[@]}"; do
  encoded=$(encode_label "$label") || exit 2
  result+=${result:+.}$encoded
done
(( ${#result} > 0 && ${#result} <= 253 )) || exit 2
printf '%s\n' "$result"
