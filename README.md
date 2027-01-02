# dns-lab

『DNSがよくわかる教科書 第2版』を読みながら、名前解決の仕組みを手元で確かめる。

## 最初の実験

[01 · dig で応答を読む](labs/01-dig/) から始める。手元に dig があれば、まずはこの一行。

```sh
dig example.com. A
```

気になったことは [読書メモのひな形](notes/template.md) をコピーして、章ごとに notes/chapter01.md などに残す。

## RDAP・WHOIS でドメインの登録情報を調べる

[Bash スクリプト](scripts/rdap-url.sh) を使う。curl と jq が必要。WHOIS には GNU timeout と Bash の /dev/tcp を使う（Ubuntu / WSL 向け）。

```bash
# 公開されている登録者名・組織名、レジストラ、登録日、有効期限、最終変更日、状態
bash scripts/rdap-url.sh feecle.works

# RDAP 未掲載なら自動で WHOIS に切り替える
bash scripts/rdap-url.sh example.jp
bash scripts/rdap-url.sh example.co.jp

# 自作の Bash 版で変換のみ、または登録情報を照会
bash scripts/punycode.sh 日本語.jp.  # xn--wgv71a119e.jp
bash scripts/rdap-url.sh 日本語.jp.

# 問い合わせ先だけを見る（HTTPS または whois://）
bash scripts/rdap-url.sh --url example.jp
bash scripts/rdap-url.sh --url feecle.works
bash scripts/rdap-url.sh .works
```

[IANA の対応表](https://data.iana.org/rdap/dns.json) から TLD の照会先を探し、登録単位のドメイン名でレジストリに問い合わせる。応答の links に HTTPS の related リンクがあれば、先頭の1件をレジストラの照会先としてたどる。登録者欄はレジストラの公開情報を優先し、日付はレジストリの情報を優先する。

IANA の RDAP 対応表に掲載がない場合だけ WHOIS に切り替える。JP は [JPRS WHOIS](https://jprs.jp/about/dom-search/jprs-whois/whois-guide-usage.html) に直接、他の TLD は whois.iana.org で窓口を確認してから照会する。WHOIS は平文の TCP/43 を使用する。応答形式が統一されていないため原文を表示する。JP は英語表示で、汎用 JP なら Registrant、co.jp なら Organization を確認する。

- RDAP では登録者名と組織名は別々に表示する。非公開や代理登録の場合、実際の保有者を特定できないことがある。
- レジストラの照会に失敗してもレジストリの結果は表示する。対応表に掲載がない場合や照会に失敗した場合も、未登録とは限らない。
- URL や www 付きのホスト名ではなく登録したドメイン名を渡す。国際化ドメイン名は日本語でも Punycode でも指定できる。

### Punycode を自作する

[scripts/punycode.sh](scripts/punycode.sh) は [RFC 3492 §6.3](https://www.rfc-editor.org/rfc/rfc3492#section-6.3) の符号化を Bash で実装した。WSL / Ubuntu の C.UTF-8 で動作し、Python や idn2 は不要。テストは `bash tests/punycode.sh` で実行できる。

「日本」と「本日」はどちらもコードポイントの小さい「日」から処理する。「本」の挿入位置が異なるため、結果はそれぞれ `xn--wgv71a` と `xn--wgv61a` になる。

入力には正規化済みのドメイン名を使う。Unicode 正規化、UTS #46 の完全なマッピング、IDNA の禁止文字・文脈・双方向文字の検査は行わない。結合文字などを含むとブラウザと異なる名前を照会する場合がある。

## 検証記録

- 2027-01-01 · [Chrome で入力した覚えのない www. はいつ付いたのか](labs/01-dig/chrome-www.md) — dig、DevTools、閲覧履歴から遷移先を切り分ける。

## 実験計画

| 番号 | テーマ | 確かめたいこと |
| --- | --- | --- |
| 01 | dig | 誰が答えた？ TTL はどう変わる？ |
| 02 | [権威 DNS](labs/02-authoritative/) | BIND や NSD に自分で書いたゾーンを読み込ませる |
| 03 | [フルリゾルバー](labs/03-resolver/) | Unbound のキャッシュの有無で上流への問い合わせがどう変わるか観察する |
| 04 | メール配送 | MX の問い合わせから SMTP 配送までを Docker 内で追う |
| 05 | DNSSEC | 親の DS と子の DNSKEY の関係を検証する |

04 以降は実験するときに labs/ 以下に追加する。パケットキャプチャや端末固有の設定はコミットしない。
