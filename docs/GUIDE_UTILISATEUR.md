# mTHEATER : guide utilisateur

Version 1.0.1. macOS 14 ou plus récent, Apple Silicon. DESKTOP MAC TOOLKIT.

mTHEATER liste les prochaines sorties de films et de séries et lit leurs bandes-annonces, à partir des portails de votre langue. Les titres, noms et affiches des captures sont fictifs.

## Installation

1. Téléchargez `mTHEATER-<version>-macOS.zip` depuis la page [Releases](https://github.com/starbudweiser/mTHEATER/releases).
2. Décompressez-le et placez `mTHEATER.app` dans Applications.
3. Ouvrez l'appli. Elle prend la langue du système si c'est le français, l'anglais, l'italien ou l'espagnol, et s'affiche en thème sable clair.

Il faut une connexion Internet pour charger les portails.

## Parcourir les sorties

![La grille d'affiches](img/grille-fr.png)

La barre du haut contient la recherche, le filtre Tous, Films, Séries, le choix Calendrier ou Grille, la langue (FR, EN, IT, ES) et le bouton clair ou sombre. La colonne de gauche mène aux calendriers, à la liste « À surveiller », aux Personnes, aux Portails & Règles et aux Réglages.

Chaque carte de la grille indique la date, le nombre de bandes-annonces (▶) et le portail d'origine. La vue Calendrier range les titres par période (cette semaine, semaine prochaine, mois prochain, prochainement) et affiche la fiche à côté.

![La vue calendrier](img/calendrier-fr.png)

## Recherche et liste à surveiller

- La saisie filtre aussitôt la liste : titre, synopsis et noms de la distribution déjà chargés.
- Entrée cherche aussi en ligne (TVMaze pour les séries, TMDb si vous avez une clé).
- Après une recherche en ligne, ⌘R recharge la liste complète.
- Le bouton « À surveiller » d'une fiche ajoute le titre à votre liste, gardée sur votre Mac d'une langue à l'autre.

![La liste à surveiller](img/suivi-fr.png)

## Fiche et bandes-annonces

Dans la grille, un clic sur une affiche ouvre la fiche : synopsis, bandes-annonces, distribution, photos, dates de sortie par pays et lien vers la page du portail. Un synopsis traduit de l'anglais est signalé.

![La fiche d'un titre](img/fiche-fr.png)

Le lecteur s'ouvre dans la fenêtre. La colonne de droite permet de passer à une autre bande-annonce. Esc ferme le lecteur, puis la fiche. Quand la bande-annonce a une page web, un bouton l'ouvre sur le portail.

![Le lecteur, avec une image de démonstration](img/lecteur-fr.png)

## Personnes

Cliquez sur un nom de la distribution, ou ouvrez la rubrique Personnes, qui liste les distributions déjà chargées. Le contenu de la fiche dépend de la source. La filmographie demande une clé TMDb.

![La fiche d'une personne](img/personne-fr.png)

## Portails et langues

| Langue | Portails |
|---|---|
| Français | AlloCiné |
| Anglais | Rotten Tomatoes, TVMaze |
| Italien | ComingSoon.it, MYmovies.it |
| Espagnol | SensaCine |

TMDb s'ajoute à chaque langue si vous enregistrez une clé. Les affiches et les bandes-annonces viennent uniquement des portails de la langue choisie. La rubrique Portails & Règles montre quels portails ont répondu.

![L'état des portails](img/portails-fr.png)

## Réglages

![Les réglages](img/reglages-fr.png)

- Langue des contenus et de l'interface.
- Apparence : sable clair ou sombre.
- Mises à jour : recherche une fois par jour, vérification de la signature, installation quand rien n'est en lecture ni en chargement. La case d'installation automatique peut être décochée.
- Clé TMDb facultative (clé v3 ou jeton Bearer), gardée dans le Trousseau.

## Raccourcis

| Touche | Action |
|---|---|
| ⌘R | Actualiser |
| ⌘, | Réglages |
| Esc | Fermer la fiche personne, le lecteur, puis la fiche |
| ⌘W | Fermer la fenêtre (l'icône du Dock la rouvre) |
| ⌘Q | Quitter |

## Confidentialité et limites

L'appli n'a ni compte ni statistiques. Elle contacte les portails, GitHub pour les mises à jour et MyMemory (api.mymemory.translated.net), qui reçoit le texte anglais à traduire. La liste « À surveiller » et le cache des traductions restent dans `~/Library/Application Support/mTHEATER`.

Un portail qui change ses pages peut ne plus s'afficher jusqu'à une mise à jour. L'appli n'a aucun lien avec les portails. Ce produit utilise l'API TMDb sans être approuvé ni certifié par TMDb.

## Licence et soutien

Licence MIT, sans garantie. Vous pouvez [soutenir le projet](https://github.com/sponsors/starbudweiser).
