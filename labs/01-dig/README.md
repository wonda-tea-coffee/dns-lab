# 01 · dig で応答を読む

同じ名前を5秒後にもう一度引くと、TTL はどうなるだろう？

## 準備

Ubuntu / WSL で dig が入っていなければ、次を実行する。

```sh
sudo apt update
sudo apt install dnsutils
```

## 1. どこから答えが返った？

```sh
dig example.com. A
sleep 5
dig example.com. A
```

- 末尾の SERVER で dig が直接問い合わせた相手を確認する。
- ANSWER SECTION の名前の右にある数字が TTL（秒）。同じ IP の行で比べてみる。
- TTL が約5秒減っていれば、同じキャッシュから返った可能性がある。途中でキャッシュが更新されたり、別のサーバーが応答したりすることもある。

## 2. 同じ名前で何が変わる？

```sh
dig example.com. NS
dig example.com. A +dnssec
```

NS の応答で権威サーバー名を探す。次に A の応答を手順1と比べて、OPT の do、ヘッダーの ad、ANSWER の RRSIG がそれぞれあるか記録する。

+dnssec は DNSSEC 関連の情報も返してほしいと伝える指定。dig 自身が署名を検証するわけではない。

## 3. 委任をたどる（任意）

```sh
dig +trace example.com. A
```

ルート、com.、example.com. の順に、各段階でどのサーバーから何を教わったか追ってみる。外部 DNS への直接通信が制限されている環境では途中で止まることがある。
