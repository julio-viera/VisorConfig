# Visor Config

[English](README.md) · [Español](README.es.md) · [Français](README.fr.md) · [Português](README.pt.md) · [Italiano](README.it.md)

[Versionen und Downloads](RELEASES.md)

<img src="docs/images/visor-config.svg" width="300" alt="Visor Config">

Visor Config ist eine einfache, plattformübergreifende Anwendung zum Anzeigen, Bearbeiten, Validieren und Vergleichen von Konfigurationsdateien in verschiedenen Formaten. Sie bietet Syntaxhervorhebung und den Export in mehrere Formate.

## Dateien und Tabs

- **Formate** — JSON, JSONC, YAML (`.yaml`, `.yml`), TOML, INI (`.ini`, `.cfg`), dotenv (`.env`, `.env.local`) und Java Properties (`.properties`).
- **Tabs** — Während die Datei geöffnet wird, erscheint im neuen Tab eine Ladeanzeige. Jeder Tab behält Format, Schema, Cursorposition, Auswahl und Scrollposition bei.
- **Vergleich** - Vergleichen Sie zwei Tabs nebeneinander. Unterschiede werden hervorgehoben und lassen sich einzeln anspringen.

Beim Beenden gilt **Verwerfen** nur für das angezeigte Dokument. **Alle Änderungen verwerfen** schließt die Anwendung und verwirft ungespeicherte Änderungen in allen Tabs.

## Große Dateien

Dateien bis 32 MiB werden vollständig geöffnet. Größere Dateien öffnen sich seitenweise im Lesemodus. Die Zeilennummerierung beginnt auf jeder Seite von vorn. Die Textsuche durchsucht die gesamte Datei. Bei Dateien bis 256 MiB können Sie mit **Bearbeitung und Ansichten aktivieren** das gesamte Dokument laden.

Im virtualisierten Editor können Sie mehrere Zeilen direkt bearbeiten. Überschreitet eine Zeile 65.536 UTF-16-Codeeinheiten, bearbeiten Sie einzelne Abschnitte über das Stiftsymbol.

## Ansichten und Bearbeitung

| Ansicht | Verwendung |
| --- | --- |
| Text | Bearbeiten Sie die Datei mit Syntaxhervorhebung und Zeilennummern. Formatieren oder minifizieren Sie das Dokument. |
| Baum | Klappen Sie Abschnitte auf, bearbeiten Sie Werte und kopieren Sie Werte oder Pfade. |
| Graph / Radialgraph | Erkunden Sie die Dokumentstruktur. Klappen Sie Zweige auf, verschieben Sie die Ansicht und ändern Sie den Zoom. |
| Tabelle | Lesen und bearbeiten Sie Zeilen einer Objektliste mit gleichen Feldern. |

![Baumansicht mit zwei Beispielprofilen](docs/images/tree.png)

Mit **Strg+F** (**⌘F** unter macOS) starten Sie die Suche. Die **Eingabetaste** springt zum nächsten Treffer und nach dem letzten wieder zum ersten. Aktivieren Sie in den Einstellungen **Minikarte anzeigen**, um per Klick oder Ziehen zu navigieren.

Durchsuchen Sie das aktive Dokument nach Text oder per JSONPath. Die Statusleiste zeigt Syntaxfehler an. Über die Schema-Option können Sie JSON-Dokumente anhand eines JSON-Schemas validieren. Zum Vergleichen öffnen Sie beide Dateien in getrennten Tabs und starten den JSON-Vergleich. Änderungen werden nebeneinander hervorgehoben.

## Export

- Konvertieren Sie Daten nach JSON, YAML, TOML, INI, dotenv oder Java Properties, sofern das Zielformat die Struktur unterstützt.
- Exportieren Sie Tabellendaten als CSV. Öffnen Sie beispielsweise eine Profilliste mit gleichen Feldern, wechseln Sie zur **Tabelle** und wählen Sie CSV im Exportmenü.
- Exportieren Sie den sichtbaren Graphen als PNG oder SVG. Klappen Sie vor dem Export die gewünschten Zweige auf.

![Tabellenansicht der Beispielprofile](docs/images/table.png)

![Graphansicht der Beispielprofile](docs/images/graph.png)

## Darstellung

Die Darstellung richtet sich nach dem Systemdesign und kann auch auf hell oder dunkel eingestellt werden. Farbschema, Schriftart und Schriftgröße sind wählbar.

![JSON-Editor im dunklen Modus mit der Farbpalette Amethyst](docs/images/editor-json.png)

![YAML-Editor im hellen Modus mit der Farbpalette Ozean](docs/images/editor-yaml.png)

![dotenv-Editor im dunklen Modus mit der Farbpalette Bernstein](docs/images/editor-env.png)

[GPL-3-Lizenz](LICENSE)
