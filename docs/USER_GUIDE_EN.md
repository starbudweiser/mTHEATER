# mTHEATER user guide

Version 1.0.1. macOS 14 or later, Apple Silicon. DESKTOP MAC TOOLKIT.

mTHEATER lists upcoming movies and TV series and plays their trailers, using the film portals of your language. Titles, names and posters in the screenshots are made up.

## Installation

1. Download `mTHEATER-<version>-macOS.zip` from the [Releases](https://github.com/starbudweiser/mTHEATER/releases) page.
2. Unzip it and move `mTHEATER.app` to your Applications folder.
3. Open the app. It takes the system language if it is French, English, Italian or Spanish, and starts in the light sand theme.

You need an internet connection to load the portals.

## Browsing releases

![The poster grid](img/grille-en.png)

The top bar holds the search field, the All, Movies, Series filter, the Calendar or Grid choice, the language (FR, EN, IT, ES) and the light or dark button. The left column leads to the calendars, the Watchlist, People, Portals & Rules and Settings.

Each card in the grid shows the date, the number of trailers (▶) and the source portal. The calendar view groups titles by period (this week, next week, next month, coming soon) and shows the sheet next to the list.

![The calendar view](img/calendrier-en.png)

## Search and watchlist

- Typing filters the list at once: title, synopsis and the cast names already loaded.
- Return also searches online (TVMaze for series, TMDb if you have a key).
- After an online search, ⌘R reloads the full list.
- The Watchlist button on a sheet adds the title to your list, which stays on your Mac across languages.

![The watchlist](img/suivi-en.png)

## Sheet and trailers

In the grid, clicking a poster opens its sheet: synopsis, trailers, cast, photos, release dates by country and a link to the portal page. In French, Italian and Spanish, a synopsis translated from English is marked.

![A title's sheet](img/fiche-en.png)

The player opens inside the window. Use the right column to switch trailers. Esc closes the player, then the sheet. When a trailer has a web page, a button opens it on the portal.

![The player, with a demo picture](img/lecteur-en.png)

## People

Click a cast name, or open the People section, which lists the casts already loaded. What a person page contains depends on the source. The credits list needs a TMDb key.

![A person page](img/personne-en.png)

## Portals and languages

| Language | Portals |
|---|---|
| French | AlloCiné |
| English | Rotten Tomatoes, TVMaze |
| Italian | ComingSoon.it, MYmovies.it |
| Spanish | SensaCine |

TMDb is added to every language if you save a key. Posters and trailers only come from the portals of the chosen language. The Portals & Rules section shows which portals answered.

![Portal status](img/portails-en.png)

## Settings

![The settings](img/reglages-en.png)

- Language of content and interface.
- Appearance: light sand or dark.
- Updates: checked once a day, signature verified, installed when nothing is playing or loading. You can untick automatic installation.
- Optional TMDb key (v3 key or Bearer token), stored in the Keychain.

## Shortcuts

| Key | Action |
|---|---|
| ⌘R | Refresh |
| ⌘, | Settings |
| Esc | Close the person page, the player, then the sheet |
| ⌘W | Close the window (the Dock icon reopens it) |
| ⌘Q | Quit |

## Privacy and limits

The app has no account and no analytics. It contacts the portals, GitHub for updates and MyMemory (api.mymemory.translated.net), which receives the English text to translate. The watchlist and the translation cache stay in `~/Library/Application Support/mTHEATER`.

A portal that changes its pages can stop appearing until the app is updated. The app is not affiliated with the portals. This product uses the TMDb API but is not endorsed or certified by TMDb.

## License and support

MIT license, no warranty. You can [support the project](https://github.com/sponsors/starbudweiser).
