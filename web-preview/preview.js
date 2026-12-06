'use strict';

const screen = document.querySelector('#screen');
const device = document.querySelector('#device');
const announcement = document.querySelector('#announcement');
const storageKey = 'focus-alarm-web-preview-v1';
const threshold = 85;
const holdDuration = 1500;
const photoPattern = /^data:image\/jpeg;base64,[a-z\d+/=]+$/i;
const timePattern = /^(?:[01]\d|2[0-3]):[0-5]\d$/;
const alarmSounds = [660, 520, 740, 880, 440];
const sampleAlarm = { label: '기상 알람', time: '06:30', sound: 0, volume: 80, enabled: false, triggerAt: null };
const samples = new Map();
const state = readState();

let view = 'home';
let draft = null;
let cameraReturn = 'edit';
let stream = null;
let cameraVersion = 0;
let activeInput = null;
let candidate = null;
let demo = false;
let ringing = null;
let referenceSignature = null;
let lastFrame = null;
let holdSince = null;
let smoothedScore = null;
let audio = null;
let soundTimer = null;
let soundPreviewTimer = null;
let premiumEnabled = false;
let previewPurchase = false;
let premiumDemo = null;
let previewDay = 0;
const premiumFeatures = ['무제한 알람 등록', '요일별 다른 장소 등록 가능', '광고 없음'];
const exampleDays = [
  { name: '월', location: '책상', scene: 'match' },
  { name: '수', location: '거실', scene: 'other' },
  { name: '금', location: '기본 사진 · 책상', scene: 'match' },
];
const ringingNotes = new Set();
const previewNotes = new Set();

function readState() {
  try {
    const raw = JSON.parse(localStorage.getItem(storageKey));
    if (raw) {
      return {
        alarm: raw.alarm && timePattern.test(raw.alarm.time) ? raw.alarm : null,
        photo: photoPattern.test(raw.photo) ? raw.photo : null,
      };
    }
  } catch { /* The preview can still run with session-only state. */ }
  return { alarm: { ...sampleAlarm }, photo: null };
}

function persist() {
  try {
    localStorage.setItem(storageKey, JSON.stringify(state));
    return true;
  } catch {
    announce('이 브라우저에서는 변경 사항이 현재 탭에만 보관됩니다.');
    return false;
  }
}

function announce(message) {
  announcement.textContent = message;
}

function escapeHTML(value) {
  return String(value ?? '').replace(/[&<>"']/g, character => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  })[character]);
}

function localTime(date = new Date()) {
  return `${String(date.getHours()).padStart(2, '0')}:${String(date.getMinutes()).padStart(2, '0')}`;
}

function nextOccurrence(time, now = new Date()) {
  const [hours, minutes] = time.split(':').map(Number);
  const next = new Date(now);
  next.setHours(hours, minutes, 0, 0);
  if (next <= now) next.setDate(next.getDate() + 1);
  return next.getTime();
}

function clockHTML(time, extraClass = '') {
  const [hours, minutes] = time.split(':').map(Number);
  const display = `${String(hours % 12 || 12).padStart(2, '0')}:${String(minutes).padStart(2, '0')}`;
  return `<span class="alarm-time ${extraClass}">${display} <small>${hours < 12 ? 'AM' : 'PM'}</small></span>`;
}

function navigate(next) {
  stopCamera();
  clearInterval(soundPreviewTimer);
  soundPreviewTimer = null;
  stopNotes(previewNotes);
  activeInput = null;
  candidate = null;
  resetMatch();
  view = next;
  render();
  screen.scrollTop = 0;
}

function render() {
  device.dataset.screen = view;
  for (const button of document.querySelectorAll('[data-go]')) {
    if (button.dataset.go === view) button.setAttribute('aria-current', 'page');
    else button.removeAttribute('aria-current');
  }
  const markup = {
    home: homeMarkup, edit: editMarkup, capture: () => cameraMarkup(false),
    mission: () => cameraMarkup(true), ring: ringMarkup, done: doneMarkup, settings: settingsMarkup,
    premium: premiumMarkup,
  };
  screen.innerHTML = markup[view]();
  if (view === 'mission') loadMissionReference();
}

function homeMarkup() {
  const alarm = state.alarm;
  const card = alarm ? `<article class="alarm-card">
      <button class="alarm-details" data-action="edit" type="button" aria-label="알람 수정">
        <span class="alarm-label">${escapeHTML(alarm.label || '알람')}</span>
        ${clockHTML(alarm.time, alarm.enabled ? '' : 'off')}
        <span class="once">한 번만</span>
        ${state.photo ? '' : '<span class="photo-status">⚠ 사진 미등록</span>'}
      </button>
      <button class="switch" role="switch" aria-checked="${Boolean(alarm.enabled)}" aria-label="알람 활성화" data-action="toggle" type="button"></button>
    </article>` : '<p class="empty">알람이 없습니다</p>';
  return `<section class="phone-body phone-home" aria-label="알람 목록">
    <div class="home-header"><span class="tab-pill">알람</span><button class="icon-button" data-action="settings" type="button" aria-label="설정">⚙</button></div>
    <div class="alarm-list">${card}</div>
    <button type="button" class="phone-primary home-add" data-action="edit" aria-label="알람 추가">추가</button>
    ${premiumEnabled ? '' : '<aside class="preview-ad" aria-label="무료 버전 배너 광고 예시"><span>광고</span><p>테스트 배너</p></aside>'}
  </section>`;
}

function header(title, action = '') {
  return `<div class="phone-header"><button class="icon-button" type="button" data-action="home" aria-label="닫기">×</button><h2>${title}</h2>${action || '<span></span>'}</div>`;
}

function editMarkup() {
  const title = state.alarm ? '알람 수정' : '새 알람';
  return `<section class="phone-body">
    ${header(title, '<button type="submit" class="text-button" form="alarm-form">저장</button>')}
    <form class="edit-form" id="alarm-form">
      <label class="time-block"><span class="sr-only">알람 시간</span><span class="time-display" aria-hidden="true">${draft.time}</span><input name="time" type="time" value="${draft.time}" required></label>
      <div><span class="field-title">반복</span><p class="small-muted">한 번만</p></div>
      <div><label class="field-title" for="alarm-sound">알람 소리</label>
        <div class="sound-controls"><select id="alarm-sound" name="sound" class="label-input">
          ${alarmSounds.map((_, index) => `<option value="${index}" ${draft.sound === index ? 'selected' : ''}>${index ? `알람 ${index}` : '기본 알람음'}</option>`).join('')}
        </select><button class="text-button" type="button" data-action="preview-sound">미리듣기</button></div>
      </div>
      <label class="volume-control"><span class="field-title">알람 볼륨</span><input name="volume" type="range" min="0" max="100" value="${draft.volume}"><output>${draft.volume}%</output></label>
      <div>
        <span class="field-title">장소 (공통)</span>
        <button type="button" class="photo-card" data-action="${state.photo ? 'view-photo' : 'capture'}">
          ${state.photo ? `<img src="${state.photo}" alt="등록된 장소"><span>사진 확인</span>` : '<span class="empty-photo"><i class="photo-icon" aria-hidden="true"></i>장소 사진 촬영</span>'}
        </button>
        ${state.photo ? `<dialog id="photo-dialog" class="photo-dialog" aria-labelledby="photo-dialog-title">
          <h2 id="photo-dialog-title">등록된 장소 사진</h2><img src="${state.photo}" alt="등록된 장소">
          <p class="small-muted">사진과 같은 위치에서 카메라를 맞춰주세요.</p>
          <div class="photo-actions"><button type="button" class="text-button" data-action="close-photo">닫기</button><button type="button" class="text-button danger" data-action="delete-photo">사진 삭제</button><button type="button" class="text-button" data-action="capture">사진 변경</button></div>
        </dialog>` : ''}
      </div>
      <label><span class="field-title">라벨</span><input name="label" class="label-input" value="${escapeHTML(draft.label)}" maxlength="40" placeholder="알람 이름 (선택)"></label>
      ${state.alarm ? '<button type="button" class="text-button danger" data-action="delete-alarm">알람 삭제</button>' : ''}
      <p id="edit-error" class="edit-error" role="status"></p>
    </form>
  </section>`;
}

function settingsMarkup() {
  return `<section class="phone-body">${header('설정')}
    <button type="button" class="settings-premium" data-action="premium"><span aria-hidden="true">★</span> ${premiumEnabled ? '프리미엄 사용 중' : '프리미엄'}</button>
    <h2 class="field-title">장소 사진</h2>
    <p class="small-muted">등록한 사진은 이 브라우저에 저장됩니다. 카메라 영상은 사진 미션 진행 중에만 비교합니다.</p>
    <div class="photo-actions">
      <button class="text-button" data-action="capture" type="button">${state.photo ? '사진 변경' : '장소 사진 등록'}</button>
      ${state.photo ? '<button class="text-button danger" data-action="delete-photo" type="button">사진 삭제</button>' : ''}
    </div>
    <p id="edit-error" class="edit-error" role="status"></p>
  </section>`;
}

function premiumMarkup() {
  const features = premiumFeatures.map(feature => `<li><span aria-hidden="true">★</span>${feature}</li>`).join('');
  return `<section class="phone-body premium-screen" aria-label="프리미엄">
    ${header('프리미엄')}
    <div class="premium-card">
      ${premiumEnabled ? '<p class="premium-active"><span aria-hidden="true">★</span> 프리미엄 사용 중</p>' : ''}
      <ul class="premium-features">${features}</ul>
      ${premiumEnabled ? `<div class="premium-actions">
        <button type="button" class="phone-primary" data-action="premium-alarms">알람 4개 이상 보기</button>
        <button type="button" class="phone-secondary" data-action="premium-photos">요일별 사진 보기</button>
        <button type="button" class="text-button" data-action="premium-reset">무료 상태로 돌아가기</button>
      </div>` : `<p class="small-muted premium-once">일회성 결제 (영구 사용)</p>
        <div class="premium-actions">
          <button type="button" class="phone-primary" data-action="premium-buy">구매하기 · 체험</button>
          <button type="button" class="text-button" data-action="premium-restore">구매 복원 · 체험</button>
        </div>`}
    </div>
    <p class="small-muted premium-note">웹 미리보기에서는 실제 결제가 발생하지 않습니다.</p>
    <p id="premium-feedback" class="small-muted" role="status"></p>
    ${premiumEnabled ? premiumExampleMarkup() : ''}
  </section>`;
}

function premiumExampleMarkup() {
  if (premiumDemo === 'alarms') {
    const alarms = [['기상 알람', '06:30'], ['운동 알람', '07:00'], ['출근 알람', '08:00'], ['집중 알람', '09:10']];
    return `<section class="premium-example"><h2 class="field-title">예시 알람 ${alarms.length}개</h2>
      ${alarms.map(([label, time]) => `<article class="alarm-card premium-alarm"><span>${label}</span>${clockHTML(time)}</article>`).join('')}
    </section>`;
  }
  if (premiumDemo === 'photos') {
    const day = exampleDays[previewDay];
    return `<section class="premium-example"><h2 class="field-title">요일별 예시 사진</h2>
      <div class="premium-days" aria-label="요일">${exampleDays.map((sample, index) => `<button type="button" data-action="premium-day" data-day="${index}" aria-pressed="${index === previewDay}">${sample.name}</button>`).join('')}</div>
      <figure><img src="${samplePhoto(day.scene)}" alt="${day.location}"><figcaption>${day.name}요일 · ${day.location}</figcaption></figure>
    </section>`;
  }
  return '';
}

function showPremiumExample(example) {
  premiumDemo = example;
  render();
  screen.querySelector('.premium-example')?.scrollIntoView({ block: 'nearest' });
}

function cameraMarkup(mission) {
  const guide = mission ? '사진과 같은 위치에서<br>카메라를 맞춰주세요' : '알람을 해제할 장소를 촬영하세요';
  const reference = demo ? samplePhoto('match') : state.photo;
  const tools = `<div class="camera-buttons">
      <button data-action="camera" type="button">카메라 켜기</button>
      <button data-action="upload" type="button">사진 파일</button>
      ${mission ? `<button data-action="same-sample" type="button">${demo ? '같은 장소 예시' : '등록 사진 비교'}</button><button data-action="different-sample" type="button">다른 장소 예시</button>` : '<button data-action="sample-photo" type="button">예시 사진</button>'}
    </div>`;
  const footer = mission
    ? `<div class="score-panel"><strong class="score-number" id="score">0%</strong>
        <progress class="score-meter" max="100" value="0" aria-label="일치도"></progress>
        <p id="score-hint">${reference ? '85% 이상 맞추면 미션이 완료됩니다' : '등록된 사진이 없습니다'}</p>
        ${reference ? tools : '<button class="phone-secondary" data-action="capture" type="button">장소 사진 등록</button>'}
        ${ringing ? '<div class="camera-buttons"><button data-action="stop" type="button">알람 중지</button></div>' : ''}
      </div>`
    : `<div class="camera-actions"><button class="shutter" data-action="shutter" type="button" aria-label="사진 촬영" disabled></button>
        <div id="confirm-photo" class="camera-buttons" hidden><button data-action="retake" type="button">다시 선택</button><button data-action="save-photo" type="button">사진 저장</button></div>
        ${tools}
      </div>`;
  return `<section class="camera-screen" aria-label="${mission ? '사진 미션' : '장소 사진 촬영'}">
    <video class="camera-feed" playsinline muted hidden></video><img class="camera-feed" id="still" alt="비교 또는 등록할 사진" hidden>
    ${mission && reference ? `<img class="reference-overlay" src="${reference}" alt="기준 사진">` : ''}
    <div class="camera-overlay">
      <button class="icon-button" type="button" data-action="camera-close" aria-label="닫기">×</button>
      <p class="camera-guide">${guide}</p>
      <div class="camera-frame">
        <div class="camera-center"><p class="camera-status" role="status" id="camera-status"></p></div>
      </div>
      ${footer}
    </div>
    <input id="image-upload" type="file" accept="image/*" hidden>
  </section>`;
}

function ringMarkup() {
  const alarm = ringing.alarm;
  return `<section class="ring-screen" aria-label="잠금 화면 알람 미리보기">
    <img src="focus-alarm.png" alt=""><p>Focus Alarm</p>
    ${clockHTML(alarm.time)}<h2>${escapeHTML(alarm.label || '알람')}</h2>
    <p>잠금 화면 미리보기</p>
    <div class="ring-actions">
      ${demo || state.photo ? '<button type="button" data-action="mission" class="phone-secondary">사진 미션 열기</button>' : ''}
      <button type="button" class="phone-primary" data-action="stop">중지</button>
    </div>
  </section>`;
}

function doneMarkup() {
  return `<section class="done-screen"><div class="done-icon" aria-hidden="true">✓</div>
    <h2>사진 미션 완료</h2><p class="small-muted">등록된 장소와 일치했습니다.</p>
    <button class="phone-primary" type="button" data-action="${ringing ? 'stop' : 'home'}">${ringing ? '알람 중지' : '확인'}</button>
  </section>`;
}

function openEditor() {
  draft = {
    time: state.alarm?.time || localTime(new Date(Date.now() + 120_000)),
    label: state.alarm?.label || '',
    sound: alarmSounds[state.alarm?.sound] ? state.alarm.sound : 0,
    volume: Number.isFinite(state.alarm?.volume) ? state.alarm.volume : sampleAlarm.volume,
  };
  navigate('edit');
}

function openCapture(origin = view) {
  cameraReturn = origin;
  navigate('capture');
}

function setCameraStatus(message) {
  const status = document.querySelector('#camera-status');
  if (status) status.textContent = message;
}

function stopCamera() {
  cameraVersion += 1;
  stream?.getTracks().forEach(track => track.stop());
  stream = null;
}

async function startCamera() {
  if (!navigator.mediaDevices?.getUserMedia) {
    setCameraStatus('카메라를 사용할 수 없습니다. 사진 파일을 선택해 주세요.');
    return;
  }
  stopCamera();
  const request = cameraVersion;
  const video = screen.querySelector('video');
  setCameraStatus('카메라 권한을 확인하고 있습니다.');
  try {
    const camera = await navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: { ideal: 'environment' } } });
    if (request !== cameraVersion) {
      camera.getTracks().forEach(track => track.stop());
      return;
    }
    stream = camera;
    video.srcObject = camera;
    await video.play();
    if (request !== cameraVersion) return;
    showInput(video);
    setCameraStatus('');
    if (view === 'capture') screen.querySelector('.shutter').disabled = false;
  } catch {
    if (request !== cameraVersion) return;
    stopCamera();
    setCameraStatus('카메라를 열 수 없습니다. 브라우저 권한을 확인하거나 사진 파일을 선택해 주세요.');
  }
}

function showInput(element) {
  for (const input of screen.querySelectorAll('.camera-feed')) input.hidden = input !== element;
  activeInput = element;
  resetMatch();
}

function canvasPhoto(source) {
  const width = source.videoWidth || source.naturalWidth;
  const height = source.videoHeight || source.naturalHeight;
  const scale = Math.min(1, 700 / Math.max(width, height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(width * scale));
  canvas.height = Math.max(1, Math.round(height * scale));
  canvas.getContext('2d').drawImage(source, 0, 0, canvas.width, canvas.height);
  return canvas.toDataURL('image/jpeg', .82);
}

function loadImage(src) {
  const img = new Image();
  img.src = src;
  return img.decode().then(() => img);
}

async function useStill(src) {
  stopCamera();
  const request = cameraVersion;
  const mode = view;
  try {
    const input = await loadImage(src);
    if (request !== cameraVersion || mode !== view) return;
    const data = canvasPhoto(input);
    const still = screen.querySelector('#still');
    still.src = data;
    await still.decode();
    if (request !== cameraVersion || mode !== view) return;
    showInput(still);
    setCameraStatus('');
    if (mode === 'capture') {
      candidate = data;
      screen.querySelector('.shutter').hidden = true;
      screen.querySelector('#confirm-photo').hidden = false;
    }
  } catch {
    if (request === cameraVersion) setCameraStatus('이 사진을 열 수 없습니다. 다른 사진을 선택해 주세요.');
  }
}

function samplePhoto(scene) {
  if (samples.has(scene)) return samples.get(scene);
  const canvas = document.createElement('canvas');
  canvas.width = 360;
  canvas.height = 460;
  const ctx = canvas.getContext('2d');
  const color = ctx.createLinearGradient(0, 0, 360, 460);
  color.addColorStop(0, scene === 'match' ? '#d0b59b' : '#b3c6c7');
  color.addColorStop(1, scene === 'match' ? '#8f6951' : '#2d5754');
  ctx.fillStyle = color;
  ctx.fillRect(0, 0, 360, 460);
  if (scene === 'match') {
    ctx.save();
    ctx.translate(128, 170);
    ctx.rotate(-.14);
    ctx.fillStyle = '#543c2c';
    ctx.fillRect(-66, -88, 139, 200);
    ctx.fillStyle = '#efe4ce';
    ctx.fillRect(-71, -94, 139, 199);
    ctx.fillStyle = '#b7a58d';
    for (let y = -55; y < 85; y += 16) ctx.fillRect(-56, y, 101, 2);
    ctx.restore();
    ctx.beginPath();
    ctx.arc(256, 278, 49, 0, Math.PI * 2);
    ctx.fillStyle = '#eee9db';
    ctx.fill();
    ctx.beginPath();
    ctx.arc(256, 278, 34, 0, Math.PI * 2);
    ctx.fillStyle = '#593825';
    ctx.fill();
    ctx.fillStyle = '#364452';
    ctx.fillRect(81, 313, 6, 98);
  } else {
    ctx.fillStyle = '#375050';
    ctx.fillRect(23, 36, 312, 198);
    ctx.fillStyle = '#d7e1e6';
    ctx.fillRect(36, 48, 132, 173);
    ctx.fillRect(182, 48, 141, 173);
    ctx.fillStyle = '#d8b684';
    ctx.fillRect(94, 316, 183, 35);
    ctx.fillStyle = '#4d3425';
    ctx.fillRect(116, 351, 13, 91);
    ctx.fillRect(241, 351, 13, 91);
  }
  const data = canvas.toDataURL('image/jpeg', .9);
  samples.set(scene, data);
  return data;
}

function signature(source) {
  const size = 24;
  const width = source.videoWidth || source.naturalWidth;
  const height = source.videoHeight || source.naturalHeight;
  const side = Math.min(width, height);
  if (!side) return null;
  const canvas = document.createElement('canvas');
  canvas.width = size;
  canvas.height = size;
  const ctx = canvas.getContext('2d', { willReadFrequently: true });
  ctx.drawImage(source, (width - side) / 2, (height - side) / 2, side, side, 0, 0, size, size);
  const rgba = ctx.getImageData(0, 0, size, size).data;
  const grayscale = [];
  const color = Array(12).fill(0);
  for (let i = 0; i < rgba.length; i += 4) {
    grayscale.push(.299 * rgba[i] + .587 * rgba[i + 1] + .114 * rgba[i + 2]);
    for (let channel = 0; channel < 3; channel++) color[channel * 4 + (rgba[i + channel] >> 6)]++;
  }
  const mean = grayscale.reduce((total, value) => total + value, 0) / grayscale.length;
  const variance = grayscale.reduce((total, value) => total + (value - mean) ** 2, 0) / grayscale.length;
  if (variance < 38) return null;
  return { grayscale, color, mean, variance };
}

function similarity(base, image) {
  if (!base || !image) return 0;
  const covariance = base.grayscale.reduce((total, value, i) =>
    total + (value - base.mean) * (image.grayscale[i] - image.mean), 0) / base.grayscale.length;
  const structure = Math.max(0, Math.min(1, covariance / Math.sqrt(base.variance * image.variance)));
  const palette = base.color.reduce((total, value, i) => total + Math.min(value, image.color[i]), 0)
    / (base.grayscale.length * 3);
  return Math.round((structure * .7 + palette * .3) * 100);
}

function resetMatch() {
  holdSince = null;
  lastFrame = null;
  smoothedScore = null;
}

async function loadMissionReference() {
  const thumb = screen.querySelector('.reference-overlay');
  referenceSignature = null;
  if (!thumb) return;
  try {
    await thumb.decode();
    if (view !== 'mission' || !thumb.isConnected) return;
    referenceSignature = signature(thumb);
    if (!referenceSignature) setCameraStatus('기준 사진이 너무 단조롭습니다. 다른 사진을 등록해 주세요.');
  } catch {
    if (thumb.isConnected) setCameraStatus('기준 사진을 열 수 없습니다.');
  }
}

function analyzeFrame() {
  if (view !== 'mission' || !activeInput || !referenceSignature || document.hidden) return;
  const score = similarity(referenceSignature, signature(activeInput));
  const now = performance.now();
  if (lastFrame !== null && now - lastFrame > 500) resetMatch();
  lastFrame = now;
  smoothedScore = smoothedScore === null ? score : .5 * (smoothedScore + score);
  const matches = score >= threshold && smoothedScore >= threshold;
  if (!matches) holdSince = null;
  else if (holdSince === null) holdSince = now;
  const panel = screen.querySelector('.score-panel');
  panel.classList.toggle('match', matches);
  panel.classList.toggle('near', !matches && smoothedScore >= 30);
  screen.querySelector('#score').textContent = `${Math.round(smoothedScore)}%`;
  screen.querySelector('progress').value = smoothedScore;
  const hint = screen.querySelector('#score-hint');
  const message = matches ? '1.5초간 유지하세요…' : '85% 이상 맞추면 미션이 완료됩니다';
  if (hint.textContent !== message) hint.textContent = message;
  if (holdSince !== null && now - holdSince >= holdDuration) {
    announce('사진 미션 완료');
    navigate('done');
  }
}

function enableAudio() {
  if (!window.AudioContext) return;
  audio ??= new AudioContext();
  if (audio.state === 'suspended') audio.resume().catch(() => {});
}

function beep(alarm = ringing?.alarm || sampleAlarm, notes = ringingNotes) {
  const level = (alarm.volume ?? sampleAlarm.volume) / 100;
  if (audio?.state !== 'running' || level <= 0) return;
  for (const delay of [0, .23]) {
    const oscillator = audio.createOscillator();
    const gain = audio.createGain();
    const start = audio.currentTime + delay;
    oscillator.frequency.value = alarmSounds[alarm.sound] ?? alarmSounds[0];
    gain.gain.setValueAtTime(.075 * level, start);
    gain.gain.exponentialRampToValueAtTime(.001, start + .16);
    oscillator.connect(gain).connect(audio.destination);
    notes.add(oscillator);
    oscillator.onended = () => notes.delete(oscillator);
    oscillator.start(start);
    oscillator.stop(start + .17);
  }
}

function stopNotes(notes) {
  for (const note of notes) note.stop();
  notes.clear();
}

function showRing(kind) {
  clearInterval(soundTimer);
  stopNotes(ringingNotes);
  demo = kind === 'demo';
  const alarm = demo || !state.alarm ? { ...sampleAlarm, time: localTime() } : { ...state.alarm };
  ringing = { alarm };
  if (kind === 'scheduled') {
    state.alarm.enabled = false;
    state.alarm.triggerAt = null;
    persist();
  }
  navigate('ring');
  announce('알람이 울리고 있습니다.');
  beep();
  soundTimer = setInterval(beep, 980);
}

function stopRing() {
  clearInterval(soundTimer);
  stopNotes(ringingNotes);
  soundTimer = null;
  ringing = null;
  demo = false;
  announce('알람을 중지했습니다.');
  navigate('home');
}

function goHome() {
  navigate(ringing ? 'ring' : 'home');
}

document.querySelector('.steps').addEventListener('click', event => {
  const target = event.target.closest('[data-go]')?.dataset.go;
  if (target === 'home') goHome();
  if (target === 'edit') openEditor();
  if (target === 'capture') openCapture('home');
  if (target === 'mission') navigate('mission');
  if (target === 'premium') navigate('premium');
});

document.querySelector('#run-demo').addEventListener('click', () => { enableAudio(); showRing('demo'); });
document.querySelector('#ring-now').addEventListener('click', () => { enableAudio(); showRing('manual'); });

screen.addEventListener('input', event => {
  if (view !== 'edit' || !Object.hasOwn(draft, event.target.name)) return;
  const { name, value } = event.target;
  draft[name] = name === 'volume' || name === 'sound' ? Number(value) : value;
  if (name === 'time' && timePattern.test(value)) screen.querySelector('.time-display').textContent = value;
  if (name === 'volume') screen.querySelector('output').textContent = `${value}%`;
});

screen.addEventListener('submit', event => {
  event.preventDefault();
  if (view !== 'edit' || !timePattern.test(draft.time)) return;
  enableAudio();
  state.alarm = { ...draft, label: draft.label.trim(), enabled: true, triggerAt: nextOccurrence(draft.time) };
  if (persist()) announce('알람을 예약했습니다.');
  goHome();
});

screen.addEventListener('change', async event => {
  const file = event.target.id === 'image-upload' ? event.target.files[0] : null;
  if (!file) return;
  const url = URL.createObjectURL(file);
  try { await useStill(url); }
  finally { URL.revokeObjectURL(url); }
});

screen.addEventListener('click', event => {
  if (event.target.matches('input[type=time]') && event.isTrusted) {
    event.target.showPicker?.();
    return;
  }
  const action = event.target.closest('[data-action]')?.dataset.action;
  switch (action) {
    case 'home': goHome(); break;
    case 'settings': navigate('settings'); break;
    case 'premium': navigate('premium'); break;
    case 'premium-buy':
      previewPurchase = true;
      premiumEnabled = true;
      render();
      announce('프리미엄 체험이 시작되었습니다.');
      break;
    case 'premium-restore':
      if (previewPurchase) {
        premiumEnabled = true;
        render();
        document.querySelector('#premium-feedback').textContent = '이 탭의 체험 구매를 복원했습니다.';
      } else {
        document.querySelector('#premium-feedback').textContent = '복원할 체험 구매 내역이 없습니다.';
      }
      break;
    case 'premium-reset':
      premiumEnabled = false;
      premiumDemo = null;
      render();
      break;
    case 'premium-alarms': showPremiumExample('alarms'); break;
    case 'premium-photos': showPremiumExample('photos'); break;
    case 'premium-day':
      previewDay = Number(event.target.closest('[data-day]').dataset.day);
      showPremiumExample('photos');
      screen.querySelector(`[data-day="${previewDay}"]`)?.focus({ preventScroll: true });
      break;
    case 'edit': openEditor(); break;
    case 'preview-sound': {
      const button = event.target.closest('button');
      if (soundPreviewTimer !== null) {
        clearInterval(soundPreviewTimer);
        soundPreviewTimer = null;
        stopNotes(previewNotes);
        button.textContent = '미리듣기';
      } else {
        enableAudio();
        beep(draft, previewNotes);
        soundPreviewTimer = setInterval(() => beep(draft, previewNotes), 980);
        button.textContent = '정지';
      }
      break;
    }
    case 'toggle':
      enableAudio();
      state.alarm.enabled = !state.alarm.enabled;
      state.alarm.triggerAt = state.alarm.enabled ? nextOccurrence(state.alarm.time) : null;
      persist();
      render();
      break;
    case 'delete-alarm':
      if (confirm('이 알람을 삭제하시겠습니까?')) {
        state.alarm = null;
        persist();
        goHome();
      }
      break;
    case 'delete-photo':
      if (confirm('등록된 장소 사진을 삭제하시겠습니까?')) {
        state.photo = null;
        const saved = persist();
        render();
        if (!saved) screen.querySelector('#edit-error').textContent = '사진 삭제가 이 탭에만 적용되었습니다.';
      }
      break;
    case 'capture': openCapture(); break;
    case 'view-photo': screen.querySelector('#photo-dialog').showModal(); break;
    case 'close-photo': screen.querySelector('#photo-dialog').close(); break;
    case 'camera-close':
      if (view === 'capture') navigate(cameraReturn);
      else goHome();
      break;
    case 'camera': startCamera(); break;
    case 'upload': screen.querySelector('#image-upload').click(); break;
    case 'shutter':
      if (activeInput?.videoWidth) useStill(canvasPhoto(activeInput));
      break;
    case 'retake': navigate('capture'); break;
    case 'sample-photo': useStill(samplePhoto('match')); break;
    case 'save-photo':
      if (candidate) {
        state.photo = candidate;
        const saved = persist();
        if (saved) announce('장소 사진을 등록했습니다.');
        navigate(cameraReturn);
        const status = screen.querySelector('#edit-error');
        if (!saved && status) status.textContent = '사진이 이 탭에만 저장되었습니다.';
      }
      break;
    case 'mission': navigate('mission'); break;
    case 'same-sample': useStill(demo ? samplePhoto('match') : state.photo); break;
    case 'different-sample': useStill(samplePhoto('other')); break;
    case 'stop': stopRing(); break;
    default: break;
  }
});

function checkAlarm() {
  document.querySelector('#status-time').textContent = localTime();
  const alarm = state.alarm;
  if (alarm?.enabled && Number.isFinite(alarm.triggerAt) && Date.now() >= alarm.triggerAt) showRing('scheduled');
}

document.addEventListener('visibilitychange', () => {
  resetMatch();
  if (!document.hidden) checkAlarm();
});
window.addEventListener('pagehide', () => {
  stopCamera();
  clearInterval(soundTimer);
  clearInterval(soundPreviewTimer);
  stopNotes(ringingNotes);
  stopNotes(previewNotes);
});
setInterval(checkAlarm, 1000);
setInterval(analyzeFrame, 200);
if (location.hash === '#premium') navigate('premium');
else render();
checkAlarm();
