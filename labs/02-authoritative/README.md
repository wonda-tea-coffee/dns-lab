# 02 · dns.kanzen.lgtm. の委任を手でたどる

WSL の dig で同じ A レコードを3台に順番に尋ねる。目標は最後の1台から 192.0.2.1 を権威応答で受け取ること。フルリゾルバーはまだ置かない。Windows や WSL の DNS 設定は変更不要。

## 書くのは zones/ の3ファイル

| ファイル | ゾーン | NS の名前 | Docker 内の IPv4 | WSL のポート |
|---|---|---|---|---|
| [root.zone](zones/root.zone) | `.` | `ns.root.` | 172.30.53.10 | 1053 |
| [lgtm.zone](zones/lgtm.zone) | `lgtm.` | `ns.lgtm.` | 172.30.53.20 | 2053 |
| [kanzen.zone](zones/kanzen.zone) | `kanzen.lgtm.` | `ns.kanzen.lgtm.` | 172.30.53.30 | 3053 |

各ゾーンに TTL、SOA、ゾーン自身の NS とそのアドレスを用意する。ゾーンの起点は設定済み。絶対名の末尾のドットに注意しよう。サーバーの IP と最終回答の IP は別々に考える。

Docker Compose v2 を使い、このディレクトリで実行する。最初はコメントだけなので、書けたものから起動しよう。起動時に BIND / NSD がゾーンの構文をチェックする。

### 1. root.zone に lgtm. への委任を追加

```bash
docker compose up -d --build root
dig @127.0.0.1 -p 1053 dns.kanzen.lgtm. A +norecurse
```

ANSWER が空でも、AUTHORITY に次の NS、ADDITIONAL にその IP（グルー）があれば成功。WSL からは上の表でその IP に対応する公開ポートを使う。コンテナ間では全台とも53番。

### 2. lgtm.zone に kanzen.lgtm. への委任を追加

```bash
docker compose up -d --build lgtm
dig @127.0.0.1 -p 2053 dns.kanzen.lgtm. A +norecurse
```

委任先の NS とグルーがどう変わったか比較しよう。

### 3. kanzen.zone に目的のホストを追加

```bash
docker compose up -d --build kanzen
dig @127.0.0.1 -p 3053 dns.kanzen.lgtm. A +norecurse
```

flags の aa と ANSWER の 192.0.2.1 を確認する。3台への直接問い合わせなので、最後の応答だけでは親の委任が正しいかは分からない。

## 書き直したら

```bash
docker compose restart root  # 変更したサービス名を指定
docker compose ps -a
docker compose logs root
```

3ファイルを先に書いた場合は `docker compose up -d --build` で一括起動できる。終了は `docker compose down`。ゾーンファイルは手元に残る。
