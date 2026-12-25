"""mTHEATER, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Les prochaines sorties de films et de séries et leurs bandes-annonces, dans votre langue, sur votre Mac.",
         "Upcoming movie and series releases and their trailers, in your language, on your Mac."))
d.toc(art="toc-presentation.jpg")
S = ("Présentation", "Overview")

d.opener("1", ("Pourquoi mTHEATER", "Why mTHEATER"),
         ("Les dates de sortie et les bandes-annonces sont dispersées entre plusieurs sites. mTHEATER les rassemble dans une fenêtre, d'après les portails de votre langue.",
          "Release dates and trailers are spread across several sites. mTHEATER gathers them in one window, from the film portals of your language."),
         "browse.jpg", S)

d.add(title(S, ("Ce que fait l'appli", "What the app does")) +
      cards([("Sorties à venir", "Films et séries en grille d'affiches ou en calendrier, avec recherche et liste « À surveiller ».",
              "Upcoming releases", "Movies and series as a poster grid or a calendar, with search and a watchlist."),
             ("Bandes-annonces", "Elles se lisent dans l'appli. Affiches et vidéos viennent uniquement des portails de la langue choisie.",
              "Trailers", "They play inside the app. Posters and videos only come from the portals of the chosen language."),
             ("Fiches", "Synopsis, distribution, photos, dates par pays et fiches des personnes.",
              "Sheets", "Synopsis, cast, photos, release dates by country and person pages."),
             ("Quatre langues", "Français, anglais, italien et espagnol, pour l'interface comme pour les contenus.",
              "Four languages", "French, English, Italian and Spanish, for the interface and the content.")]), S)

d.add(title(("Écran", "Screen"), ("La grille d'affiches", "The poster grid")) +
      shot("grille", ("La fenêtre principale en thème sombre. Films, noms et affiches de ces captures sont fictifs.",
                      "The main window in the dark theme. Films, names and posters in these screenshots are made up.")), S)

d.opener("2", ("Regarder", "Watch"),
         ("Un clic sur une affiche ouvre la fiche. Un autre lance la bande-annonce.",
          "One click on a poster opens its sheet. Another one plays the trailer."),
         "play.jpg", S, right=True)

d.add(title(("Lecteur", "Player"), ("La bande-annonce dans l'appli", "The trailer inside the app")) +
      shot("lecteur", ("Le lecteur couvre la fenêtre. La liste des autres bandes-annonces et le synopsis restent à droite.",
                       "The player covers the window. The other trailers and the synopsis stay on the right.")), S)

d.chapter("3", ("En bref", "At a glance"))
d.add(title(("En bref", "At a glance"), ("Fiche technique", "Facts and limits")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
            [(["Système", "macOS 14 ou plus récent, Apple Silicon"], ["System", "macOS 14 or later, Apple Silicon"]),
             (["Portails", "AlloCiné (FR) ; Rotten Tomatoes et TVMaze (EN) ; ComingSoon.it et MYmovies.it (IT) ; SensaCine (ES) ; TMDb avec une clé"], ["Portals", "AlloCiné (FR); Rotten Tomatoes and TVMaze (EN); ComingSoon.it and MYmovies.it (IT); SensaCine (ES); TMDb with a key"]),
             (["Données", "liste « À surveiller » sur votre Mac, clé TMDb dans le Trousseau, ni compte ni statistiques"], ["Data", "watchlist on your Mac, TMDb key in the Keychain, no account, no analytics"]),
             (["Réseau", "les portails, GitHub pour les mises à jour et MyMemory pour traduire un texte anglais manquant"], ["Network", "the portals, GitHub for updates and MyMemory to translate a missing English text"])]) +
      h3(("Limites", "Limits")) +
      bullets([("Un portail qui change ses pages peut ne plus s'afficher jusqu'à une mise à jour.", "A portal that changes its pages can stop appearing until the app is updated."),
               ("Si aucune affiche ou bande-annonce n'existe dans votre langue, mTHEATER n'en emprunte pas à une autre.", "If there is no poster or trailer in your language, mTHEATER does not borrow one from another."),
               ("L'appli n'a aucun lien avec les portails. Ce produit utilise l'API TMDb sans être approuvé ni certifié par TMDb.", "The app is not affiliated with the portals. This product uses the TMDb API but is not endorsed or certified by TMDb.")]), ("En bref", "At a glance"))

d.chapter("4", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("mTHEATER fait partie du DESKTOP MAC TOOLKIT.", "mTHEATER is part of the DESKTOP MAC TOOLKIT.") +
      text("mTHEATER est publié sous <b>licence MIT</b>, en l'état et sans garantie. Code source : <b>github.com/starbudweiser/mTHEATER</b>.",
           "mTHEATER is released under the <b>MIT license</b>, as is and without warranty. Source code: <b>github.com/starbudweiser/mTHEATER</b>.", tags=True) +
      note(("<b>Soutenir le projet</b> est facultatif et ne débloque rien : github.com/sponsors/starbudweiser.",
            "<b>Supporting the project</b> is optional and unlocks nothing: github.com/sponsors/starbudweiser.")) +
      stats([("4", ("langues", "languages")), ("2", ("vues : grille et calendrier", "views: grid and calendar")), ("1.0.1", ("version décrite ici", "version described here"))]),
      ("Licence", "License"))
