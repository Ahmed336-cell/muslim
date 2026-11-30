// Renders the film to MP4, one file per language: node render.mjs [en|ar ...]
// Frames: headless Chrome seeks the film clock frame by frame (no real-time capture, so no dropped frames).
// Audio: clicks are rendered offline from the page's own cue list; voice and recitation are mixed by ffmpeg at their cue times.
// Needs Google Chrome, Node 22+ (built-in WebSocket) and ffmpeg. Output: out/sabeelak_<lang>.mp4
import { spawn } from 'node:child_process';
import { mkdtempSync, mkdirSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const CHROME = process.env.CHROME || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const FPS = 30, W = 1920, H = 1080, PORT = 9333;
const langs = process.argv.slice(2).length ? process.argv.slice(2) : ['en', 'ar'];
const sleep = ms => new Promise(r => setTimeout(r, ms));

function run(cmd, args, opts = {}) {
  return new Promise((res, rej) => {
    const p = spawn(cmd, args, { stdio: ['pipe', 'inherit', 'inherit'], ...opts });
    p.on('error', rej); p.on('exit', c => c === 0 ? res() : rej(new Error(`${cmd} exited ${c}`)));
    if (opts.feed) opts.feed(p.stdin);
  });
}

async function cdp(wsUrl) {
  const ws = new WebSocket(wsUrl); let id = 0; const wait = new Map();
  ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && wait.has(m.id)) { const [res, rej] = wait.get(m.id); wait.delete(m.id); m.error ? rej(new Error(m.error.message)) : res(m.result); } };
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
  const send = (method, params = {}) => new Promise((res, rej) => { wait.set(++id, [res, rej]); ws.send(JSON.stringify({ id, method, params })); });
  const evaluate = async expr => {
    const r = await send('Runtime.evaluate', { expression: expr, awaitPromise: true, returnByValue: true });
    if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
    return r.result.value;
  };
  return { send, evaluate, close: () => ws.close() };
}

async function renderLang(lang, page, work) {
  const url = pathToFileURL(join(HERE, 'index.html')).href + `?lang=${lang}&t=0&paused&clean`;
  await page.send('Page.navigate', { url });
  for (let i = 0; i < 600 && !(await page.evaluate(`!document.getElementById('loading') && anims.length > 0`).catch(() => false)); i++) await sleep(100);
  const D = await page.evaluate('D');

  // 1. frames → video-only mp4
  const video = join(work, `${lang}_video.mp4`), frames = Math.round(D * FPS);
  await run('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-f', 'image2pipe', '-framerate', String(FPS), '-i', '-',
    '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-pix_fmt', 'yuv420p', video], {
    feed: async stdin => {
      for (let f = 0; f < frames; f++) {
        await page.evaluate(`seek(${(f / FPS).toFixed(4)})`);
        const { data } = await page.send('Page.captureScreenshot', { format: 'jpeg', quality: 92, clip: { x: 0, y: 0, width: W, height: H, scale: 1 } });
        if (!stdin.write(Buffer.from(data, 'base64'))) await new Promise(r => stdin.once('drain', r));
        if (f % 150 === 0) process.stdout.write(`  ${lang}: frame ${f}/${frames}\n`);
      }
      stdin.end();
    },
  });

  // 2. click track, rendered offline with the page's own SFX and CUES
  const wavB64 = await page.evaluate(`(async () => {
    const sr = 44100; ac = new OfflineAudioContext(1, Math.ceil(sr * D), sr);
    out = ac.createGain(); out.gain.value = .9; out.connect(ac.destination);
    nb = ac.createBuffer(1, sr, sr); const nd = nb.getChannelData(0); for (let i = 0; i < nd.length; i++) nd[i] = Math.random() * 2 - 1;
    for (const [t, name] of CUES) SFX[name](t);
    const buf = await ac.startRendering(), s = buf.getChannelData(0), n = s.length;
    const dv = new DataView(new ArrayBuffer(44 + n * 2)), w = (o, str) => [...str].forEach((c, i) => dv.setUint8(o + i, c.charCodeAt(0)));
    w(0, 'RIFF'); dv.setUint32(4, 36 + n * 2, true); w(8, 'WAVEfmt '); dv.setUint32(16, 16, true); dv.setUint16(20, 1, true); dv.setUint16(22, 1, true);
    dv.setUint32(24, sr, true); dv.setUint32(28, sr * 2, true); dv.setUint16(32, 2, true); dv.setUint16(34, 16, true); w(36, 'data'); dv.setUint32(40, n * 2, true);
    for (let i = 0; i < n; i++) dv.setInt16(44 + i * 2, Math.max(-1, Math.min(1, s[i])) * 32767, true);
    let bin = ''; const u = new Uint8Array(dv.buffer); for (let i = 0; i < u.length; i += 32768) bin += String.fromCharCode(...u.subarray(i, i + 32768));
    return btoa(bin);
  })()`);
  const clicks = join(work, `${lang}_clicks.wav`);
  writeFileSync(clicks, Buffer.from(wavB64, 'base64'));

  // 3. voice + recitation at their cue times, mixed with the clicks, muxed with the video
  const clips = await page.evaluate(`CLIPS.map(c => ({ t: c.t, vol: c.vol || 1, src: c.src || 'audio/' + lang + '/vo' + c.vo + '.m4a' }))`);
  const inputs = ['-i', video, '-i', clicks, ...clips.flatMap(c => ['-i', join(HERE, c.src)])];
  const chains = clips.map((c, i) => `[${i + 2}:a]aresample=44100,aformat=channel_layouts=mono,volume=${c.vol},adelay=${Math.round(c.t * 1000)}[c${i}]`);
  const mix = `[1:a]${clips.map((_, i) => `[c${i}]`).join('')}amix=inputs=${clips.length + 1}:normalize=0:duration=longest,atrim=0:${D},aformat=channel_layouts=stereo[a]`;
  mkdirSync(join(HERE, 'out'), { recursive: true });
  const outFile = join(HERE, 'out', `sabeelak_${lang}.mp4`);
  await run('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...inputs, '-filter_complex', [...chains, mix].join(';'),
    '-map', '0:v', '-map', '[a]', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-shortest', '-movflags', '+faststart', outFile]);
  return outFile;
}

const work = mkdtempSync(join(tmpdir(), 'sabeelak-render-'));
const chrome = spawn(CHROME, ['--headless=new', `--remote-debugging-port=${PORT}`, `--window-size=${W},${H}`, '--hide-scrollbars',
  '--force-device-scale-factor=1', '--allow-file-access-from-files', '--autoplay-policy=no-user-gesture-required', `--user-data-dir=${join(work, 'profile')}`, 'about:blank'], { stdio: 'ignore' });
try {
  let targets = [];
  for (let i = 0; i < 100 && !targets.length; i++) {
    await sleep(150);
    targets = await fetch(`http://127.0.0.1:${PORT}/json/list`).then(r => r.json()).then(l => l.filter(t => t.type === 'page')).catch(() => []);
  }
  if (!targets.length) throw new Error('Chrome did not start');
  const page = await cdp(targets[0].webSocketDebuggerUrl);
  await page.send('Page.enable'); await page.send('Runtime.enable');
  await page.send('Emulation.setDeviceMetricsOverride', { width: W, height: H, deviceScaleFactor: 1, mobile: false });
  for (const lang of langs) {
    console.log(`Rendering ${lang}…`);
    console.log(`  → ${await renderLang(lang, page, work)}`);
  }
  page.close();
} finally {
  await new Promise(r => { chrome.once('exit', r); chrome.kill(); });
  rmSync(work, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
}
