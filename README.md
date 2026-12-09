# Lunas grosses Abenteuer

Kleines Rundenspiel für Godot 4. Luna soll eigentlich schlafen, krabbelt aber nachts aus dem Gitterbett und durchs Haus, bis sie im Wohnzimmer bei Mama und Papa auf dem Spielteppich ankommt. Unterwegs warten verschlossene Türen, Windeln, ein Treppengitter, ein leerer Bauch und Eltern, die sie zurück ins Bett bringen wollen.

> **Dieses Projekt ist vibe-codet.** Der gesamte Code wurde von der KI Claudet (Anthropic) geschrieben. M0nkeynaut hat die Anforderungen formuliert, die Ergebnisse ausprobiert und über die nächsten Schritte entschieden.

## Herunterladen für Windows

[Luna.exe herunterladen](https://github.com/M0nkeynaut/luna-abenteuer/releases/latest/download/Luna.exe) (etwa 104 MB, Windows 10 oder 11, 64 Bit). Die Datei enthält das ganze Spiel, eine Installation ist nicht nötig. Doppelklick startet es.

Weil die Datei nicht signiert ist, warnen Browser und Windows beim ersten Mal. Im Browser "Behalten" wählen, bei "Der Computer wurde durch Windows geschützt" auf "Weitere Informationen" und dann "Trotzdem ausführen" klicken.

## Im Browser spielen (Tablet, Handy, PC)

[m0nkeynaut.github.io/luna-abenteuer](https://m0nkeynaut.github.io/luna-abenteuer/) öffnen, am besten im Querformat. Das erste Laden dauert einen Moment (rund 40 MB), danach läuft das Spiel auch ohne Internet.

Mit dem Finger: Neben Luna tippen krabbelt ein Feld in diese Richtung. Bleibt der Finger liegen, krabbelt Luna weiter, bis sie dort ankommt. Auf Luna tippen heisst warten. Oben gibt es die Knöpfe "Neu" (Level neu starten) und "Menü".

Als App auf dem Startbildschirm: Auf dem iPad im Safari über "Teilen" und "Zum Home-Bildschirm", auf Android im Chrome über das Menü und "Zum Startbildschirm hinzufügen" oder "App installieren".

## Spielen mit Godot

Godot 4.7 installieren (auf CachyOS oder Arch mit `sudo pacman -S godot`) und im Projektordner starten:

```bash
godot --path .
```

Alternativ den Ordner im Godot-Editor öffnen und F5 drücken.

| Taste | Wirkung |
| --- | --- |
| Pfeiltasten, WASD oder Ziffernblock | krabbeln |
| Leertaste | eine Runde still warten |
| R | Level neu starten |
| Esc | zurück zum Titelbild |
| 1 bis 4 im Titelbild | direkt in ein Level springen |

Maus oder Finger gehen auch: Ein Klick neben Luna krabbelt in diese Richtung, ein Klick auf Luna wartet eine Runde.

## Windows-Version

Für den Export braucht Godot die Export-Vorlagen derselben Version (`Godot_v4.7.2-stable_export_templates.tpz` von der Godot-Releaseseite, entpackt nach `~/.local/share/godot/export_templates/4.7.2.stable/`). Dann:

```bash
mkdir -p build && godot --headless --path . --export-release "Windows Desktop" build/Luna.exe
```

Heraus kommt eine einzelne `Luna.exe` mit eingebettetem Spiel. Weil die Datei nicht signiert ist, warnt Windows beim ersten Start. Über "Weitere Informationen" und "Trotzdem ausführen" startet das Spiel.

## Browser-Version

Mit denselben Export-Vorlagen:

```bash
mkdir -p build/web && godot --headless --path . --export-release "Web" build/web/index.html
```

Die Web-Version läuft ohne Threads und braucht deshalb keine besonderen Server-Header. Sie ist als Progressive Web App eingerichtet (Startbildschirm, offline). Veröffentlicht wird der Inhalt von `build/web` im Branch `gh-pages`, den GitHub Pages ausliefert.

## Regeln

Jeder Zug von Luna ist eine Runde. Danach ziehen die Windeln, dann Mama und Papa. Krabbelt Luna gegen etwas, schiebt sie es (Hocker), strampelt es weg (Windeln) oder rüttelt daran (Treppengitter).

Türklinken hängen zu hoch. Schiebt Luna einen Hocker gegen die Tür, klettert sie hinauf und öffnet sie, danach kippt der Hocker um. Das Treppengitter geht nach dreimaligem Rütteln auf. Das Rütteln hören Mama und Papa und drehen sich in Lunas Richtung.

Der Bauch wird jede Runde etwas leerer, Treppenstufen kosten doppelt. Ein Fläschchen füllt ihn wieder auf. Ist er leer, weint Luna und verliert alle drei Runden ein Herz. Eine Windel kostet bei Kontakt ein Herz, ein Schnuller gibt eines zurück (höchstens fünf). Ohne Herzen schläft Luna ein, und das Level beginnt von vorn.

Mama und Papa laufen hin und her. Der gelbe Schein zeigt, wohin sie schauen. Wände, Türen und Möbel verdecken die Sicht. Steht Luna im Schein oder direkt neben ihnen, geht es zurück ins Bett und das Level beginnt neu.

Die Rassel im Bad verdoppelt Lunas Strampeln und bleibt für die folgenden Levels erhalten.

| Level | Raum | Was neu ist |
| --- | --- | --- |
| 1 | Das Kinderzimmer | Hocker und Tür, Fläschchen, erste Windel |
| 2 | Der lange Flur | Mama mit Sichtkegel, Rassel im Bad, Stinkewindel |
| 3 | Die grosse Treppe | Treppengitter, Treppenstufen, Papa im unteren Gang |
| 4 | Das Wohnzimmer | Windelkönig mit drei Leben, Kuschelplatz zwischen Mama und Papa |

Die Karten stehen als Text in `scripts/levels.gd` (20 × 12 Zeichen, die Legende steht oben in der Datei). Dort lassen sich auch eigene Levels ergänzen.

## Aufbau

`scripts/main.gd` enthält Spiellogik, Eingabe und das Zeichnen der Karte, `scripts/art.gd` die Figuren und Gegenstände. Bilddateien gibt es keine, alles wird mit den Zeichenfunktionen von Godot gemalt.

## Tests

```bash
godot --headless --path . -s tests/test_game.gd
```

Das Skript spielt Teile der Levels ohne Fenster durch (Hocker und Tür, Gitter und Treppe, Sichtkegel, Hunger, Windelkönig, Ziel) und meldet jede Abweichung.

Für Bildschirmfotos gibt es einen Entwicklermodus:

```bash
godot --path . -- --state=play --level=2 --keys=RRRU --shot=bild.png
```

`--state` ist `title`, `intro`, `play` oder `win`. `--keys` ist eine Zugfolge aus U, D, L, R und `.` (warten).

## Mitwirkende

- [M0nkeynaut](https://github.com/M0nkeynaut)
- Claudet (Anthropic, [claude.ai](https://claude.ai))
