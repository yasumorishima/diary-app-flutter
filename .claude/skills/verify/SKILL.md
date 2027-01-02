---
name: verify
description: アプリの画面を実際に動かして確かめる。見本の日記を入れた Web 版を作り、Playwright で操作して画面写真を撮る。lib/screens・lib/widgets・lib/utils/theme.dart を変えたときに使う。
---

# 画面を動かして確かめる

リポジトリの中では作らない（生成ファイルが混ざる）。一時フォルダの `tasks/<作業名>/app` にコピーして作る。

## 手順

1. `git archive HEAD | tar x -C <app>` でコピーし、まだ commit していない変更があれば上から写す
2. このフォルダの `demo_main.dart` を `<app>/lib/` に置く
3. `<app>/lib/main.dart` の `Hive.registerAdapter(XxxAdapter());` を `if (!Hive.isAdapterRegistered(XxxAdapter().typeId)) Hive.registerAdapter(XxxAdapter());` に変える（見本の入口が先に登録するため。コピーの中だけ）
4. `<app>` で `flutter build web --release -t lib/demo_main.dart --no-wasm-dry-run`
5. `<app>/build/web` で `python3 -m http.server 8765`
6. `node screens.js <保存先>` で「日記のまち」を明るい画面・ダーク × 6 つの角度で撮る。ほかの画面は `tap(p, '<ボタンの名前>')` をつないで開く

URL の引数: `seed=1` 見本の日記 30 件、`town=1` さらに 1 年分、`lang=ja` などの言語、`fresh=1` 初回の案内から、`furigana=0` ふりがなを切った状態（最初は入っている）。

## 合格の条件（日記のまち）

- 12 か月の名前が、12 枚すべてで読める
- ブロックやふきだしが、見出し・下のカード・画面の端で切れていない
- 変えた画面は、明るい画面とダークの両方を自分の目で見る

## 合格の条件（ふりがな）

- 幅 320 と 360、明るい画面とダークで、ふりがなが上の行や枠に重ならない・切れない
- 日記の本文（過去の今日・ランダム・検索・カレンダー・日記のまち）にも付く。入力欄とタグには付かない。オフと日本語以外の言語では見た目が前と同じ
- 本文の読みをまちがえたら、語なら `tool/furigana_dict/extra.txt`、前後で決まるものなら `lib/services/reading_rules.dart` を直し、`test/diary_readings.txt` に正解の文を足す
- 文字を大きくした画面は、ページの開いた直後に `document.documentElement.style.fontSize = '20.8px'`（1.3 倍）で確かめる
- 日本語の文を足したら `lib/utils/furigana.dart` に読みを足し、`test/furigana_readings.txt` も直す（足りないとテストが落ちる）。「書いた日」と「書いた日記」のように、語の切れ目で読みが変わるものに注意する

## 証拠

変える前と後を同じ角度で並べた 1 枚を user に見せる。Web 版なので、実機のなめらかさと指での押しやすさは「確かめていない」と書く。
