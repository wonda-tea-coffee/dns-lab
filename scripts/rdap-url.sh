#!/usr/bin/env bash
# IANA の対応表から TLD の RDAP ベース URL を探す。
set -euo pipefail
export LC_ALL=C

if (( $# != 1 )); then
  echo "使い方: bash $0 <works | .works | example.works>" >&2
  exit 2
fi

name=${1%.}
name=${name#.}
if [[ ! $name =~ ^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)*$ ]]; then
  echo "URL ではなくドメイン名か TLD を指定してください（国際化ドメイン名は Punycode）。" >&2
  exit 2
fi
tld=${name##*.}

# services の各要素は [TLD の配列, ベース URL の配列]。
urls=$(curl -fsSL --max-time 20 https://data.iana.org/rdap/dns.json |
  jq -r --arg tld "$tld" '
    .services[] | select(.[0] | index($tld | ascii_downcase)) | .[1][]
  ')

if [[ -z $urls ]]; then
  echo ".$tld の RDAP は IANA の対応表に掲載されていません。" >&2
  exit 1
fi
printf '%s\n' "$urls"
