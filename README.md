# dns-lab

『DNSがよくわかる教科書 第2版』を読みながら、名前解決の仕組みを手元で確かめる。

## 最初の実験

[01 · dig で応答を読む](labs/01-dig/) から始める。手元に dig があれば、まずはこの一行。

```sh
dig example.com. A
```

気になったことは [読書メモのひな形](notes/template.md) をコピーして、章ごとに notes/chapter01.md などに残す。

## RDAP の問い合わせ先を探す

[Bash スクリプト](scripts/rdap-url.sh) で [IANA の対応表](https://data.iana.org/rdap/dns.json) を検索する。curl と jq が必要。

```bash
bash scripts/rdap-url.sh works
bash scripts/rdap-url.sh .works
bash scripts/rdap-url.sh feecle.works
```

どの例も末尾の TLD を使い、レジストリの RDAP ベース URL を1行ずつ表示する。登録者情報の照会は行わない。対応表に掲載がない場合は終了コード 1 を返す。これはドメインが未登録という意味ではない。

## 検証記録

- 2027-01-01 · [Chrome で入力した覚えのない www. はいつ付いたのか](labs/01-dig/chrome-www.md) — dig、DevTools、閲覧履歴から遷移先を切り分ける。

## 実験計画

| 番号 | テーマ | 確かめたいこと |
| --- | --- | --- |
| 01 | dig | 誰が答えた？ TTL はどう変わる？ |
| 02 | 権威 DNS | BIND や NSD に自分で書いたゾーンを読み込ませる |
| 03 | フルリゾルバー | Unbound のキャッシュの有無で上流への問い合わせがどう変わるか観察する |
| 04 | 委任 | Docker Compose でルートから子ゾーンまで構築し、tcpdump で問い合わせを追う |
| 05 | DNSSEC | 親の DS と子の DNSKEY の関係を検証する |

02 以降は実験するときに labs/ 以下に追加する。パケットキャプチャや端末固有の設定はコミットしない。
