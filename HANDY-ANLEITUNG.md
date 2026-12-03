# Wetter-App „WETTER DE“ in lb-phone einbinden

Die Wetter-App zeigt Ort, Temperatur, gefühlte Temperatur, Wind, Niederschlag,
Kleidungstipp, Unwetterwarnungen und die Vorhersage aus **rose_weather**.

**So kommt die App an ihre Daten:** Die Seite fragt immer bei der Ressource, in der sie
liegt (`https://<ressource>/WeatherDE`). Eine Seite im Handy kann eine *andere*
Ressource nicht zuverlässig direkt abfragen – deshalb:

- liegt die Seite in **lb-phone** (Weg B) → `lb-phone` braucht den Callback `WeatherDE`
  (Schritt B5), der die Daten bei `rose_weather` holt;
- liegt sie in **rose_weather** (Weg A) → antwortet `rose_weather/client/phone.lua` selbst.

Es gibt zwei Wege. **Weg A** ist der einfachste und funktioniert mit jeder
lb-phone-Version. **Weg B** ersetzt die eingebaute Wetter-App des Handys (so ist es auf
diesem Server eingebaut).

---

## Voraussetzungen

- Die Ressource heißt genau **`rose_weather`** und läuft (`ensure rose_weather`).
  Heißt sie anders, in `app.js` die Adresse `https://rose_weather/WeatherDE` anpassen.
- lb-phone ist installiert.
- `rose_weather` liefert die App-Dateien schon mit: `rose_weather/html/phone/`
  (`index.html`, `app.css`, `app.js`, `icon.svg`).

---

## Weg A – Eigene App „Wetter DE“ (keine Handy-Dateien ändern)

1. In `rose_weather/config.lua` bei `Config.Phone` einstellen:
   ```lua
   Config.Phone = {
       enabled = true,
       ...
   }
   ```
2. In der Serverkonsole:
   ```
   restart rose_weather
   ```
3. Fertig. Im Handy erscheint die App **„Wetter DE“**, bei allen vorinstalliert.
   (`defaultApp = false` → sie muss im App Store geladen werden.)

Die eingebaute Wetter-App von lb-phone bleibt dabei unverändert. Wer dort auch
echte Werte will, nimmt die `weather.lua` von diesem Server (siehe Ende von **B5**,
„Für Weg A“).

---

## Weg B – Eingebaute Wetter-App des Handys ersetzen

Danach zeigt die normale Wetter-App des Handys direkt die „WETTER DE“-Oberfläche.
Es gibt dann **nur eine** Wetter-App.

> Vor dem Start: **Backup** vom ganzen `lb-phone`-Ordner machen.

### B1 – Oberfläche ins Handy kopieren

Den Ordner anlegen `lb-phone/ui/dist/gg-weather/` und hineinkopieren:

| von | nach |
|---|---|
| `rose_weather/html/phone/index.html` | `lb-phone/ui/dist/gg-weather/index.html` |
| `rose_weather/html/phone/app.css` | `lb-phone/ui/dist/gg-weather/app.css` |
| `rose_weather/html/phone/app.js` | `lb-phone/ui/dist/gg-weather/app.js` |

(Die `fxmanifest.lua` von lb-phone enthält schon `"ui/dist/**/*"`, die Dateien werden
also automatisch mitgeladen.)

### B2 – Die Wetter-Datei des Handys finden

Im Ordner `lb-phone/ui/dist/assets/` gibt es eine Datei **`Weather-XXXXXXXX.js`**
(die Buchstaben hinter `Weather-` sind je nach Version anders).
Nicht die `.css`-Datei nehmen.

Bekannte Namen:

| lb-phone | Datei |
|---|---|
| 2.8.0 (dieser Server) | `Weather-B9w7btmS.js` |
| 2.9.0 (EdgeLife V2) | `Weather-B-SDyqZj.js` |

**Kopie davon anlegen** und `.original` anhängen, z. B. `Weather-B9w7btmS.js.original`.
Den Dateinamen **nicht ändern** – andere Dateien des Handys laden ihn genau so.

### B3 – Zwei Angaben aus der Originaldatei ablesen

Die Originaldatei mit einem Editor öffnen (sie ist eine einzige lange Zeile).

1. **Ganz am Anfang** steht ein Import wie
   ```js
   import{a as e,i as t,r as n,t as r,u as i}from"./number-Yk974Sfq.js";
   ```
   → **Chunk** = der Dateiname in Anführungszeichen, hier `./number-Yk974Sfq.js`.

2. Mit Strg+F nach `=t();function` bzw. allgemein nach einer Stelle wie
   **`b=t();function`** suchen (Variable `=` Buchstabe `();function`).
   Der Buchstabe vor `()` ist der lokale Name, hier `t`.
   Dann im Import aus Punkt 1 nachsehen, welcher Export **`as t`** heißt:
   `i as t` → **Export** = `i`.

Auf diesem Server (2.8.0) und im 2.9.0-Handy ist es: Chunk `./number-Yk974Sfq.js`, Export `i`.

### B4 – Wetter-Datei ersetzen

Den **gesamten Inhalt** von `Weather-XXXXXXXX.js` durch das hier ersetzen
(Chunk und Export aus B3 eintragen):

```js
// rose_weather: Die eingebaute Wetter-App zeigt ui/dist/gg-weather ("WETTER DE").
import { i as jsxRuntime } from './number-Yk974Sfq.js';   // <- Export und Chunk aus B3
const { jsx } = jsxRuntime();
export default function Weather() {
    return jsx('iframe', {
        title: 'Wetter',
        src: 'https://cfx-nui-lb-phone/ui/dist/gg-weather/index.html?v=1.3.0',
        style: { width: '100%', height: '100%', border: 0, display: 'block', background: '#0b1729' }
    });
}
```

Heißt die Handy-Ressource nicht `lb-phone`, in `src` den Teil `cfx-nui-lb-phone`
entsprechend ändern (`cfx-nui-<Ressourcenname>`).

### B5 – (PFLICHT) Weiterleitung im Handy einbauen

Ohne diesen Schritt zeigt die App dauerhaft „Verbindung wird wiederhergestellt …“.

Datei: `lb-phone/client/apps/default/weather.lua` (ist in lb-phone bewusst
unverschlüsselt). Vorher als `weather.lua.original` sichern.

Den kompletten Inhalt durch diese kurze Fassung ersetzen:

```lua
-- Wetter-Seite (ui/dist/gg-weather) fragt https://lb-phone/WeatherDE -> Weiterleitung an rose_weather
RegisterNUICallback('WeatherDE', function(request, cb)
    if GetResourceState('rose_weather') ~= 'started' then
        cb({ error = 'rose_weather ist nicht gestartet.' }); return
    end
    local ok, result = pcall(function() return exports.rose_weather:GetWeatherData() end)
    cb(ok and result or { error = 'Wetterdaten momentan nicht verfügbar.' })
end)

-- LBs eigene Wetter-Anfrage (wird mit Weg B kaum noch gebraucht)
RegisterNUICallback('Weather', function(request, cb)
    if request.action ~= 'getData' then cb({ error = 'Unbekannte Aktion.' }); return end
    if GetResourceState('rose_weather') ~= 'started' then
        cb({ error = 'rose_weather ist nicht gestartet.' }); return
    end
    local ok, result = pcall(function() return exports.rose_weather:GetWeatherData() end)
    cb(ok and result or { error = 'Wetterdaten momentan nicht verfügbar.' })
end)
```

Für **Weg A** (alte LB-Oberfläche bleibt) die Fassung von diesem Server nehmen:
`lb-phone/client/apps/default/weather.lua` – sie wandelt die Daten in das
LB-Format (Fahrenheit, Hintergründe, Icons) um und fällt auf LBs Zufallswetter
zurück, wenn rose_weather nicht läuft.

### B6 – Doppelte App vermeiden

In `rose_weather/config.lua` muss `Config.Phone.enabled = false` stehen
(sonst gibt es zusätzlich „Wetter DE“).

### B7 – Neu starten

```
restart rose_weather
restart lb-phone
```

Spieler sollten danach das Handy einmal schließen und wieder öffnen
(oder neu verbinden).

---

## Prüfen

- Handy öffnen → Wetter: Oben steht der eigene Bereich (z. B. „Los Santos“),
  die Temperatur in °C passt zum Wetter-HUD unten rechts.
- In der App steht **„Verbindung wird wiederhergestellt …“**: Ganz unten in der App
  steht in Klammern der Grund, z. B. `(lb-phone: keine Antwort)`.
  - `keine Antwort` / `Verbindung fehlgeschlagen` → Schritt **B5** fehlt oder
    `lb-phone` wurde danach nicht neu gestartet.
  - `rose_weather ist nicht gestartet` → `ensure rose_weather` in der server.cfg prüfen.
  - `Wetterdaten momentan nicht verfügbar` → F8-Konsole ansehen, dort steht der Fehler
    aus rose_weather.
- Die App bleibt **leer/weiß**: In B3 Chunk oder Export falsch abgelesen.
  F8-Konsole ansehen; im Zweifel `.original` zurückspielen und B3 wiederholen.
- Alte Oberfläche wird noch angezeigt: Cache. In B4 die Zahl hinter `?v=`
  erhöhen und `lb-phone` neu starten.

## Rückbau

1. `Weather-XXXXXXXX.js.original` zurück auf `Weather-XXXXXXXX.js` kopieren.
2. `weather.lua.original` zurück auf `weather.lua` kopieren.
3. Ordner `lb-phone/ui/dist/gg-weather/` löschen.
4. `restart lb-phone`

## Wichtig bei lb-phone-Updates

Ein Update von lb-phone überschreibt `ui/dist` und meist auch `weather.lua`.
Danach Weg B ab **B1** wiederholen – die Dateinamen in B2/B3 können sich ändern.
Weg A ist davon nicht betroffen.
