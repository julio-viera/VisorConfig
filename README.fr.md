# Visor Config

[English](README.md) · [Español](README.es.md) · [Português](README.pt.md) · [Deutsch](README.de.md) · [Italiano](README.it.md)

[Versions et téléchargements](RELEASES.md)

<img src="docs/images/visor-config.svg" width="300" alt="Visor Config">

Visor Config est une application multiplateforme simple pour visualiser, modifier, valider et comparer des fichiers de configuration dans plusieurs formats. Elle propose la coloration syntaxique et l’exportation dans plusieurs formats.

## Fichiers et onglets

- **Formats** — JSON, JSONC, YAML (`.yaml`, `.yml`), TOML, INI (`.ini`, `.cfg`), dotenv (`.env`, `.env.local`) et Java Properties (`.properties`).
- **Onglets** — Un indicateur de chargement apparaît dans le nouvel onglet pendant l’ouverture du fichier. Chaque onglet conserve le format, le schéma, la position du curseur, la sélection et la position de défilement.
- **Comparaison** - Comparez deux onglets côte à côte, avec mise en évidence des différences et navigation entre elles.

À la fermeture de l’application, **Ignorer** ne concerne que le document indiqué. **Ignorer toutes les modifications** ferme l’application sans enregistrer les modifications en attente dans les onglets.

## Fichiers volumineux

Les fichiers de 32 Mio ou moins s’ouvrent en entier. Les fichiers plus volumineux s’ouvrent par pages en lecture seule. La numérotation des lignes recommence à chaque page et la recherche de texte couvre tout le fichier. Jusqu’à 256 Mio, choisissez **Activer la modification et les vues** pour charger le document entier.

L’éditeur virtualisé permet de modifier plusieurs lignes à la fois. Si une ligne dépasse 65 536 unités de code UTF-16, utilisez le crayon pour modifier le texte par fragments.

## Vues et modification

| Vue | Utilisation |
| --- | --- |
| Texte | Modifiez le fichier avec la coloration syntaxique et les numéros de ligne. Formatez ou minifiez le document. |
| Arbre | Dépliez les sections, modifiez les valeurs et copiez les valeurs ou les chemins. |
| Graphe / Radial | Explorez la structure du document. Dépliez les branches, déplacez-vous et zoomez. |
| Tableau | Consultez et modifiez les lignes d’une liste d’objets qui ont les mêmes champs. |

![Arbre de deux profils d’exemple](docs/images/tree.png)

Appuyez sur **Ctrl+F** (**⌘F** sous macOS) pour rechercher et sur **Entrée** pour passer au résultat suivant. Après le dernier, vous revenez au premier. Activez **Afficher la minicarte** dans les paramètres pour naviguer par clic ou glissement.

Effectuez une recherche dans le document actif par texte ou par JSONPath. La barre d’état affiche les erreurs de syntaxe. Pour les fichiers JSON, utilisez l’option de schéma pour valider le document avec un JSON Schema. Pour comparer deux versions, ouvrez les fichiers dans des onglets distincts et lancez la comparaison JSON. Les changements sont mis en évidence côte à côte.

## Exportation

- Convertissez les données en JSON, YAML, TOML, INI, dotenv ou Java Properties lorsque le format cible accepte leur structure.
- Exportez les données tabulaires en CSV. Par exemple, ouvrez une liste de profils qui ont les mêmes champs, passez à la vue **Tableau**, puis choisissez CSV dans le menu d’exportation.
- Exportez le graphe visible en PNG ou SVG. Dépliez les branches à inclure avant l’exportation.

![Tableau des profils d’exemple](docs/images/table.png)

![Graphe des profils d’exemple](docs/images/graph.png)

## Apparence

L’apparence suit le thème du système et peut aussi être réglée sur clair ou sombre. Vous pouvez choisir la palette de couleurs, la police et sa taille.

![Éditeur JSON en mode sombre avec la palette Améthyste](docs/images/editor-json.png)

![Éditeur YAML en mode clair avec la palette Océan](docs/images/editor-yaml.png)

![Éditeur dotenv en mode sombre avec la palette Ambre](docs/images/editor-env.png)

[Licence GPL 3](LICENSE)
