'use strict';
const byId = id => document.getElementById(id);
const canvas = byId('canvas');
const start = byId('start');
const progress = byId('progress');
const statusLine = byId('status');
const shots = Array.from(document.querySelectorAll('.shot'));
let selected = 0;

function showImage(index) {
  selected = (index + shots.length) % shots.length;
  const shot = shots[selected];
  byId('full').src = shot.querySelector('img').src;
  byId('full').alt = byId('caption').textContent = shot.textContent;
  if (!byId('viewer').open) byId('viewer').showModal();
}
shots.forEach((shot, i) => shot.onclick = () => showImage(i));
byId('next').onclick = () => showImage(selected + 1);
byId('prev').onclick = () => showImage(selected - 1);
for (const button of ['help', 'credits']) {
  byId(button).onclick = () => {
    byId('controls').hidden = button !== 'help';
    byId('notices').hidden = button !== 'credits';
    byId('heading').textContent = byId(button).textContent;
    byId('info').showModal();
  };
}
for (const dialog of document.querySelectorAll('dialog')) {
  dialog.addEventListener('click', event => {
    if (event.target !== dialog) return;
    const rect = dialog.getBoundingClientRect();
    if (event.clientX < rect.left || event.clientX > rect.right ||
        event.clientY < rect.top || event.clientY > rect.bottom) dialog.close();
  });
}
document.addEventListener('keydown', event => {
  if (byId('lobby').hidden || event.repeat) return;
  if (byId('viewer').open) {
    if (event.key === 'ArrowLeft') showImage(selected - 1);
    if (event.key === 'ArrowRight') showImage(selected + 1);
  } else if (event.key === 'Enter' && event.target === document.body && !byId('info').open) {
    event.preventDefault();
    start.click();
  }
});

// Used only by the exported preloader. Rebuild a streaming WASM response even
// on static hosts with a per-file limit or no Content-Encoding configuration.
window.kartAsset = async file => {
  if (!file.endsWith('.wasm')) return fetch(file);
  const response = await fetch(file + '.bin');
  if (!response.ok) return response;
  return new Response(response.body.pipeThrough(new DecompressionStream('gzip')), {
    headers: {'Content-Type': 'application/wasm'}
  });
};

function fail(message, cause) {
  if (cause) console.error(cause);
  statusLine.textContent = message;
  progress.hidden = true;
  start.querySelector('span').textContent = '重新加载';
  start.disabled = false;
  start.onclick = () => location.reload();
}

start.onclick = async () => {
  start.disabled = true;
  if (typeof Engine === 'undefined') return fail('启动文件没有加载成功，请检查网络后重试。');
  if (!window.DecompressionStream || Engine.getMissingFeatures({threads: false}).length) {
    return fail('需要支持 WebGL 2 和流式解压的浏览器，请开启硬件加速，或更新浏览器后重试。');
  }
  start.querySelector('span').textContent = '加载中';
  progress.hidden = false;
  statusLine.textContent = '正在下载游戏…';
  const config = JSON.parse(byId('config').textContent);
  const total = Object.values(config.fileSizes).reduce((a,b) => a + b, 0);
  const engine = new Engine(config);
  try {
    await engine.startGame({
      canvas,
      onProgress: loaded => {
        const n = Math.min(100, Math.floor(loaded / total * 100));
        progress.value = Math.max(n, progress.value);
        statusLine.textContent = n >= 99 ? '正在准备赛道…' : '正在加载游戏 · ' + progress.value + '%';
      },
      onExit: () => location.reload()
    });
    document.querySelectorAll('dialog[open]').forEach(dialog => dialog.close());
    document.body.classList.add('playing');
    byId('lobby').hidden = true;
    canvas.focus({preventScroll: true});
  } catch (err) {
    fail('游戏启动失败，请检查网络及浏览器的硬件加速设置。', err);
  }
};
