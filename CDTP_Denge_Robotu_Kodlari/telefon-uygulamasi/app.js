(() => {
  'use strict';

  const STORAGE_KEY = 'cdtp_robot_ip';
  const DEFAULT_IP = '192.168.4.1';
  const POLL_MS = 140;
  const JOY_INTERVAL_MS = 120;

  const $ = (id) => document.getElementById(id);

  // DOM
  const ipInput = $('ipInput');
  const btnConnect = $('btnConnect');
  const pidLink = $('pidLink');
  const statusBadge = $('statusBadge');
  const gaugeNeedle = $('gaugeNeedle');
  const valTilt = $('valTilt');
  const valSpeed = $('valSpeed');
  const valBat = $('valBat');
  const lblBat = $('lblBat');
  const irLeft = $('irLeft');
  const irMid = $('irMid');
  const irRight = $('irRight');
  const statusNote = $('statusNote');
  const btnStart = $('btnStart');
  const btnEmergency = $('btnEmergency');
  const tabDpad = $('tabDpad');
  const tabJoy = $('tabJoy');
  const dpadPanel = $('dpadPanel');
  const joyPanel = $('joyPanel');
  const btnPadStop = $('btnPadStop');
  const joyBase = $('joyBase');
  const joyKnob = $('joyKnob');
  const joyFwdVal = $('joyFwdVal');
  const joyTurnVal = $('joyTurnVal');
  const speedGain = $('speedGain');
  const speedGainVal = $('speedGainVal');
  const logState = $('logState');
  const logDur = $('logDur');
  const logSamples = $('logSamples');
  const logMaxTilt = $('logMaxTilt');
  const logFalls = $('logFalls');
  const btnMission = $('btnMission');
  const btnTxtReport = $('btnTxtReport');
  const btnCsvReport = $('btnCsvReport');

  // State
  let baseUrl = '';
  let pollTimer = null;
  let fails = 0;
  let connected = false;
  let noteHoldUntil = 0;

  let joyTimer = null;
  let cmdFwd = 0;
  let cmdTurn = 0;
  let joySending = false;

  // Mission Logger (ÇDTP Modül D)
  let missionActive = false;
  let missionStartMs = 0;
  let missionEndMs = 0;
  let missionRows = [];
  let missionAbsSum = 0;
  let missionMaxTilt = 0;
  let missionFalls = 0;
  let missionStartBat = null;
  let missionEndBat = null;
  let prevState = null;

  function normalizeBaseUrl(raw) {
    let s = String(raw || '').trim();
    if (!s) s = DEFAULT_IP;
    s = s.replace(/\/+$/, '');
    if (!/^https?:\/\//i.test(s)) {
      s = 'http://' + s;
    }
    return s;
  }

  function showNote(text, ms = 2500) {
    statusNote.textContent = text;
    noteHoldUntil = Date.now() + ms;
  }

  function setBadge(text, cls) {
    statusBadge.textContent = text;
    statusBadge.className = 'badge ' + cls;
  }

  function fmtNum(v, decimals = 1) {
    if (!Number.isFinite(v)) return '—';
    return v.toFixed(decimals).replace('.', ',');
  }

  function fmtDur(ms) {
    const total = Math.max(0, Math.floor(ms / 1000));
    const m = String(Math.floor(total / 60)).padStart(2, '0');
    const s = String(total % 60).padStart(2, '0');
    return `${m}:${s}`;
  }

  function applyIpAndConnect() {
    const raw = ipInput.value.trim() || DEFAULT_IP;
    try { localStorage.setItem(STORAGE_KEY, raw); } catch {}
    baseUrl = normalizeBaseUrl(raw);
    pidLink.href = baseUrl + '/';
    fails = 0;
    setBadge('Bağlanıyor…', 'warn');
    if (pollTimer) clearTimeout(pollTimer);
    pollOnce();
  }

  // API
  async function sendCmd(c, params = {}) {
    if (!baseUrl) return false;
    try {
      const body = new URLSearchParams({ c, ...params });
      const res = await fetch(`${baseUrl}/api/cmd`, {
        method: 'POST',
        body,
        signal: AbortSignal.timeout(1800)
      });
      if (!res.ok) {
        const msg = await res.text().catch(() => '');
        if (msg) showNote(msg);
      }
      return res.ok;
    } catch {
      return false;
    }
  }

  async function sendJoyPacket(f, t) {
    if (!baseUrl || joySending) return;
    joySending = true;
    const gain = Number(speedGain.value) / 100;
    const sf = Number((f * gain).toFixed(2));
    const st = Number((t * gain).toFixed(2));
    try {
      await fetch(`${baseUrl}/api/cmd`, {
        method: 'POST',
        body: new URLSearchParams({ c: 'joy', f: String(sf), t: String(st) }),
        signal: AbortSignal.timeout(900)
      });
    } catch {
      // ESP32 450 ms watchdog kendi kendine durdurur
    } finally {
      joySending = false;
    }
  }

  function setDriveVector(f, t) {
    cmdFwd = Math.max(-1, Math.min(1, f));
    cmdTurn = Math.max(-1, Math.min(1, t));
    joyFwdVal.textContent = `${Math.round(cmdFwd * 100)}%`;
    joyTurnVal.textContent = `${Math.round(cmdTurn * 100)}%`;

    if (Math.abs(cmdFwd) < 0.02 && Math.abs(cmdTurn) < 0.02) {
      stopDriveLoop(true);
      return;
    }
    sendJoyPacket(cmdFwd, cmdTurn);
    if (!joyTimer) {
      joyTimer = setInterval(() => {
        if (Math.abs(cmdFwd) >= 0.02 || Math.abs(cmdTurn) >= 0.02) {
          sendJoyPacket(cmdFwd, cmdTurn);
        }
      }, JOY_INTERVAL_MS);
    }
  }

  function stopDriveLoop(sendZero = true) {
    if (joyTimer) {
      clearInterval(joyTimer);
      joyTimer = null;
    }
    cmdFwd = 0;
    cmdTurn = 0;
    joyFwdVal.textContent = '0%';
    joyTurnVal.textContent = '0%';
    if (sendZero && baseUrl) {
      sendCmd('joy', { f: '0', t: '0' });
    }
  }

  // Telemetry & Rendering
  function updateGauge(tilt) {
    const clamped = Math.max(-35, Math.min(35, Number(tilt) || 0));
    const pct = ((clamped + 35) / 70) * 100;
    gaugeNeedle.style.left = `${pct.toFixed(2)}%`;
    const absT = Math.abs(clamped);
    gaugeNeedle.className = 'gauge-needle' + (absT >= 20 ? ' bad' : absT >= 10 ? ' warn' : '');
  }

  function updateTelemetryUI(d) {
    connected = true;
    fails = 0;

    if (!d.mpu) setBadge('MPU yok', 'bad');
    else if (d.state === 2) setBadge('Dengede', 'ok');
    else if (d.state === 1) setBadge('Dik bekliyor', 'warn');
    else if (d.state === 3) setBadge('Yön testi', 'warn');
    else if (!d.gyroOk) setBadge('Gyro sıfırlanıyor', 'warn');
    else setBadge('Motor kapalı', 'muted');

    valTilt.textContent = fmtNum(d.tilt, 1);
    valSpeed.textContent = Number.isFinite(d.speed) ? String(Math.round(d.speed)) : '—';
    updateGauge(d.tilt);

    if (Number.isFinite(d.batV) && d.batV >= 0) {
      valBat.textContent = `${fmtNum(d.batV, 2)}V`;
      lblBat.textContent = `Pil (%${d.batPct ?? 0})`;
    } else {
      valBat.textContent = '—';
      lblBat.textContent = 'Pil (ADC yok)';
    }

    if (Array.isArray(d.ir) && d.ir.length === 3) {
      irLeft.classList.toggle('hit', Boolean(d.ir[0]));
      irMid.classList.toggle('hit', Boolean(d.ir[1]));
      irRight.classList.toggle('hit', Boolean(d.ir[2]));
    }

    if (Date.now() > noteHoldUntil) {
      statusNote.textContent = d.note || (d.state === 2 ? 'Robot dengede, sürüşe hazır.' : 'BAŞLA ile dengeyi başlatabilirsiniz.');
    }

    if (missionActive) {
      recordMissionSample(d);
    }
    prevState = d.state;
  }

  async function pollOnce() {
    if (!baseUrl) return;
    try {
      const res = await fetch(`${baseUrl}/api/state`, {
        cache: 'no-store',
        signal: AbortSignal.timeout(1800)
      });
      if (!res.ok) throw new Error('HTTP ' + res.status);
      const data = await res.json();
      updateTelemetryUI(data);
    } catch {
      fails += 1;
      if (fails > 2) {
        connected = false;
        setBadge('Bağlantı yok', 'bad');
        stopDriveLoop(false);
        if (Date.now() > noteHoldUntil) {
          statusNote.textContent = 'Robota ulaşılamıyor. Wi-Fi (DengeRobotu) ve IP adresini kontrol edin.';
        }
      }
    } finally {
      pollTimer = setTimeout(pollOnce, POLL_MS);
    }
  }

  // Mission Logger
  function recordMissionSample(d) {
    const now = Date.now();
    const absT = Math.abs(Number(d.tilt) || 0);
    missionAbsSum += absT;
    if (absT > missionMaxTilt) missionMaxTilt = absT;

    if (prevState === 2 && d.state !== 2 && absT >= 25) {
      missionFalls += 1;
    }

    if (Number.isFinite(d.batV) && d.batV >= 0) {
      if (missionStartBat === null) missionStartBat = d.batV;
      missionEndBat = d.batV;
    }

    missionRows.push({
      ts: new Date(now).toISOString(),
      elapsedSec: ((now - missionStartMs) / 1000).toFixed(2),
      state: d.state,
      tilt: (Number(d.tilt) || 0).toFixed(3),
      rate: (Number(d.rate) || 0).toFixed(2),
      speed: Math.round(Number(d.speed) || 0),
      batV: Number.isFinite(d.batV) && d.batV >= 0 ? d.batV.toFixed(2) : '',
      irL: d.ir && d.ir[0] ? 1 : 0,
      irM: d.ir && d.ir[1] ? 1 : 0,
      irR: d.ir && d.ir[2] ? 1 : 0
    });

    logDur.textContent = fmtDur(now - missionStartMs);
    logSamples.textContent = String(missionRows.length);
    logMaxTilt.textContent = `${fmtNum(missionMaxTilt, 1)}°`;
    logFalls.textContent = String(missionFalls);
  }

  function toggleMission() {
    if (!missionActive) {
      missionActive = true;
      missionStartMs = Date.now();
      missionEndMs = 0;
      missionRows = [];
      missionAbsSum = 0;
      missionMaxTilt = 0;
      missionFalls = 0;
      missionStartBat = null;
      missionEndBat = null;

      logState.textContent = 'Kayıtta';
      logState.classList.add('rec');
      btnMission.textContent = '■ Görevi Bitir';
      btnMission.classList.add('recording');
      btnTxtReport.disabled = true;
      btnCsvReport.disabled = true;
      showNote('Görev kaydı başladı.');
    } else {
      missionActive = false;
      missionEndMs = Date.now();
      logState.textContent = 'Tamamlandı';
      logState.classList.remove('rec');
      btnMission.textContent = '● Yeni Görev';
      btnMission.classList.remove('recording');
      const hasData = missionRows.length > 0;
      btnTxtReport.disabled = !hasData;
      btnCsvReport.disabled = !hasData;
      showNote(hasData ? 'Görev tamamlandı. Rapor indirebilirsiniz.' : 'Kayıt sırasında veri alınamadı.');
    }
  }

  function triggerDownload(filename, content, mime) {
    const blob = new Blob([content], { type: mime });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  function stampName() {
    return new Date(missionStartMs || Date.now()).toISOString().replace(/[:.]/g, '-').slice(0, 19);
  }

  function downloadTxtReport() {
    if (!missionRows.length) return;
    const durMs = (missionEndMs || Date.now()) - missionStartMs;
    const avgTilt = missionAbsSum / missionRows.length;
    const lines = [
      'ÇDTP İki Tekerlekli Denge Robotu — Görev Raporu',
      '================================================',
      `Başlangıç       : ${new Date(missionStartMs).toLocaleString('tr-TR')}`,
      `Bitiş           : ${new Date(missionEndMs || Date.now()).toLocaleString('tr-TR')}`,
      `Süre            : ${fmtDur(durMs)} (${(durMs / 1000).toFixed(1)} sn)`,
      `Örnek Sayısı    : ${missionRows.length}`,
      `Maks. |Eğim|    : ${missionMaxTilt.toFixed(2)}°`,
      `Ort.  |Eğim|    : ${avgTilt.toFixed(2)}°`,
      `Düşüş Sayısı    : ${missionFalls}`,
      `Başlangıç Pil   : ${missionStartBat !== null ? missionStartBat.toFixed(2) + ' V' : 'ADC bağlı değil'}`,
      `Bitiş Pil       : ${missionEndBat !== null ? missionEndBat.toFixed(2) + ' V' : 'ADC bağlı değil'}`,
      `Robot Adresi    : ${baseUrl}`
    ];
    triggerDownload(`cdtp-gorev-raporu-${stampName()}.txt`, lines.join('\n') + '\n', 'text/plain;charset=utf-8');
  }

  function downloadCsvReport() {
    if (!missionRows.length) return;
    const header = 'timestamp,elapsed_s,state,tilt_deg,rate_dps,speed_sps,bat_v,ir_left,ir_mid,ir_right';
    const body = missionRows.map((r) =>
      `${r.ts},${r.elapsedSec},${r.state},${r.tilt},${r.rate},${r.speed},${r.batV},${r.irL},${r.irM},${r.irR}`
    );
    triggerDownload(`cdtp-gorev-log-${stampName()}.csv`, [header, ...body].join('\n') + '\n', 'text/csv;charset=utf-8');
  }

  // Tabs
  function switchMode(mode) {
    stopDriveLoop(true);
    const isDpad = mode === 'dpad';
    tabDpad.classList.toggle('active', isDpad);
    tabDpad.setAttribute('aria-selected', String(isDpad));
    tabJoy.classList.toggle('active', !isDpad);
    tabJoy.setAttribute('aria-selected', String(!isDpad));
    dpadPanel.classList.toggle('hidden', !isDpad);
    joyPanel.classList.toggle('hidden', isDpad);
  }

  // D-Pad Pointer Events
  document.querySelectorAll('.dpad-btn[data-f]').forEach((btn) => {
    const f = Number(btn.dataset.f);
    const t = Number(btn.dataset.t);
    const release = () => {
      btn.classList.remove('active');
      if (cmdFwd === f && cmdTurn === t) {
        stopDriveLoop(true);
      }
    };
    btn.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      try { btn.setPointerCapture(e.pointerId); } catch {}
      btn.classList.add('active');
      setDriveVector(f, t);
    });
    btn.addEventListener('pointerup', release);
    btn.addEventListener('pointercancel', release);
    btn.addEventListener('lostpointercapture', release);
  });

  btnPadStop.addEventListener('click', () => {
    stopDriveLoop(true);
    sendCmd('cancel');
  });

  // Virtual Joystick Pointer Events
  let joyPointerId = null;
  function updateJoystickFromPoint(clientX, clientY) {
    const rect = joyBase.getBoundingClientRect();
    const cx = rect.left + rect.width / 2;
    const cy = rect.top + rect.height / 2;
    const maxR = rect.width / 2 - 36;
    let dx = clientX - cx;
    let dy = clientY - cy;
    const dist = Math.hypot(dx, dy);
    if (dist > maxR && dist > 0) {
      dx = (dx / dist) * maxR;
      dy = (dy / dist) * maxR;
    }
    joyKnob.style.transform = `translate(${dx.toFixed(1)}px, ${dy.toFixed(1)}px)`;
    const normTurn = maxR > 0 ? dx / maxR : 0;
    const normFwd = maxR > 0 ? -dy / maxR : 0;
    const deadzone = 0.08;
    const outF = Math.abs(normFwd) < deadzone ? 0 : normFwd;
    const outT = Math.abs(normTurn) < deadzone ? 0 : normTurn;
    setDriveVector(outF, outT);
  }

  function releaseJoystick() {
    joyPointerId = null;
    joyKnob.classList.remove('dragging');
    joyKnob.style.transform = 'translate(0px, 0px)';
    stopDriveLoop(true);
  }

  joyBase.addEventListener('pointerdown', (e) => {
    e.preventDefault();
    joyPointerId = e.pointerId;
    try { joyBase.setPointerCapture(e.pointerId); } catch {}
    joyKnob.classList.add('dragging');
    updateJoystickFromPoint(e.clientX, e.clientY);
  });
  joyBase.addEventListener('pointermove', (e) => {
    if (e.pointerId !== joyPointerId) return;
    e.preventDefault();
    updateJoystickFromPoint(e.clientX, e.clientY);
  });
  joyBase.addEventListener('pointerup', (e) => {
    if (e.pointerId === joyPointerId) releaseJoystick();
  });
  joyBase.addEventListener('pointercancel', (e) => {
    if (e.pointerId === joyPointerId) releaseJoystick();
  });
  joyBase.addEventListener('lostpointercapture', releaseJoystick);

  // Keyboard support (WASD + Arrows + Space)
  const keysHeld = new Set();
  function recomputeKeyboard() {
    let f = 0;
    let t = 0;
    if (keysHeld.has('w') || keysHeld.has('arrowup')) f += 1;
    if (keysHeld.has('s') || keysHeld.has('arrowdown')) f -= 1;
    if (keysHeld.has('d') || keysHeld.has('arrowright')) t += 1;
    if (keysHeld.has('a') || keysHeld.has('arrowleft')) t -= 1;
    setDriveVector(f, t);
  }

  window.addEventListener('keydown', (e) => {
    if (e.target.matches('input, textarea, select')) return;
    const k = e.key.toLowerCase();
    if (k === ' ') {
      e.preventDefault();
      if (!e.repeat) {
        keysHeld.clear();
        stopDriveLoop(true);
        sendCmd('stop');
        showNote('ACİL DUR gönderildi!');
      }
      return;
    }
    if (['w', 'a', 's', 'd', 'arrowup', 'arrowdown', 'arrowleft', 'arrowright'].includes(k)) {
      e.preventDefault();
      if (!keysHeld.has(k)) {
        keysHeld.add(k);
        recomputeKeyboard();
      }
    }
  });

  window.addEventListener('keyup', (e) => {
    const k = e.key.toLowerCase();
    if (keysHeld.delete(k)) {
      recomputeKeyboard();
    }
  });

  window.addEventListener('blur', () => {
    keysHeld.clear();
    releaseJoystick();
  });

  // UI Listeners
  btnConnect.addEventListener('click', applyIpAndConnect);
  ipInput.addEventListener('keydown', (e) => {
    if (e.key === 'Enter') applyIpAndConnect();
  });
  btnStart.addEventListener('click', () => sendCmd('start'));
  btnEmergency.addEventListener('click', () => {
    keysHeld.clear();
    stopDriveLoop(true);
    sendCmd('stop');
    showNote('ACİL DUR gönderildi!');
  });
  speedGain.addEventListener('input', () => {
    speedGainVal.textContent = `%${speedGain.value}`;
  });
  tabDpad.addEventListener('click', () => switchMode('dpad'));
  tabJoy.addEventListener('click', () => switchMode('joy'));
  btnMission.addEventListener('click', toggleMission);
  btnTxtReport.addEventListener('click', downloadTxtReport);
  btnCsvReport.addEventListener('click', downloadCsvReport);

  // Init
  let savedIp = DEFAULT_IP;
  try { savedIp = localStorage.getItem(STORAGE_KEY) || DEFAULT_IP; } catch {}
  ipInput.value = savedIp;
  baseUrl = normalizeBaseUrl(savedIp);
  pidLink.href = baseUrl + '/';
  pollOnce();
})();
