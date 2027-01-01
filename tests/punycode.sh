#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname -- "$0")/.."
check() {
  local actual
  actual=$(bash scripts/punycode.sh "$1")
  [[ $actual == "$2" ]] || { echo "$1: $actual != $2" >&2; exit 1; }
}
check 日本語.jp. xn--wgv71a119e.jp
check 本日 xn--wgv61a
check 日本 xn--wgv71a
check あああ。jp xn--l8jaa.jp
check bücher.de xn--bcher-kva.de
check 例え.テスト xn--r8jz45g.xn--zckzah
check xn--wgv71a119e.jp xn--wgv71a119e.jp
check example.com example.com
for invalid in 'https://日本語.jp' '日本語..jp' '-例.jp' '例.jp..' "$(printf '%060d' 0)あ.jp"; do
  if bash scripts/punycode.sh "$invalid"; then
    echo "不正な入力を受理: $invalid" >&2
    exit 1
  fi
done
echo OK
