# Configuration du chapitre sur le stock de capital, après R/setup.r.

kk <- source_data("R/capital.r")
# stocks nets par classe d'actifs en A10, couverture des stocks, comptes de patrimoine de l'Insee (Mélodi)
ca <- source_data("R/capital_a10.r")
au <- source_data("R/capital_audit.r")
me <- source_data("R/melodi_patrimoine.r")
# Rentabilité comptable A10 : revenus, stocks moyens et gains de détention.
rc <- source_data("R/rentabilite_capital.r")
date_rentabilite <- date_dl("R/rentabilite_capital.r")
date_a10 <- date_dl("R/capital_a10.r")
date_audit <- date_dl("R/capital_audit.r")
date_melodi <- date_dl("R/melodi_patrimoine.r")
# décompositions taux / intensité, composition des actifs, séries annuelles
source("R/capital_decomp.r")

# bornes d'un graphique en barres empilées : somme des termes positifs, somme des termes négatifs
lim_pile <- function(d, cols) {
  m <- as.matrix(d[cols])
  range(c(rowSums(pmax(m, 0)), rowSums(pmin(m, 0)), 0))
}
# drapeau pour les infobulles ; pas de drapeau pour l'agrégat UE27
flag_tt <- function(g) if_else(g == "EU27_2020", "", get_flags(if_else(g == "EU27_2020", "FR", g), tooltip = TRUE))

# Libellés d'axe avec les SVG circulaires de gt 1.4.0, copiés localement dans
# images/flags/ (origine et licences : images/flags/README.md). Les chemins
# restent relatifs à la racine du projet et aucun téléchargement n'a lieu au rendu.
lbl_flags <- function(geo, dir = "images/flags") {
  geo <- as.character(geo)
  iso2 <- countrycode(
    geo, "eurostat", "iso2c", warn = FALSE,
    custom_match = c(EU27_2020 = "EU"))
  if (anyNA(iso2)) {
    stop("Code pays sans conversion ISO2 : ", paste(geo[is.na(iso2)], collapse = ", "))
  }
  paths <- file.path(dir, str_c(tolower(iso2), ".svg"))
  if (any(!file.exists(paths))) {
    stop("Drapeau local manquant : ", paste(paths[!file.exists(paths)], collapse = ", "))
  }
  set_names( str_c(lbl(geo), " ![](", paths, ")"), geo)
}

note_moyenne_actifs <- \(p)
"Pour la moyenne 2008-2018, les niveaux sont moyennés sur les mêmes années où toutes les variables sont publiées (au moins 6 sur 11), puis les ratios sont&a calculés."
