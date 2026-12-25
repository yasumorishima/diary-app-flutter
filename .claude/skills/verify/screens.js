// 使い方: node screens.js <保存先のフォルダ>（localhost:8765 で build/web を配っておく）
const { chromium } = require('playwright');
const out = process.argv[2];

async function tap(p, name, wait = 1200) {
  const box = await p.locator(`flt-semantics [aria-label="${name}"], flt-semantics [role="button"]:has-text("${name}")`).first().boundingBox();
  if (!box) throw new Error('not found: ' + name);
  await p.mouse.click(box.x + box.width / 2, box.y + box.height / 2);
  await p.waitForTimeout(wait);
}

(async () => {
  const b = await chromium.launch();
  await Promise.all(['light', 'dark'].map(async (theme) => {
    const p = await b.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, locale: 'ja-JP' });
    await p.goto('http://localhost:8765/?seed=1&town=1&lang=ja');
    await p.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 30000 });
    await p.waitForTimeout(4000);
    // 読み上げ用の木を出すと、名前でボタンを探せる
    await p.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
    await p.waitForTimeout(800);
    if (theme === 'dark') await tap(p, 'ダークモードにする');
    await tap(p, 'ふりかえり');
    await tap(p, '日記のまち', 3500);
    // 横の動き＝向き（0 / ななめ / 横）、縦の動き＝高さ（いちばん低い角度まで）
    let i = 0;
    for (const dy of [0, -160]) for (const dx of [0, 60, 150]) {
      await tap(p, '向きを元に戻す', 250);
      if (dx || dy) {
        await p.mouse.move(120, 400); await p.mouse.down();
        await p.mouse.move(120 + dx, 400 + dy, { steps: 10 }); await p.mouse.up();
      }
      await p.mouse.move(195, 60); await p.waitForTimeout(400);
      await p.screenshot({ path: `${out}/${theme}_${i++}.png` });
    }
  }));
  await b.close();
})().catch((e) => { console.error(e); process.exit(1); });
