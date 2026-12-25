"""mTHEATER, document « Guide d'utilisation » (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide d'utilisation", "User guide"), "cover-guide.jpg")
d.cover(("Installer l'appli, parcourir les sorties, regarder les bandes-annonces et régler langue, thème et clé TMDb.",
         "Install the app, browse releases, watch trailers and set the language, theme and TMDb key."))
d.toc(art="toc-guide.jpg")

# 1
B = ("Parcourir", "Browse")
d.opener("1", ("Parcourir les sorties", "Browse releases"),
         ("Installation, grille d'affiches, calendrier, recherche et liste à surveiller.",
          "Installation, poster grid, calendar, search and watchlist."), "browse.jpg", B)

d.add(title(("Démarrer", "Start"), ("Installation", "Installation")) +
      steps([("Téléchargez <code>mTHEATER-&lt;version&gt;-macOS.zip</code> depuis la page Releases du dépôt GitHub.", "Download <code>mTHEATER-&lt;version&gt;-macOS.zip</code> from the Releases page of the GitHub repository."),
             ("Décompressez-le et placez <code>mTHEATER.app</code> dans Applications.", "Unzip it and move <code>mTHEATER.app</code> to Applications."),
             ("Ouvrez l'appli. Elle prend la langue du système si c'est le français, l'anglais, l'italien ou l'espagnol, et s'affiche en thème sable clair.", "Open the app. It takes the system language if it is French, English, Italian or Spanish, and starts in the light sand theme.")]) +
      note(("Il faut macOS 14 ou plus récent sur un Mac Apple Silicon, et une connexion Internet pour charger les portails.",
            "You need macOS 14 or later on an Apple Silicon Mac, and an internet connection to load the portals.")), B)

d.add(title(("Fenêtre", "Window"), ("La grille d'affiches", "The poster grid")) +
      shot_marked("grille", [(38, 9), (36, 33), (74, 9), (89, 9), (14.5, 33)],
            [("Recherche et filtre Tous, Films, Séries.", "Search and the All, Movies, Series filter."),
             ("Une carte par titre : date, nombre de bandes-annonces (▶) et portail d'origine.", "One card per title: date, number of trailers (▶) and source portal."),
             ("Calendrier ou Grille.", "Calendar or Grid."),
             ("Langue des contenus et de l'interface. Le bouton voisin passe du clair au sombre.", "Language of content and interface. The next button switches between light and dark."),
             ("Rubriques : calendriers, À surveiller, Personnes, Portails et Règles, Réglages.", "Sections: calendars, Watchlist, People, Portals & Rules, Settings.")]), B)

d.add(title(("Calendrier", "Calendar"), ("La vue calendrier", "The calendar view")) +
      shot("calendrier", ("La liste à gauche, la fiche complète à droite.", "The list on the left, the full sheet on the right.")) +
      text("Les titres sont rangés par période : cette semaine, semaine prochaine, mois prochain, prochainement.",
           "Titles are grouped by period: this week, next week, next month, coming soon."), B)

d.add(title(("Recherche", "Search"), ("Trouver et garder", "Find and keep")) +
      bullets([("Ce que vous tapez filtre aussitôt la liste : titre, synopsis et noms de la distribution déjà chargés.", "What you type filters the list at once: title, synopsis and the cast names already loaded."),
               ("<kbd>Entrée</kbd> cherche aussi en ligne (TVMaze pour les séries, TMDb si vous avez une clé).", "<kbd>Return</kbd> also searches online (TVMaze for series, TMDb if you have a key)."),
               ("Après une recherche en ligne, <kbd>⌘R</kbd> recharge la liste complète.", "After an online search, <kbd>⌘R</kbd> reloads the full list."),
               ("Le bouton « À surveiller » d'une fiche ajoute le titre à votre liste, gardée sur votre Mac d'une langue à l'autre.", "The “Watchlist” button on a sheet adds the title to your list, which stays on your Mac across languages.")]) +
      shot("suivi", ("La rubrique « À surveiller ».", "The Watchlist section."), width="88%"), B)

# 2
R = ("Regarder", "Watch")
d.opener("2", ("Fiches et bandes-annonces", "Sheets and trailers"),
         ("La fiche d'un titre, le lecteur intégré et les fiches des personnes.",
          "A title's sheet, the built-in player and person pages."), "play.jpg", R, right=True)

d.add(title(("Fiche", "Sheet"), ("La fiche d'un titre", "A title's sheet")) +
      shot("fiche", ("Dans la grille, un clic sur une affiche fait glisser la fiche depuis la droite.", "In the grid, clicking a poster slides the sheet in from the right.")) +
      text("La fiche réunit le synopsis, les bandes-annonces, la distribution, les photos, les dates par pays et un lien vers la page du portail. Un synopsis traduit de l'anglais porte la mention « Traduit ».",
           "The sheet holds the synopsis, trailers, cast, photos, release dates by country and a link to the portal page. In French, Italian and Spanish, a synopsis translated from English is marked as translated."), R)

d.add(title(("Lecteur", "Player"), ("Regarder une bande-annonce", "Watch a trailer")) +
      shot("lecteur", ("Le lecteur intégré (image de démonstration).", "The built-in player (demo picture).")) +
      text("Choisissez une autre bande-annonce dans la colonne de droite. « Ouvrir sur le portail » apparaît quand elle a une page web. <kbd>Esc</kbd> ferme le lecteur, puis la fiche.",
           "Pick another trailer in the right column. “Open on portal” appears when the trailer has a web page. <kbd>Esc</kbd> closes the player, then the sheet."), R)

d.add(title(("Personnes", "People"), ("Biographie et filmographie", "Biography and credits")) +
      shot("personne", ("Un clic sur un nom de la distribution ouvre sa fiche.", "Clicking a cast name opens that person's page.")) +
      text("La rubrique Personnes liste les distributions déjà chargées. Ce que la fiche contient dépend de la source ; la filmographie demande une clé TMDb.",
           "The People section lists the casts already loaded. What a page contains depends on the source; the credits list needs a TMDb key."), R)

# 3
C = ("Réglages", "Settings")
d.opener("3", ("Langues, portails, réglages", "Languages, portals, settings"),
         ("D'où viennent les données et ce que vous pouvez régler.", "Where the data comes from and what you can change."), "settings.jpg", C)

d.add(title(("Portails", "Portals"), ("Une langue, ses portails", "One language, its portals")) +
      table((["Langue", "Portails"], ["Language", "Portals"]),
            [(["Français", "AlloCiné"], ["French", "AlloCiné"]),
             (["Anglais", "Rotten Tomatoes, TVMaze"], ["English", "Rotten Tomatoes, TVMaze"]),
             (["Italien", "ComingSoon.it, MYmovies.it"], ["Italian", "ComingSoon.it, MYmovies.it"]),
             (["Espagnol", "SensaCine"], ["Spanish", "SensaCine"])]) +
      text("TMDb s'ajoute à chaque langue si vous enregistrez une clé. La rubrique « Portails & Règles » montre quels portails ont répondu et permet d'actualiser.",
           "TMDb is added to every language if you save a key. The Portals & Rules section shows which portals answered and lets you refresh.") +
      shot("portails", ("L'état des portails.", "Portal status."), width="80%"), C)

d.add(title(("Réglages", "Settings"), ("Les réglages", "The settings")) +
      shot("reglages", ("Langue, apparence, traduction, mises à jour et clé TMDb.", "Language, appearance, translation, updates and TMDb key."), width="90%") +
      text("La clé TMDb (clé v3 ou jeton Bearer, à créer sur votre compte TMDb) est facultative. Collez-la puis cliquez « Enregistrer » : elle est gardée dans le Trousseau.",
           "The TMDb key (v3 key or Bearer token, created in your TMDb account) is optional. Paste it and click Save: it is stored in the Keychain."), C)

d.add(title(("Confort", "Handy"), ("Raccourcis, mises à jour, données", "Shortcuts, updates, data")) +
      table((["Touche", "Action"], ["Key", "Action"]),
            [(["⌘R", "Actualiser"], ["⌘R", "Refresh"]), (["⌘,", "Réglages"], ["⌘,", "Settings"]),
             (["Esc", "Fermer la fiche personne, le lecteur, puis la fiche"], ["Esc", "Close the person page, the player, then the sheet"]),
             (["⌘W", "Fermer la fenêtre (un clic sur l'icône du Dock la rouvre)"], ["⌘W", "Close the window (click the Dock icon to reopen)"]),
             (["⌘Q", "Quitter"], ["⌘Q", "Quit"])]) +
      text("L'appli cherche une mise à jour une fois par jour, vérifie sa signature et l'installe quand aucune lecture ni chargement n'est en cours. Vous pouvez décocher l'installation automatique.",
           "The app looks for an update once a day, checks its signature and installs it when nothing is playing or loading. You can turn automatic installation off.") +
      note(("La liste « À surveiller » et le cache des traductions sont dans <code>~/Library/Application Support/mTHEATER</code>. MyMemory (api.mymemory.translated.net) reçoit le texte anglais à traduire.",
            "The watchlist and the translation cache are in <code>~/Library/Application Support/mTHEATER</code>. MyMemory (api.mymemory.translated.net) receives the English text to translate.")), C)

d.chapter("4", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("mTHEATER fait partie du DESKTOP MAC TOOLKIT.", "mTHEATER is part of the DESKTOP MAC TOOLKIT.") +
      text("Licence MIT, en l'état et sans garantie. Code : <b>github.com/starbudweiser/mTHEATER</b>. Soutien facultatif : github.com/sponsors/starbudweiser. L'appli n'a aucun lien avec les portails ; ce produit utilise l'API TMDb sans être approuvé ni certifié par TMDb.",
           "MIT license, as is and without warranty. Code: <b>github.com/starbudweiser/mTHEATER</b>. Optional support: github.com/sponsors/starbudweiser. The app is not affiliated with the portals; this product uses the TMDb API but is not endorsed or certified by TMDb.", tags=True),
      ("Licence", "License"))
