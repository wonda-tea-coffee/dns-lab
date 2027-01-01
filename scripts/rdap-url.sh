#!/usr/bin/env bash
# IANA の対応表から RDAP を引き、未掲載の TLD は WHOIS に切り替える。
set -euo pipefail
export LC_ALL=C

url_only=0
if [[ ${1:-} == --url ]]; then url_only=1; shift; fi
if (( $# != 1 )); then
  echo "使い方: bash $0 [--url] <works | .works | example.works>" >&2
  exit 2
fi

name=${1%.}
name=${name#.}
# LC_ALL=C では非 ASCII 文字をバイト単位で判定する。
if [[ $name =~ [^[:print:][:cntrl:]] ]]; then
  if ! command -v python3 >/dev/null; then
    echo "国際化ドメイン名には Python 3 と python3-idna が必要です。" >&2
    exit 1
  fi
  name=$(python3 -X utf8 - "$name" <<'PY'
import sys
try:
    import idna
except ImportError:
    sys.exit("国際化ドメイン名には sudo apt install python3-idna が必要です。")
try:
    print(idna.encode(sys.argv[1], uts46=True, std3_rules=True).decode("ascii"))
except idna.IDNAError:
    print("国際化ドメイン名を変換できません。入力を確認してください。", file=sys.stderr)
    sys.exit(2)
PY
  )
fi
if [[ $name == -* || $name == *.-* || ! $name =~ ^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)*$ ]]; then
  echo "URL ではなくドメイン名か TLD を指定してください（国際化ドメイン名は Punycode）。" >&2
  exit 2
fi
tld=${name##*.}

# services の各要素は [TLD の配列, ベース URL の配列]。
urls=$(curl -fsSL --max-time 20 https://data.iana.org/rdap/dns.json |
  jq -r --arg tld "$tld" '
    .services[] | select(.[0] | index($tld | ascii_downcase)) | .[1][]
  ')

# WHOIS は TCP/43 で一行送り、サーバーが接続を閉じるまで読む。
whois_query() {
  timeout 20 bash -c '
    exec 3<>"/dev/tcp/$1/43" || exit 1
    printf "%s\\r\\n" "$2" >&3 || exit 1
    cat <&3
  ' _ "$1" "$2"
}

if [[ -z $urls ]]; then
  if ! command -v timeout >/dev/null; then
    echo "WHOIS への切り替えには GNU timeout が必要です。" >&2
    exit 1
  fi
  tld=$(printf '%s' "$tld" | tr 'A-Z' 'a-z')
  if [[ $tld == jp ]]; then
    server=whois.jprs.jp
  else
    if ! info=$(whois_query whois.iana.org "$tld"); then
      echo "IANA WHOIS への接続に失敗しました（TCP/43）。" >&2
      exit 1
    fi
    server=$(awk 'tolower($1) == "whois:" {sub(/\r$/, "", $2); print $2; exit}' <<< "$info")
  fi
  if [[ ! $server =~ ^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+$ ]]; then
    echo ".$tld の RDAP・WHOIS 窓口を確認できませんでした。" >&2
    exit 1
  fi
  if [[ $name != *.* || $url_only == 1 ]]; then
    printf 'whois://%s\n' "$server"
    exit 0
  fi
  echo "RDAP 未掲載のため WHOIS を使用します（$server）。" >&2
  query=$name
  # JPRS の英語表示では汎用 JP は Registrant、属性型 JP は Organization を見る。
  if [[ $tld == jp ]]; then query="$name/e"; fi
  if ! record=$(whois_query "$server" "$query") || [[ -z $record ]]; then
    echo "WHOIS の応答を取得できませんでした（$server TCP/43）。" >&2
    exit 1
  fi
  # WHOIS の形式はレジストリごとに異なるため原文を残す。
  printf '%s\n' "$record" | tr -d '\r'
  exit 0
fi
if [[ $name != *.* || $url_only == 1 ]]; then
  printf '%s\n' "$urls"
  exit 0
fi

# 照会先が返した別ドメインの情報を混ぜない。
lookup() {
  curl -fsS --proto '=https' --max-time 20 -H 'Accept: application/rdap+json' "$1" |
    jq -ce --arg name "$name" '
      select(.objectClassName == "domain" and
        ((.ldhName | ascii_downcase) == ($name | ascii_downcase)))'
}

registry=''
while IFS= read -r base; do
  [[ $base == https://* ]] || continue
  endpoint="${base%/}/domain/$name"
  if registry=$(lookup "$endpoint"); then break; fi
  registry=''
done <<< "$urls"
if [[ -z $registry ]]; then
  echo "登録情報を確認できません。登録単位のドメイン名と HTTP エラーを確認してください。" >&2
  exit 1
fi

# レジストリで省略された登録者情報がレジストラ側にある場合がある。
related=$(jq -r '[.links[]? | select(.rel == "related") | .href |
  select(type == "string" and startswith("https://"))][0] // empty' <<< "$registry")
registrar='{}'
result='照会先の記載なし'
if [[ -n $related ]]; then
  if registrar=$(lookup "$related"); then
    result='照会成功'
  else
    registrar='{}'
    result='照会失敗（レジストリの情報のみ）'
  fi
fi

printf '%s\n' "$registrar" "$registry" | jq -rs --arg result "$result" --arg url "$endpoint" --arg link "$related" '
  def values_for($role; $field):
    .[] | .entities[]? | select((.roles // []) | index($role)) |
    .vcardArray[1][]? | select(.[0] == $field) | .[3] |
    if type == "array" then flatten | join(" ") else . end |
    strings | select(length > 0);
  def contact($role; $field):
    [values_for($role; $field)] as $all |
    ([$all[] | select(test("redacted|not disclosed|data protected|^private$";"i") | not)][0]
      // (if ($all|length)>0 then "非公開" else "公開情報に記載なし" end));
  def date_for($action):
    ([reverse[] | .events[]? | select(.eventAction == $action) | .eventDate][0] // "記載なし");
  [
    ["ドメイン", .[1].ldhName],
    ["登録者名", contact("registrant"; "fn")],
    ["登録者組織", contact("registrant"; "org")],
    ["レジストラ", contact("registrar"; "fn")],
    ["登録日", date_for("registration")],
    ["有効期限", date_for("expiration")],
    ["最終変更日", date_for("last changed")],
    ["状態", (.[1].status // [] | join(", "))],
    ["レジストリRDAP", $url],
    ["レジストラRDAP", $result, $link]
  ][] | @tsv'
