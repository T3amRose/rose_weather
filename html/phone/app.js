'use strict';
const $ = id => document.getElementById(id);
const text = (id,value) => { $(id).textContent = value; };
let pending = false;
let lastSuccess = 0;
const RESOURCE = (location.hostname || '').replace(/^cfx-nui-/, '') || 'rose_weather';
async function request(action) {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 6000);
    try {
        // Immer bei der EIGENEN Ressource fragen (Seite liegt auf cfx-nui-<ressource>).
        // Im Handy: lb-phone -> leitet in client/apps/default/weather.lua an rose_weather weiter.
        // Als eigene App (Weg A): rose_weather direkt.
        const response = await fetch(`https://${RESOURCE}/WeatherDE`, {
            method:'POST', headers:{'Content-Type':'application/json'},
            body:JSON.stringify({action}), signal:controller.signal
        });
        if (!response.ok) throw new Error('Verbindung fehlgeschlagen.');
        const data = await response.json();
        if (!data || data.error) throw new Error(data?.error || 'Keine Wetterdaten.');
        return data;
    } finally { clearTimeout(timeout); }
}
function render(d) {
    if (typeof d.label !== 'string' || typeof d.source !== 'string') throw new Error('Ungültige Wetterdaten.');
    document.body.dataset.weather = d.theme;
    document.body.dataset.night = String(d.night);
    document.body.dataset.stale = 'false';
    text('city', d.city); text('clock',d.time); text('status','Wetter an deinem Standort');
    text('temperature',Number.isFinite(d.temperature)?d.temperature:'—');
    text('feels',Number.isFinite(d.feelsLike)?`${d.feelsLike} °C`:'— °C');
    text('condition',d.label); text('wind',d.windKmh); text('direction',`Aus ${d.windDirection}`);
    text('rain',d.rain); text('clothing',d.clothing);
    $('warning').hidden = !d.warning; text('warning',d.warning || '');
    renderForecast(d.forecast, d.transition);
    text('updated',`Aktualisiert um ${d.time}`);
}
function weatherSymbol(icon, label) {
    const value = `${icon || ''} ${label || ''}`.toLowerCase();
    if (/thunder|storm|gewitter|bolt/.test(value)) return 'ϟ';
    if (/snow|schnee|blizzard/.test(value)) return '❄';
    if (/rain|regen|drizzle/.test(value)) return '☂';
    if (/fog|nebel|smog/.test(value)) return '≋';
    if (/sun|sonn|clear|klar/.test(value)) return '☀';
    return '☁';
}
function renderForecast(forecast, transition) {
    const list = $('forecast-list');
    list.replaceChildren();
    text('outlook',transition ? `Demnächst: ${transition}` : 'Demnächst');
    if (!forecast?.available) {
        text('outlook-detail',transition ? 'Die Wetterlage ändert sich gerade.' : forecast?.pending ? 'Die Vorhersage wird aktualisiert …' : 'Vorhersage momentan nicht verfügbar.');
        text('forecast-status','');
        return;
    }
    const entries = Array.isArray(forecast.entries) ? forecast.entries : [];
    text('outlook-detail',forecast.frozen ? 'Vorerst gleichbleibende Wetterlage.'
        : entries.length ? 'Die nächsten Wetterwechsel im Überblick.' : 'Noch keine weiteren Wetterwechsel bekannt.');
    text('forecast-status',forecast.time ? `Stand ${forecast.time}` : 'Zuletzt abgerufene Vorhersage');
    for (const entry of entries) {
        const row = document.createElement('li');
        row.className = 'forecast-row';
        const icon = document.createElement('span');
        icon.className = 'forecast-icon'; icon.setAttribute('aria-hidden','true');
        icon.textContent = weatherSymbol(entry.icon, entry.label);
        const label = document.createElement('span');
        label.className = 'forecast-label'; label.textContent = entry.label;
        const time = document.createElement('span');
        time.className = 'forecast-when';
        const minutes = Math.max(0, Math.floor(entry.minutes));
        time.textContent = minutes < 1 ? 'In Kürze' : minutes < 60 ? `In ca. ${minutes} Min.`
            : `In ca. ${Math.floor(minutes/60)} Std.${minutes%60 ? ` ${minutes%60} Min.` : ''}`;
        row.append(icon,label,time); list.append(row);
    }
}
async function refresh() {
    if(pending || document.hidden) return;
    pending = true;
    try { render(await request('getData')); lastSuccess=Date.now(); }
    catch(error) {
        document.body.dataset.stale='true';
        text('status','Verbindung wird wiederhergestellt …');
        text('updated',(lastSuccess ? 'Letzte Wetterdaten · Aktualisierung ausstehend' : 'Wetterdaten momentan nicht verfügbar')
            + ` (${RESOURCE}: ${error?.name === 'AbortError' ? 'keine Antwort' : (error?.message || 'Fehler')})`);
        renderForecast(null, null);
    } finally {pending=false;}
}
document.addEventListener('visibilitychange',()=>{if(!document.hidden)refresh();});
refresh(); setInterval(refresh,5000);
