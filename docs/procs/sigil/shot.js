const { chromium } = require('playwright');
(async () => { const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1500, height: 800 }, deviceScaleFactor: 1 });
await p.goto('file://' + __dirname + '/sheet.html'); await p.screenshot({ path: process.argv[2], fullPage: true }); await b.close(); })();
