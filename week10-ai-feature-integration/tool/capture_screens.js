// Mengambil screenshot dokumentasi dari build web (lib/main_demo.dart).
//
// Memakai Chrome DevTools Protocol langsung lewat WebSocket bawaan Node 22,
// tanpa Playwright/Puppeteer. Device metrics di-set eksplisit supaya hasilnya
// benar-benar 390x844 (bukan ukuran window browser).
//
// Pemakaian:
//   node tool/capture_screens.js <baseUrl> <outDir>
const fs = require('node:fs');
const path = require('node:path');

const baseUrl = process.argv[2] || 'http://127.0.0.1:8099/';
const outDir = process.argv[3] || path.join(__dirname, '..', 'screenshots');
const cdpBase = process.env.CDP_BASE || 'http://127.0.0.1:9222';

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function connect() {
  const list = await (await fetch(`${cdpBase}/json/list`)).json();
  const page = list.find((t) => t.type === 'page');
  if (!page) throw new Error('Tidak ada target page di Chrome');
  const ws = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    ws.onopen = resolve;
    ws.onerror = reject;
  });
  let id = 0;
  const pending = new Map();
  ws.onmessage = (event) => {
    const msg = JSON.parse(event.data);
    if (msg.id && pending.has(msg.id)) {
      const { resolve, reject } = pending.get(msg.id);
      pending.delete(msg.id);
      if (msg.error) reject(new Error(JSON.stringify(msg.error)));
      else resolve(msg.result);
    }
  };
  const send = (method, params = {}) =>
    new Promise((resolve, reject) => {
      const messageId = ++id;
      pending.set(messageId, { resolve, reject });
      ws.send(JSON.stringify({ id: messageId, method, params }));
    });
  return { send, close: () => ws.close() };
}

async function main() {
  fs.mkdirSync(outDir, { recursive: true });
  const { send, close } = await connect();

  await send('Page.enable');
  // Cache dimatikan supaya screenshot selalu memakai build terbaru, bukan
  // main.dart.js lama yang tersimpan di cache browser.
  await send('Network.enable');
  await send('Network.setCacheDisabled', { cacheDisabled: true });
  await send('Emulation.setDeviceMetricsOverride', {
    width: 390,
    height: 844,
    deviceScaleFactor: 2,
    mobile: true,
  });

  const shots = [
    ['01-home.png', '/', 9000],
    ['02-settings.png', '/settings', 2500],
    ['03-ocr.png', '/ocr', 2500],
    ['04-speech.png', '/speech', 2500],
  ];

  for (const [name, route, wait] of shots) {
    await send('Page.navigate', { url: `${baseUrl}#${route}` });
    await sleep(wait);
    const { data } = await send('Page.captureScreenshot', { format: 'png' });
    const file = path.join(outDir, name);
    fs.writeFileSync(file, Buffer.from(data, 'base64'));
    console.log(`saved ${file}`);
  }

  // Chat: klik kolom input, ketik pertanyaan, tekan Enter, lalu tangkap
  // percakapan yang sudah berisi balasan (service demo offline).
  await send('Page.navigate', { url: `${baseUrl}#/chat` });
  await sleep(3000);
  await click(send, 170, 815);
  await sleep(400);
  await send('Input.insertText', {
    text: 'Apa beda StatefulWidget dan StatelessWidget?',
  });
  await sleep(400);
  await send('Input.dispatchKeyEvent', {
    type: 'keyDown',
    windowsVirtualKeyCode: 13,
    nativeVirtualKeyCode: 13,
    key: 'Enter',
    code: 'Enter',
  });
  await send('Input.dispatchKeyEvent', {
    type: 'keyUp',
    windowsVirtualKeyCode: 13,
    nativeVirtualKeyCode: 13,
    key: 'Enter',
    code: 'Enter',
  });
  await sleep(2500);
  const chat = await send('Page.captureScreenshot', { format: 'png' });
  const chatFile = path.join(outDir, '05-chat-percakapan.png');
  fs.writeFileSync(chatFile, Buffer.from(chat.data, 'base64'));
  console.log(`saved ${chatFile}`);

  // Speech: isi transkrip contoh lalu tekan "Ringkas dengan Gemini" agar
  // screenshot memperlihatkan hasil ringkasan, bukan hanya layar kosong.
  await send('Page.navigate', { url: `${baseUrl}#/speech` });
  await sleep(3000);
  await click(send, 170, 220);
  await sleep(400);
  await send('Input.insertText', {
    text:
      'Hari ini kita membahas struktur data stack dan queue. Stack memakai ' +
      'urutan LIFO, sedangkan queue memakai FIFO. Operasi push dan pop pada ' +
      'stack berjalan dalam waktu O(1). Queue biasa dipakai untuk penjadwalan ' +
      'proses di sistem operasi.',
  });
  await sleep(600);
  await click(send, 170, 396);
  await sleep(2500);
  const speech = await send('Page.captureScreenshot', { format: 'png' });
  const speechFile = path.join(outDir, '06-speech-ringkasan.png');
  fs.writeFileSync(speechFile, Buffer.from(speech.data, 'base64'));
  console.log(`saved ${speechFile}`);

  close();
}

/// Klik kiri pada koordinat CSS viewport (bukan device pixel).
async function click(send, x, y) {
  for (const type of ['mousePressed', 'mouseReleased']) {
    await send('Input.dispatchMouseEvent', {
      type,
      x,
      y,
      button: 'left',
      clickCount: 1,
    });
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
