# mTHEATER

A macOS app that lists upcoming movies and TV series and plays their trailers, using the film portals of your language.

## About

mTHEATER is made by Starbudweiser & Claude Code (Anthropic). Part of the **DESKTOP MAC TOOLKIT**. MIT License, © 2026 Starbudweiser. Provided as is, without warranty. "About mTHEATER" is in the app menu.

mTHEATER reads public pages and services of AlloCiné, SensaCine, ComingSoon.it, MYmovies.it, Rotten Tomatoes, TVMaze and TMDb. It is not affiliated with any of them. This product uses the TMDb API but is not endorsed or certified by TMDb. Posters, trailers and texts belong to their owners, and a portal that changes its pages can stop appearing until the app is updated.

![The mTHEATER poster grid, shown here in the interactive demo with fictional films.](docs/screenshot.png)

## What it does

mTHEATER opens on a grid of upcoming releases. Click a poster to read the synopsis, watch the trailers in the app, see the cast and photos, and check release dates by country. The calendar view shows the same list next to the full sheet.

You choose the content language (French, English, Italian or Spanish). Posters and trailers only come from the portals of that language. When a synopsis or a biography is missing, the app translates the English text and marks it as translated.

## Features

- Movie and series calendars, in poster grid or calendar view.
- Search for a title or a person.
- Watchlist kept on your Mac, across languages.
- Built-in video player; Esc closes the player, then the sheet.
- Person pages with biography and credits.
- Optional TMDb API key, stored in the macOS Keychain, for more posters, release dates and people.
- Sand light theme and dark theme.
- Interface in French, English, Italian and Spanish. The first launch follows the system language (English otherwise).
- Automatic updates from this repository's releases (signature checked), with a manual check in Settings.

## Privacy

The app has no account and no analytics. It contacts the portals listed above, GitHub for updates, and MyMemory (api.mymemory.translated.net), which receives the English text to translate when a synopsis or biography is missing.

## Requirements

macOS 14 (Sonoma) or later, Apple Silicon.

## Installation

1. Download `mTHEATER-<version>-macOS.zip` from the [Releases](https://github.com/starbudweiser/mTHEATER/releases) page.
2. Unzip it and move `mTHEATER.app` to your Applications folder.
3. Open it.

The app is signed with a Developer ID and notarized by Apple.

## Build from source

```sh
swift build -c release
swift test
```

`build_app.sh` assembles and signs the app (`DEV=1 ./build_app.sh` builds the development edition, which keeps its own data). mTHEATER is written in Swift and SwiftUI with no external dependency.

## License

MIT, see [LICENSE](LICENSE).

## Support

mTHEATER is free. If you find it useful, you can [support the project](https://github.com/sponsors/starbudweiser).

---

# mTHEATER (français)

Application macOS qui liste les prochaines sorties de films et de séries et lit leurs bandes-annonces, à partir des portails de votre langue.

mTHEATER est réalisé par Starbudweiser & Claude Code (Anthropic) et fait partie du **DESKTOP MAC TOOLKIT**. Licence MIT, © 2026 Starbudweiser. Fourni en l'état, sans garantie. L'appli n'a aucun lien avec les portails qu'elle consulte. Ce produit utilise l'API TMDb sans être approuvé ni certifié par TMDb.

Vous choisissez la langue des contenus (français, anglais, italien ou espagnol). Les affiches et les bandes-annonces viennent uniquement des portails de cette langue. Si un synopsis ou une biographie manque, le texte anglais est traduit et signalé comme tel.

Fonctions : grille d'affiches ou calendrier, fiche avec bandes-annonces, distribution, photos et dates par pays, lecteur vidéo intégré, recherche, liste « À surveiller » conservée sur votre Mac, fiches des personnes, clé TMDb facultative gardée dans le Trousseau, thèmes sable et sombre, mise à jour automatique.

Confidentialité : ni compte ni statistiques. L'appli contacte les portails, GitHub pour les mises à jour et MyMemory, qui reçoit le texte anglais à traduire.

Configuration requise : macOS 14 ou plus récent, Apple Silicon. Installation : téléchargez le zip depuis la page [Releases](https://github.com/starbudweiser/mTHEATER/releases), puis déplacez `mTHEATER.app` dans Applications. L'application est signée et notarisée.

## Soutenir

mTHEATER est gratuit. S'il vous est utile, vous pouvez [soutenir le projet](https://github.com/sponsors/starbudweiser).
