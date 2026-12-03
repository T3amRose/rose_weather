// rose_weather | NUI
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'rose_weather';
const IN_GAME = typeof GetParentResourceName === 'function';
const $ = (id) => document.getElementById(id);

let meta = null;          // Zonen, Wettertypen, Ereignisse, Kuesten
let data = null;          // aktueller Zustand
let selectedZone = null;
let dragging = {};        // Regler, die gerade bedient werden, nicht ueberschreiben

const EVENT_INFO = {
    tornado:   { desc: 'Wandernder Wirbelsturm. Saugt Autos, Leute und Mülltonnen an und schleudert sie hoch.', where: true },
    meteor:    { desc: 'Brennende Gesteinsbrocken schlagen im Umkreis ein und explodieren.', where: true },
    tsunami:   { desc: 'Vorwarnung mit Countdown, dann rollt eine Wellenfront über die Küste ins Land.', coast: true },
    hurricane: { desc: 'Riesiger Sturm mit Auge, Dauerregen, Blitzen, Stromausfällen und Tornados am Rand.', where: true },
    quake:     { desc: 'Boden bebt, Autos hüpfen, Alarmanlagen gehen los, Leute fallen um. Mit Nachbeben.', where: true, magnitude: true },
    sandstorm: { desc: 'Sicht fast null, Staub, Husten ohne Maske. Standard: Sandy Shores & Harmony.', zone: true, defaultZone: 'desert' },
    storm:     { desc: 'Orkanböen + Gewitter. Bewegt Mülltonnen, Container, Kegel, schiebt Autos.', zone: true, all: true, strength: true },
    aurora:    { desc: 'Himmelsereignis: Nordlichter in Grün, Lila, Blau oder Rot. Nur nachts und bei klarem Himmel zu sehen.' },
    starfall:  { desc: 'Himmelsereignis: viele Sternschnuppen mit leuchtenden Schweifen. Nur nachts und bei klarem Himmel.' },
};
const EVENT_ORDER = ['storm', 'tornado', 'hurricane', 'meteor', 'tsunami', 'quake', 'sandstorm', 'aurora', 'starfall'];
const WEATHER_ORDER = ['EXTRASUNNY', 'CLEAR', 'CLOUDS', 'OVERCAST', 'CLEARING', 'SMOG', 'FOGGY', 'RAIN', 'THUNDER',
    'SNOWLIGHT', 'SNOW', 'BLIZZARD', 'XMAS', 'SANDSTORM', 'HALLOWEEN'];

function post(name, body = {}) {
    if (!IN_GAME) { console.log('[nui]', name, body); return Promise.resolve(); }
    return fetch(`https://${RES}/${name}`, {
        method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(body),
    }).catch(() => {});
}
const action = (name, d) => post('action', { name, data: d });

const pad = (n) => String(n).padStart(2, '0');
const weatherMeta = (id) => (meta && meta.weatherTypes.find((w) => w.id === id)) || { id, label: id, icon: '❔' };
const fmtTime = (s) => (s >= 60 ? `${Math.floor(s / 60)}:${pad(s % 60)} min` : `${s} s`);

/* ------------------------------------------------------------------ */
/* Panel aufbauen                                                      */
/* ------------------------------------------------------------------ */
function buildPanel() {
    meta.weatherTypes.sort((a, b) => WEATHER_ORDER.indexOf(a.id) - WEATHER_ORDER.indexOf(b.id));

    // Wetter-Buttons Zone
    const grid = $('weather-grid');
    grid.innerHTML = '';
    meta.weatherTypes.forEach((w) => {
        const b = document.createElement('button');
        b.className = 'w-btn';
        b.dataset.weather = w.id;
        if (w.snow) b.dataset.snow = '1';
        b.innerHTML = `<span>${w.icon}</span>${w.label}`;
        b.onclick = () => selectedZone && action('zoneWeather', { zone: selectedZone, weather: w.id });
        grid.appendChild(b);
    });

    // Wetter-Buttons alle Zonen
    const all = $('all-weather-grid');
    all.innerHTML = '';
    meta.weatherTypes.forEach((w) => {
        const b = document.createElement('button');
        b.className = 'w-btn';
        if (w.snow) b.dataset.snow = '1';
        b.innerHTML = `<span>${w.icon}</span>${w.label}`;
        b.onclick = () => action('zoneWeather', { zone: 'all', weather: w.id });
        all.appendChild(b);
    });

    buildEvents();
}

function zoneOptions(withAll, withHere, selected) {
    let html = '';
    if (withHere) html += `<option value="here">📍 Meine Zone</option>`;
    if (withAll) html += `<option value="all">🌐 Überall</option>`;
    meta.zones.forEach((z) => { html += `<option value="${z.id}" ${z.id === selected ? 'selected' : ''}>${z.label}</option>`; });
    return html;
}

function buildEvents() {
    const grid = $('event-grid');
    grid.innerHTML = '';
    const sorted = [...meta.events].sort((a, b) => EVENT_ORDER.indexOf(a.id) - EVENT_ORDER.indexOf(b.id));

    sorted.forEach((ev) => {
        const info = EVENT_INFO[ev.id] || { desc: '' };
        const card = document.createElement('div');
        card.className = 'ev-card';
        card.dataset.icon = ev.icon;
        const opts = { type: ev.id, where: 'random' };

        let html = `<div class="ev-title"><span>${ev.icon}</span>${ev.label}</div><div class="ev-desc">${info.desc}</div>`;
        if (info.where) html += `<div class="seg"><button data-w="me">📍 Bei mir</button><button data-w="random" class="on">🎲 Zufällig</button></div>`;
        if (info.coast) html += `<select class="coast">${meta.coasts.map((c) => `<option value="${c.id}">${c.label}</option>`).join('')}</select>`;
        if (info.zone) html += `<select class="zone">${zoneOptions(info.all, true, info.defaultZone)}</select>`;
        if (info.magnitude) html += `<div class="row">Stärke <input type="range" class="mag" min="${meta.quake.min * 10 - 20}" max="95" value="60"><b class="mag-val">6.0</b></div>`;
        if (info.strength) html += `<div class="row">Stärke <input type="range" class="str" min="40" max="100" value="90"><b class="str-val">90%</b></div>`;
        html += `<button class="btn primary go">${ev.icon} Auslösen</button>`;
        card.innerHTML = html;

        card.querySelectorAll('.seg button').forEach((b) => {
            b.onclick = () => {
                card.querySelectorAll('.seg button').forEach((x) => x.classList.remove('on'));
                b.classList.add('on');
                opts.where = b.dataset.w;
            };
        });
        const mag = card.querySelector('.mag');
        if (mag) mag.oninput = () => { card.querySelector('.mag-val').textContent = (mag.value / 10).toFixed(1); };
        const str = card.querySelector('.str');
        if (str) str.oninput = () => { card.querySelector('.str-val').textContent = `${str.value}%`; };

        const go = card.querySelector('.go');
        let armed = null;
        go.onclick = () => {
            // Gefaehrliche Ereignisse: zweimal klicken
            const dangerous = ['tornado', 'meteor', 'tsunami', 'hurricane', 'quake'].includes(ev.id);
            if (dangerous && !armed) {
                go.classList.add('confirm');
                go.textContent = 'Wirklich auslösen?';
                armed = setTimeout(() => { armed = null; go.classList.remove('confirm'); go.innerHTML = `${ev.icon} Auslösen`; }, 2500);
                return;
            }
            clearTimeout(armed); armed = null;
            go.classList.remove('confirm');
            go.innerHTML = `${ev.icon} Auslösen`;
            const d = { ...opts };
            const coast = card.querySelector('.coast'); if (coast) d.coast = coast.value;
            const zone = card.querySelector('.zone'); if (zone) d.zone = zone.value;
            if (mag) d.magnitude = mag.value / 10;
            if (str) d.strength = str.value / 100;
            action('startEvent', d);
            toast(`${ev.label} ausgelöst`, 'success');
        };
        grid.appendChild(card);
    });
}

/* ------------------------------------------------------------------ */
/* Panel aktualisieren                                                 */
/* ------------------------------------------------------------------ */
function render() {
    if (!meta || !data) return;
    const st = data.state || { zones: {} };

    $('clock').textContent = `${pad(data.time.hour)}:${pad(data.time.minute)}`;
    const wm = weatherMeta(data.me.weather);
    $('me-line').textContent = `Du: ${data.me.zoneLabel} · ${wm.icon} ${wm.label} · ${Math.round(data.me.temp ?? 0)}°C`;

    $('snow-toggle').checked = !!st.snow;
    $('snow-state').textContent = st.snow ? 'AN' : 'AUS';

    // Zonenliste
    const list = $('zone-list');
    if (!selectedZone) selectedZone = data.me.zone || meta.zones[0].id;
    list.innerHTML = '';
    meta.zones.forEach((z) => {
        const zs = st.zones[z.id] || {};
        const w = weatherMeta(zs.weather);
        let shown = st.snow && !weatherMeta(zs.weather).snow && zs.weather !== 'SANDSTORM' ? ' → ❄' : '';
        const rt = data.temps && data.temps[z.id];
        if (rt) shown += ` · 🌡 ${rt.label} ${Math.round(rt.temp)}°C`;
        const el = document.createElement('div');
        el.className = 'zone-card' + (z.id === selectedZone ? ' active' : '') + (z.id === data.me.zone ? ' me' : '');
        el.innerHTML = `
            <div class="zc-icon">${w.icon}</div>
            <div><div class="zc-name">${z.label}</div><div class="zc-sub">${w.label}${shown}</div></div>
            <div class="zc-wind" title="Wind"><div style="width:${Math.round((zs.wind || 0) * 100)}%"></div></div>
            <div class="zc-flags">${zs.locked ? '🔒' : ''}</div>`;
        el.onclick = () => { selectedZone = z.id; render(); };
        list.appendChild(el);
    });

    // Zonendetail
    const z = meta.zones.find((x) => x.id === selectedZone);
    const zs = st.zones[selectedZone] || {};
    $('zd-title').textContent = z ? z.label : '–';
    let sub = zs.locked ? 'Wetter festgehalten – kein automatischer Wechsel.' : 'Automatischer Wechsel';
    if (!zs.locked && st.cycle && zs.nextChange) {
        const left = Math.max(0, zs.nextChange - data.now);
        sub += ` in ${Math.ceil(left / 60)} min`;
    } else if (!st.cycle) sub = 'Wetterzyklus ist global aus.';
    $('zd-sub').textContent = sub;
    $('zd-lock').checked = !!zs.locked;
    document.querySelectorAll('#weather-grid .w-btn').forEach((b) => {
        b.classList.toggle('active', b.dataset.weather === zs.weather);
    });
    // Schneewetter nur mit Schnee-Schalter
    document.querySelectorAll('.w-btn[data-snow="1"]').forEach((b) => {
        b.disabled = !st.snow;
        b.title = st.snow ? '' : 'Nur mit Schnee-Schalter (oben) möglich';
    });
    if (!dragging.wind) {
        $('zd-wind').value = Math.round((zs.wind || 0) * 100);
        $('zd-wind-val').textContent = `${$('zd-wind').value} %`;
    }

    // Welt
    if (!dragging.time) {
        $('t-slider').value = data.time.hour * 60 + data.time.minute;
        $('t-hour').textContent = pad(data.time.hour);
        $('t-min').textContent = pad(data.time.minute);
    }
    $('t-freeze').checked = !!data.time.freeze;
    // Echtzeit: Zeit kommt vom Server, Regler sperren
    const real = !!data.time.real;
    $('t-real').checked = real;
    $('t-real-hint').classList.toggle('hidden', !real);
    $('t-slider').disabled = real;
    $('t-freeze').disabled = real;
    document.querySelectorAll('[data-time]').forEach((b) => { b.disabled = real; });
    $('g-cycle').checked = !!st.cycle;
    $('g-auto').checked = !!st.autoEvents;
    $('g-blackout').checked = !!st.blackout;
    if (!dragging.dir) {
        $('wind-dir').value = Math.round(st.windDir || 0);
        $('compass-needle').style.transform = `rotate(${-(st.windDir || 0)}deg)`;
    }

    // Aktive Ereignisse
    const evs = data.events || [];
    const badge = $('event-badge');
    badge.textContent = evs.length;
    badge.classList.toggle('hidden', evs.length === 0);
    const al = $('active-list');
    if (!evs.length) {
        al.innerHTML = '<p class="empty">Keine Unwetter aktiv.</p>';
    } else {
        al.innerHTML = '';
        evs.forEach((e) => {
            const el = document.createElement('div');
            el.className = 'ae-item' + (e.silent ? ' silent' : '');
            el.innerHTML = `<div class="ae-icon">${e.icon}</div>
                <div><div class="ae-name">${e.label}</div>
                <div class="ae-sub">${e.info ? e.info + ' · ' : ''}noch ${fmtTime(e.remaining)}</div></div>
                <button class="btn danger small">Stop</button>`;
            el.querySelector('button').onclick = () => action('stopEvent', { id: e.id });
            al.appendChild(el);
        });
    }
}

/* ------------------------------------------------------------------ */
/* Steuerelemente                                                      */
/* ------------------------------------------------------------------ */
document.querySelectorAll('.tab').forEach((t) => {
    t.onclick = () => {
        document.querySelectorAll('.tab').forEach((x) => x.classList.remove('active'));
        document.querySelectorAll('.tab-page').forEach((x) => x.classList.remove('active'));
        t.classList.add('active');
        $('tab-' + t.dataset.tab).classList.add('active');
    };
});

$('close').onclick = closePanel;
document.addEventListener('keydown', (e) => { if (e.key === 'Escape') closePanel(); });

function closePanel() {
    $('panel').classList.add('hidden');
    post('close');
}

$('snow-toggle').onchange = (e) => {
    action('snow', { on: e.target.checked });
    $('snow-state').textContent = e.target.checked ? 'AN' : 'AUS';
    toast(e.target.checked ? 'Schnee aktiviert ❄' : 'Schnee deaktiviert', 'success');
};

$('zd-lock').onchange = (e) => action('zoneLock', { zone: selectedZone, locked: e.target.checked });

const wind = $('zd-wind');
wind.oninput = () => { dragging.wind = true; $('zd-wind-val').textContent = `${wind.value} %`; };
wind.onchange = () => { action('zoneWind', { zone: selectedZone, wind: wind.value / 100 }); setTimeout(() => (dragging.wind = false), 1500); };

const ts = $('t-slider');
ts.oninput = () => {
    dragging.time = true;
    $('t-hour').textContent = pad(Math.floor(ts.value / 60));
    $('t-min').textContent = pad(ts.value % 60);
};
ts.onchange = () => {
    action('time', { hour: Math.floor(ts.value / 60), minute: ts.value % 60 });
    setTimeout(() => (dragging.time = false), 1500);
};
document.querySelectorAll('[data-time]').forEach((b) => {
    b.onclick = () => {
        const [h, m] = b.dataset.time.split(':').map(Number);
        action('time', { hour: h, minute: m });
    };
});
$('t-freeze').onchange = (e) => action('freeze', { on: e.target.checked });
$('t-real').onchange = (e) => action('realTime', { on: e.target.checked });
$('g-cycle').onchange = (e) => action('cycle', { on: e.target.checked });$('g-auto').onchange = (e) => action('autoEvents', { on: e.target.checked });
$('g-blackout').onchange = (e) => action('blackout', { on: e.target.checked });

const wd = $('wind-dir');
wd.oninput = () => { dragging.dir = true; $('compass-needle').style.transform = `rotate(${-wd.value}deg)`; };
wd.onchange = () => { action('windDir', { dir: Number(wd.value) }); setTimeout(() => (dragging.dir = false), 1500); };

$('all-wind-apply').onclick = () => action('zoneWind', { zone: 'all', wind: $('all-wind').value / 100 });

let stopArmed = null;
$('stop-all').onclick = () => {
    const b = $('stop-all');
    if (!stopArmed) {
        b.textContent = 'Sicher?';
        stopArmed = setTimeout(() => { stopArmed = null; b.textContent = 'Alle stoppen'; }, 2500);
        return;
    }
    clearTimeout(stopArmed); stopArmed = null;
    b.textContent = 'Alle stoppen';
    action('stopAll', {});
};

/* ------------------------------------------------------------------ */
/* HUD, Warnungen, Overlays                                            */
/* ------------------------------------------------------------------ */
function toast(text, kind = 'info') {
    const t = document.createElement('div');
    t.className = 'toast ' + kind;
    t.textContent = text;
    $('toasts').appendChild(t);
    setTimeout(() => { t.classList.add('out'); setTimeout(() => t.remove(), 400); }, 4500);
}

let alertTimer = null;
function showAlert(m) {
    $('alert-icon').textContent = m.icon || '⚠️';
    $('alert-title').textContent = m.title;
    $('alert-text').textContent = m.text;
    const a = $('alert');
    a.className = m.level === 'info' ? 'info' : '';
    a.classList.remove('hidden');
    clearTimeout(alertTimer);
    alertTimer = setTimeout(() => a.classList.add('hidden'), m.level === 'info' ? 7000 : 14000);
    if (m.quiet) return;
    if (m.siren) siren(); else gong();
}

// Sirene ohne Audiodatei (WebAudio)
let audioCtx = null;
function ctx() {
    if (!audioCtx) audioCtx = new (window.AudioContext || window.webkitAudioContext)();
    if (audioCtx.state === 'suspended') audioCtx.resume().catch(() => {});
    return audioCtx;
}
function siren() {
    try {
        const c = ctx();
        const o = c.createOscillator();
        const g = c.createGain();
        o.type = 'sawtooth';
        const t = c.currentTime;
        for (let i = 0; i < 4; i++) {
            o.frequency.setValueAtTime(520, t + i * 1.6);
            o.frequency.linearRampToValueAtTime(980, t + i * 1.6 + 0.8);
            o.frequency.linearRampToValueAtTime(520, t + i * 1.6 + 1.6);
        }
        g.gain.setValueAtTime(0.0001, t);
        g.gain.exponentialRampToValueAtTime(0.06, t + 0.3);
        g.gain.setValueAtTime(0.06, t + 6.0);
        g.gain.exponentialRampToValueAtTime(0.0001, t + 6.4);
        o.connect(g).connect(c.destination);
        o.start(t); o.stop(t + 6.5);
    } catch (e) { /* kein Audio */ }
}
function gong() {
    try {
        const c = ctx();
        [660, 880].forEach((f, i) => {
            const o = c.createOscillator();
            const g = c.createGain();
            const t = c.currentTime + i * 0.35;
            o.frequency.value = f; o.type = 'sine';
            g.gain.setValueAtTime(0.0001, t);
            g.gain.exponentialRampToValueAtTime(0.08, t + 0.02);
            g.gain.exponentialRampToValueAtTime(0.0001, t + 1.2);
            o.connect(g).connect(c.destination);
            o.start(t); o.stop(t + 1.3);
        });
    } catch (e) { /* kein Audio */ }
}

/* ------------------------------------------------------------------ */
/* Meteor-Sounds (WebAudio, keine Audiodateien)                        */
/* Nur Anflug: tiefes Grollen + leises Brausen. Lautstaerke/Richtung    */
/* kommen laufend aus dem Spiel. Einschlag = GTA-Explosion.            */
/* ------------------------------------------------------------------ */
let noiseBuf = null;
let fxBus = null;
function bus() {
    // Kompressor davor, damit viele Einschlaege nicht uebersteuern
    if (fxBus) return fxBus;
    const c = ctx();
    fxBus = c.createDynamicsCompressor();
    fxBus.threshold.value = -14; fxBus.ratio.value = 6;
    fxBus.connect(c.destination);
    return fxBus;
}
function noise() {
    if (noiseBuf) return noiseBuf;
    const c = ctx();
    const len = c.sampleRate * 2;
    noiseBuf = c.createBuffer(1, len, c.sampleRate);
    const d = noiseBuf.getChannelData(0);
    let brown = 0;
    for (let i = 0; i < len; i++) {
        const w = Math.random() * 2 - 1;
        brown = (brown + 0.02 * w) / 1.02;
        d[i] = w * 0.5 + brown * 3.0;   // weisses + braunes Rauschen
    }
    return noiseBuf;
}
function voiceOut(panValue) {
    const c = ctx();
    const out = c.createGain();
    out.gain.value = 0.0001;
    let pan = null;
    if (c.createStereoPanner) {
        pan = c.createStereoPanner();
        pan.pan.value = panValue || 0;
        out.connect(pan).connect(bus());
    } else out.connect(bus());
    return { out, pan };
}
const meteorVoices = new Map();
function meteorStart(m) {
    const c = ctx();
    const t = c.currentTime;
    const dur = Math.max(0.5, m.flight || 5);
    const { out, pan } = voiceOut(m.pan);
    const nodes = [];

    // Leises, dunkles Brausen (nur noch ein Hauch – kein Pfeifen mehr)
    const src = c.createBufferSource(); src.buffer = noise(); src.loop = true;
    const bp = c.createBiquadFilter(); bp.type = 'lowpass';
    const air = c.createGain();
    if (m.kind === 'star') {
        bp.frequency.setValueAtTime(400, t);
        bp.frequency.linearRampToValueAtTime(900, t + dur * 0.5);
        bp.frequency.linearRampToValueAtTime(300, t + dur);
        air.gain.value = 0.25;
    } else {
        bp.frequency.setValueAtTime(250, t);
        bp.frequency.exponentialRampToValueAtTime(m.big ? 500 : 650, t + dur);
        air.gain.value = 0.18;
    }
    src.connect(bp).connect(air).connect(out); src.start(t); nodes.push(src);

    if (m.kind !== 'star') {
        // Tiefes Grollen (der eigentliche Anflug-Sound)
        const src2 = c.createBufferSource(); src2.buffer = noise(); src2.loop = true;
        const lp = c.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = m.big ? 110 : 150;
        const g2 = c.createGain(); g2.gain.value = m.big ? 1.3 : 0.9;
        src2.connect(lp).connect(g2).connect(out); src2.start(t); nodes.push(src2);
    }

    out.gain.setTargetAtTime(Math.max(0.0001, m.gain || 0), t, 0.1);
    meteorVoices.set(m.id, { out, pan, nodes });
    // Sicherheit: nie endlos weiterlaufen
    setTimeout(() => meteorStop(m.id, 0.3), (dur + 3) * 1000);
}
function meteorUpdate(m) {
    const v = meteorVoices.get(m.id);
    if (!v) return;
    const t = ctx().currentTime;
    v.out.gain.setTargetAtTime(Math.max(0.0001, m.gain || 0), t, 0.08);
    if (v.pan) v.pan.pan.setTargetAtTime(m.pan || 0, t, 0.08);
}
function meteorStop(id, fade = 0.08) {
    const v = meteorVoices.get(id);
    if (!v) return;
    meteorVoices.delete(id);
    const t = ctx().currentTime;
    v.out.gain.cancelScheduledValues(t);
    v.out.gain.setTargetAtTime(0.0001, t, fade);
    v.nodes.forEach((n) => { try { n.stop(t + fade * 6); } catch (e) { /* schon gestoppt */ } });
}
function meteorSound(m) {
    try {
        switch (m.type) {
            case 'start': meteorStart(m); break;
            case 'update': meteorUpdate(m); break;
            case 'stop': meteorStop(m.id); break;
            case 'impact': meteorStop(m.id, 0.05); break; // Einschlag-Ton kommt nur noch von der GTA-Explosion
        }
    } catch (e) { /* kein Audio */ }
}

// Bildschirm-Effekte (Frost, Sand) und Tsunami-Countdown – ein Wetter-HUD gibt es nicht mehr
function updateEffects(m) {
    $('ov-frost').style.opacity = (m.frost || 0) * 0.9;
    $('ov-sand').style.opacity = Math.min(0.85, (m.sand || 0) * 0.85);

    const cd = $('countdown');
    if (m.countdown && m.countdown.seconds >= 0) {
        cd.classList.remove('hidden');
        $('countdown-label').textContent = m.countdown.label;
        $('countdown-value').textContent = m.countdown.seconds;
    } else cd.classList.add('hidden');
}

function flash(kind) {
    if (kind === 'water') {
        const w = $('ov-water');
        w.style.opacity = 0.85;
        setTimeout(() => (w.style.opacity = 0), 1400);
    }
}

/* ------------------------------------------------------------------ */
/* Nachrichten vom Spiel                                               */
/* ------------------------------------------------------------------ */
window.addEventListener('message', (e) => {
    const m = e.data || {};
    switch (m.action) {
        case 'open':
            meta = m.meta; data = m.data;
            selectedZone = data.me.zone;
            buildPanel(); render();
            $('panel').classList.remove('hidden');
            break;
        case 'update':
            data = m.data;
            if (!$('panel').classList.contains('hidden')) render();
            break;
        case 'effects': updateEffects(m); break;
        case 'meteorSound': meteorSound(m); break;
        case 'alert': showAlert(m); break;
        case 'toast': toast(m.text, m.kind); break;
        case 'flash': flash(m.kind); break;
    }
});

/* ------------------------------------------------------------------ */
/* Vorschau im Browser (ausserhalb von FiveM)                          */
/* ------------------------------------------------------------------ */
if (!IN_GAME) {
    const W = { EXTRASUNNY: ['Strahlend', '☀️'], CLEAR: ['Klar', '🌤️'], CLOUDS: ['Wolkig', '⛅'], OVERCAST: ['Bedeckt', '☁️'],
        SMOG: ['Smog', '🌫️'], FOGGY: ['Nebel', '🌁'], CLEARING: ['Aufklarend', '🌦️'], RAIN: ['Regen', '🌧️'],
        THUNDER: ['Gewitter', '⛈️'], SNOWLIGHT: ['Leichter Schnee', '🌨️'], SNOW: ['Schnee', '❄️'], BLIZZARD: ['Blizzard', '🌬️'],
        XMAS: ['Schneedecke', '⛄'], HALLOWEEN: ['Halloween', '🎃'], SANDSTORM: ['Sandsturm', '🏜️'] };
    const demoMeta = {
        zones: [
            { id: 'city', label: 'Los Santos' }, { id: 'desert', label: 'Sandy Shores & Harmony' },
            { id: 'north', label: 'Paleto & Norden' }, { id: 'chiliad', label: 'Mount Chiliad' },
            { id: 'country', label: 'Land & Küste' }, { id: 'ocean', label: 'Offenes Meer' },
        ],
        weatherTypes: Object.entries(W).map(([id, [label, icon]]) => ({ id, label, icon })),
        events: [['tornado', 'Tornado', '🌪️'], ['meteor', 'Meteorhagel', '☄️'], ['tsunami', 'Tsunami', '🌊'], ['hurricane', 'Hurrikan', '🌀'],
            ['quake', 'Erdbeben', '🫨'], ['sandstorm', 'Sandsturm', '🏜️'], ['storm', 'Sturm', '💨']].map(([id, label, icon]) => ({ id, label, icon })),
        coasts: [{ id: 'vespucci', label: 'Vespucci & Del Perro' }, { id: 'paleto', label: 'Paleto Bay' }],
        quake: { min: 4, max: 7.5 },
    };
    const now = Math.floor(Date.now() / 1000);
    const demoData = {
        state: {
            snow: false, cycle: true, autoEvents: true, blackout: false, windDir: 45,
            zones: { city: { weather: 'CLEAR', wind: 0.1, nextChange: now + 600 }, desert: { weather: 'SANDSTORM', wind: 0.85, locked: true },
                north: { weather: 'RAIN', wind: 0.3, nextChange: now + 900 }, chiliad: { weather: 'SNOW', wind: 0.4, nextChange: now + 300 },
                country: { weather: 'CLOUDS', wind: 0.2, nextChange: now + 1200 }, ocean: { weather: 'THUNDER', wind: 0.7, nextChange: now + 200 } },
        },
        time: { hour: 14, minute: 35, freeze: false },
        events: [{ id: 'tornado_1', icon: '🌪️', label: 'Tornado', remaining: 142 }, { id: 'quake_2', icon: '🫨', label: 'Erdbeben', info: 'Stärke 6.2', remaining: 18 }],
        me: { zone: 'city', zoneLabel: 'Los Santos', temp: 21, weather: 'CLEAR' },
        now,
    };
    document.body.style.background = 'linear-gradient(160deg,#3a5372,#141c28)';
    window.postMessage({ action: 'open', meta: demoMeta, data: demoData }, '*');
    window.postMessage({ action: 'effects', frost: 0.2, sand: 0 }, '*');
}
