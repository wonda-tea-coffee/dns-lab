# 03 · Unbound が委任をたどる様子を観察する

[Lab 02](../02-authoritative/) で手動でたどった委任を Unbound に任せる。
最終回答の TTL だけが切れたとき、どのサーバーに問い合わせ直すだろう？

| サービス | 役割 | Docker 内の IPv4 | WSL からのポート |
|---|---|---|---:|
| unbound | フルリゾルバー | 172.30.53.40 | 4053 |
| root | `.` の権威 | 172.30.53.10 | 1053 |
| lgtm | `lgtm.` の権威 | 172.30.53.20 | 2053 |
| kanzen | `kanzen.lgtm.` の権威 | 172.30.53.30 | 3053 |

コンテナ間は UDP/TCP 53 番。ホストには 127.0.0.1 だけで公開する。
[Unbound の設定](conf/unbound.conf) はローカルの [root hints](conf/root.hints) を使い、外部 DNS への転送は行わない。未署名のラボなので DNSSEC 検証は無効にしている。

## 起動とログ

Docker Compose と dig を使う。ホストの DNS 設定は変更しない。
Lab 02 と同じ Compose プロジェクトで権威サーバー3台とゾーンファイルを共有する。

```bash
cd labs/03-resolver
docker compose up -d --build
docker compose ps
docker compose logs --tail 0 -f unbound
```

ログを開いたまま、別の端末でも `labs/03-resolver` に移動して以下を実行する。
各回の `sending query` と `reply from` を見比べよう。

## 1. キャッシュが空のとき、残っているとき、期限切れのとき

[kanzen.zone](../02-authoritative/zones/kanzen.zone) では最終回答の A だけ TTL が10秒。委任の NS とグルーは300秒。

```bash
docker compose restart unbound
sleep 1
dig @127.0.0.1 -p 4053 dns.kanzen.lgtm. A
sleep 3
dig @127.0.0.1 -p 4053 dns.kanzen.lgtm. A
sleep 9
dig @127.0.0.1 -p 4053 dns.kanzen.lgtm. A
```

Unbound 1.26.3 での実測。3回とも回答は `192.0.2.1`。

| 初回からの経過 | A の残り TTL | Unbound が問い合わせた相手 |
|---|---:|---|
| 初回 | 10秒 | root → lgtm → kanzen |
| 約3秒 | 6秒 | なし |
| 約13秒 | 10秒 | kanzen のみ |

dig は再帰を依頼し、Unbound が反復問い合わせを行う。応答は `qr rd ra`。Unbound はこの名前の権威ではないので `aa` は付かない。

初回のログから主な問い合わせを抜粋した。

```text
info: sending query: . NS IN
info: sending query: lgtm. A IN
info: sending query: kanzen.lgtm. A IN
info: sending query: dns.kanzen.lgtm. A IN
```

- **Priming** では root hints を手がかりにルートの NS を取得し、探索の起点を最新の情報にする。
- **QNAME Minimisation** では各権威サーバーに知らせる名前を必要な範囲に絞る。root に尋ねるのは `lgtm.` まで。
- 3回目は委任先とその IP がまだキャッシュに残っていたため、kanzen に直接問い合わせた。

## 2. 存在しない名前とレコードタイプ

```bash
docker compose restart unbound
sleep 1
dig @127.0.0.1 -p 4053 nothing.kanzen.lgtm. A
sleep 5
dig @127.0.0.1 -p 4053 dns.kanzen.lgtm. AAAA
dig @127.0.0.1 -p 4053 dns.kanzen.lgtm. AAAA
```

- `nothing` は名前が存在しないので NXDOMAIN。
- `dns` は名前が存在し、AAAA がないので NOERROR かつ ANSWER 0件（NODATA）。
- 同じ AAAA を続けて聞くと、ネガティブキャッシュが使われ、権威への再問い合わせはなかった。

否定応答の TTL は SOA 自身の TTL と MINIMUM の小さい方で、ここでは300秒。
5秒差で NXDOMAIN と NODATA を調べると、AUTHORITY の SOA の残り TTL は300秒、295秒だった。キャッシュを空にして順番を逆にしても同じ結果になった。
どちらの順番でも2種類目の問い合わせは権威に届いていた。SOA の残り TTL だけでキャッシュヒットを判断せず、送信ログも確認しよう。

## 3. 権威サーバーを停止する

次のブロックはまとめて実行する。途中で中断した場合も `docker compose start kanzen` で復旧できる。

```bash
docker compose restart unbound
sleep 1
dig @127.0.0.1 -p 4053 dns.kanzen.lgtm. A
docker compose stop kanzen
dig @127.0.0.1 -p 4053 dns.kanzen.lgtm. A
sleep 11
dig @127.0.0.1 -p 4053 dns.kanzen.lgtm. A +tries=1 +time=40
docker compose start kanzen
sleep 1
dig @127.0.0.1 -p 3053 dns.kanzen.lgtm. A +norecurse
dig @127.0.0.1 -p 4053 dns.kanzen.lgtm. A
```

停止直後は残り TTL 9秒で NOERROR。期限切れ後は dig が40秒でタイムアウトし、Unbound のログには `return error response SERVFAIL` が残った。応答を待つ時間によって見え方が変わる。名前解決の失敗から、名前が存在しないとは判断できない。復旧後は再び A が返った。

## 終了

ログの追跡は Ctrl+C で終了する。Lab 02 と共有する3台を含めて片付けるには、このディレクトリで `docker compose down` を実行する。
