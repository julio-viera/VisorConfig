# Visor Config

[English](README.md) · [Español](README.es.md) · [Français](README.fr.md) · [Português](README.pt.md) · [Deutsch](README.de.md)

[Versioni e download](RELEASES.md)

<img src="docs/images/visor-config.svg" width="300" alt="Visor Config">

Visor Config è un’applicazione semplice e multipiattaforma per visualizzare, modificare, convalidare e confrontare file di configurazione in diversi formati. Offre evidenziazione della sintassi ed esportazione in più formati.

## File e schede

- **Formati** — JSON, JSONC, YAML (`.yaml`, `.yml`), TOML, INI (`.ini`, `.cfg`), dotenv (`.env`, `.env.local`) e Java Properties (`.properties`).
- **Schede** — Durante l’apertura del file, la nuova scheda mostra un indicatore di caricamento. Ogni scheda conserva il formato, lo schema, la posizione del cursore, la selezione e la posizione di scorrimento.
- **Confronto** - Confronta due schede affiancate, con le differenze evidenziate e comandi per passare dall’una all’altra.

Quando chiudi l’app, **Scarta** riguarda solo il documento indicato. **Scarta tutte le modifiche** chiude l’app senza salvare le modifiche in sospeso in tutte le schede.

## File di grandi dimensioni

I file fino a 32 MiB si aprono per intero. I file più grandi si aprono a pagine in sola lettura. La numerazione delle righe riparte a ogni pagina e la ricerca di testo copre l’intero file. Per i file fino a 256 MiB, scegli **Abilita modifica e viste** per caricare l’intero documento.

L’editor virtualizzato consente di modificare più righe alla volta. Se una riga supera 65.536 unità di codice UTF-16, usa la matita per modificare singole sezioni.

## Viste e modifica

| Vista | Uso |
| --- | --- |
| Testo | Modifica il file con evidenziazione della sintassi e numeri di riga. Formatta o minimizza il documento. |
| Albero | Espandi le sezioni, modifica i valori e copia valori o percorsi. |
| Grafo / Radiale | Esplora la struttura del documento. Espandi i rami, sposta la vista e regola lo zoom. |
| Tabella | Consulta e modifica le righe di un elenco di oggetti con gli stessi campi. |

![Vista ad albero con due profili di esempio](docs/images/tree.png)

Premi **Ctrl+F** (**⌘F** su macOS) per cercare e **Invio** per passare al risultato successivo. Dopo l’ultimo risultato torni al primo. Attiva **Mostra minimappa** nelle impostazioni per spostarti con un clic o trascinando.

Cerca nel documento attivo per testo o JSONPath. La barra di stato mostra gli errori di sintassi. Per JSON, usa l’opzione dello schema per convalidare il documento con un JSON Schema. Per confrontare due versioni, apri i file in schede separate e avvia il confronto JSON. Le modifiche sono evidenziate una accanto all’altra.

## Esportazione

- Converti i dati in JSON, YAML, TOML, INI, dotenv o Java Properties se il formato di destinazione supporta la struttura.
- Esporta i dati tabulari in CSV. Ad esempio, apri un elenco di profili con gli stessi campi, passa alla vista **Tabella** e scegli CSV nel menu di esportazione.
- Esporta il grafo visibile in PNG o SVG. Espandi i rami da includere prima dell’esportazione.

![Vista tabellare dei profili di esempio](docs/images/table.png)

![Grafo dei profili di esempio](docs/images/graph.png)

## Aspetto

L’aspetto segue il tema di sistema e può anche essere impostato su chiaro o scuro. Puoi scegliere la tavolozza dei colori, il carattere e la sua dimensione.

![Editor JSON in modalità scura con la palette Ametista](docs/images/editor-json.png)

![Editor YAML in modalità chiara con la palette Oceano](docs/images/editor-yaml.png)

![Editor dotenv in modalità scura con la palette Ambra](docs/images/editor-env.png)

[Licenza GPL 3](LICENSE)
