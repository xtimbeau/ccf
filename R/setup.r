# Configuration commune aux chapitres, chargée avec source() depuis les documents Quarto.

ofce::init_qmd()

# Formatage numérique commun aux chapitres : virgule décimale et signe moins typographique.
# fmt_n() ajoute des espaces pour les milliers ; fmt_point() attend une valeur déjà
# exprimée dans son unité d'affichage ; fmt_r() convertit un ratio en pourcentage.
fmt_n <- function(x, digits = 0) {
  formatC(x, format = "f", digits = digits, big.mark = " ", decimal.mark = ",") |>
    str_replace("^-", "−")
}
fmt_point <- function(x, digits = 1, plus = FALSE) {
  formatC(x, format = "f", digits = digits, decimal.mark = ",",
          flag = if (plus) "+" else "") |>
    str_replace("^-", "−")
}
fmt_r <- function(x, digits = 1, plus = FALSE) {
  fmt_point(100 * x, digits = digits, plus = plus)
}
fmt_r_plus <- function(x, digits = 1) fmt_r(x, digits = digits, plus = TRUE)
fmt_mds <- function(x, digits = 0) fmt_n(x / 1000, digits = digits)
# Alias conservé pour les tableaux de régression, dont la précision usuelle est de 2 décimales.
fmt_reg <- function(x, digits = 2) fmt_point(x, digits = digits)

nace <- source_data("R/nace.r")$nace
nace10 <- source_data("R/nace.r")$nace10
pays <- source_data("R/nace.r")$pays
pays6 <- source_data("R/nace.r")$pays6

# année de référence pour les coupes transversales (dernière année disponible pour (presque) tous les pays)
an_ref <- 2024

# toutes les comparaisons sont présentées en trois onglets : l'année de référence, 2019 (avant la crise
# sanitaire et énergétique) et la moyenne 2008-2018
periodes <- c(as.character(an_ref), "2019", "2008-2018")
onglets <- set_names(periodes, c(as.character(an_ref), "2019", "Moyenne 2008-2018"))
lib_periode <- \(p) if_else(p == "2008-2018", "Moyenne 2008-2018", str_c("Année ", p))
note_periode <- \(p) if_else(
  p == "2008-2018",
  "Moyenne 2008-2018 : pour chaque pays et chaque branche, moyenne des ratios annuels CCF/VAB sur les années publiées (au moins 6 sur 11) ; la VAB est la moyenne annuelle, qui sert aux poids et aux agrégats (la CCF correspondante est le produit du ratio moyen par la VAB moyenne).",
  "Moyenne 2008-2018 : pour chaque pays et chaque branche, moyenne des ratios annuels CCF/VAB sur les années publiées (au moins 6 sur 11) ; la VAB est la moyenne annuelle, qui sert aux poids et aux agrégats (la CCF correspondante est le produit du ratio moyen par la VAB moyenne).")

# coupe d'un tableau long (geo, time, nace_r2, vab, ccf, ccf_vab, ...) : une année, ou la moyenne 2008-2018
coupe <- function(df, p, annees_min = 6) {
  if (p != "2008-2018") return(df |> filter(year(time) == as.integer(p)))
  df |>
    filter(year(time) %in% 2008:2018, !is.na(vab), !is.na(ccf_vab)) |>
    group_by(across(-c(time, vab, ccf, ccf_vab))) |>
    summarise(n_ans = n(), vab = mean(vab), ccf_vab = mean(ccf_vab), .groups = "drop") |>
    filter(n_ans >= annees_min) |>
    # la CCF est reconstituée pour que ccf / vab donne la moyenne des ratios (agrégats pondérés par la VAB moyenne)
    mutate(ccf = ccf_vab * vab, time = as.Date("2013-01-01"))
}

# chapitre sur le stock de capital : année de référence du stock (dernière année publiée par tous les pays)
# et mêmes trois onglets
an_k <- 2022
periodes_k <- c(as.character(an_k), "2019", "2008-2018")
onglets_k <- set_names(periodes_k, c(as.character(an_k), "2019", "Moyenne 2008-2018"))
note_periode_k <- \(p, ratio) if_else(
  p == "2008-2018",
  str_c("Moyenne 2008-2018 : pour chaque pays et chaque branche, moyenne des ratios annuels ", ratio, " sur les années publiées (au moins 6 sur 11)."),
  "  \n")

# coupe d'un ratio de capital (taux de CCF, intensité capitalistique) : une année, ou moyenne 2008-2018
# des ratios annuels (au moins 6 années publiées sur 11)
coupe_ratio <- function(df, p, var, annees_min = 6) {
  d <- df |>
    filter(!is.na(.data[[var]])) |>
    select(niveau, geo, nace_r2, time, all_of(var))
  if (p != "2008-2018") return(d |> filter(year(time) == as.integer(p)))
  d |>
    filter(year(time) %in% 2008:2018) |>
    summarise(n_ans = n(), "{var}" := mean(.data[[var]]), .by = c(niveau, geo, nace_r2)) |>
    filter(n_ans >= annees_min) |>
    mutate(time = as.Date("2013-01-01"))
}

ccf_src <- source_data("R/ccf.r")

date_ccf <- date_dl("R/ccf.r")
date_k <- date_dl("R/capital.r")

options(
  ofce.tabsetize.pdf = "one",
  ofce.savegraph = TRUE)
