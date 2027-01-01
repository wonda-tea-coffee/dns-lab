# Chrome で入力した覚えのない www. はいつ付いたのか

2027-01-01 · Windows 版 Chrome 159 / WSL 上の dig 9.18.39（問い合わせ先 1.1.1.1）

**今回、Chrome は閲覧履歴から `www.` 付きの URL を最上位候補に選んでいた。** Enter を押す前の表示には `www.` がなくても、候補の遷移先にはすでに含まれていた。履歴を削除すると、この挙動は消えた。

## 発端

`builderwork.jp` の A レコードを引いても IP アドレスが返らない。それなのに Chrome で開くと、いつの間にか `www.builderwork.jp` が表示された。名前解決に失敗した Chrome が、先頭に `www.` を付けて再試行したのだろうか？

## 1. DNS の応答を区別する

`dig +short` では空の回答の理由が分からない。通常出力で A レコードの問い合わせ結果を比べた。ハイフンありのドメインは比較用の別ドメイン。

| 問い合わせ名 | status | ANSWER | 解釈 |
| --- | --- | ---: | --- |
| `builderwork.jp` | NOERROR | 0 | NODATA。名前はあるが A はない |
| `builder-work.jp` | NOERROR | 0 | 同上 |
| `www.builder-work.jp` | NXDOMAIN | 0 | この名前自体が存在しない |

いずれも AUTHORITY に SOA があった。WHOIS では両ドメインとも登録済み。登録の有無、特定のレコードの有無、Web サイトに接続できるかは別々に確認する。A の結果だけでは IPv6 での接続可否も分からない。

## 2. 最初のリクエストを調べる

| アドレスバーへの入力 | 観測結果 |
| --- | --- |
| `https://builderwork.jp/` | Chrome が `DNS_PROBE_FINISHED_NXDOMAIN` を表示 |
| `builderwork.jp` | Enter 前は www. なし。遷移先は `https://www.builderwork.jp/` |

DevTools の Network には最初から www. 付きのリクエストだけが表示された。www. なしの URL からの HTTP リダイレクトは観測されなかった。Network 一覧だけでは DNS 問い合わせの順序までは確定できない。

## 3. 表示と遷移先を比較する

`chrome://omnibox/` に `builderwork.jp` と入力した。エクスポートの最終結果（`done: true`）で、`combinedResults[0]` は次の内容だった（抜粋）。

```json
{
  "providerName": "HistoryURL",
  "relevance": 1414,
  "fillIntoEdit": "builderwork.jp",
  "inlineAutocompletion": "",
  "destinationUrl": "https://www.builderwork.jp/",
  "allowedToBeDefaultMatch": true
}
```

決め手は **同じ候補の `fillIntoEdit` と `destinationUrl` が違う**こと。履歴由来の候補が選ばれた時点で、遷移先には www. が付いていた。

## 4. 履歴を削除して再試行する

同じ `builderwork.jp` を再入力すると www. が付かなくなった。今回の遷移は履歴による候補選択で説明できる。初めて www. 付きの URL が履歴に入った経緯は未確認。

再検証には使い捨ての Chrome プロファイルを使えば、普段の履歴を消さずに訪問前後を比較できる。デバッグページが無効なら `chrome://chrome-urls/#internal-debug-pages` から一時的に有効化する。

## Chrome のエラー表示について

Chromium には、DNS 設定の動作確認に成功した場合にドメインが存在しないと推定して `DNS_PROBE_FINISHED_NXDOMAIN` を表示する処理がある。この表示だけでは、元の問い合わせで DNS サーバーが NXDOMAIN を返したとは断定できない。

- [Chromium の DNS 診断処理](https://chromium.googlesource.com/chromium/src/+/refs/heads/main/chrome/browser/net/dns_probe_service_factory.cc#287)
- [dig で応答を読む](README.md)
