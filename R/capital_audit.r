library(tidyverse)
library(eurostat)
library(ofce)

# Audit de la couverture de nama_10_nfa_st (stocks de capital fixe par branche et par type d'actif).
# Ce script produit des tables de couverture et de contrôle, pas des séries pour le texte.
# Périmètre : prix courants (CRC_MEUR), stocks nets, actifs principaux, 27 pays de l'UE.
# Les requêtes sont découpées par actif : l'API refuse (413) les extractions trop grosses.

nace_s <- source_data("nace.r")
pays <- nace_s$pays

actifs <- c(
  N11N = "Total", N111N = "Logements", N112N = "Autres bâtiments et ouvrages",
  N11MN = "Machines et équipements", N1131N = "Matériel de transport",
  N1132N = "Équipement TIC", N11ON = "Autres machines",
  N115N = "Ressources biologiques cultivées", N117N = "Produits de propriété intellectuelle",
  N1171N = "R&D", N1173N = "Logiciels et bases de données")

a10_set <- c("A", "B-E", "F", "G-I", "J", "K", "L", "M_N", "O-Q", "R-U")
a21_set <- LETTERS[1:21]

fetch_actif <- function(a) {
  for (k in 1:3) {
    r <- try(get_eurostat(
      "nama_10_nfa_st",
      filters = list(unit = "CRC_MEUR", asset10 = a, geo = pays),
      cache = FALSE), silent = TRUE)
    if (!inherits(r, "try-error")) break
    if (grepl("any values", conditionMessage(attr(r, "condition")))) return(tibble())
    Sys.sleep(2)
  }
  if (inherits(r, "try-error")) stop("échec du téléchargement de ", a)
  r |>
    drop_na(values) |>
    transmute(asset10, nace_r2, geo, year = year(time), values)
}

nfa <- map(names(actifs), fetch_actif) |> list_rbind()

# Grain disponible, par actif, pays et année : A64 (50 codes ou plus), A38 (25 codes ou plus),
# A21, A10, ou partiel. TOTAL seul est traité à part.
grain_tab <- nfa |>
  filter(nace_r2 != "TOTAL") |>
  group_by(asset10, geo, year) |>
  summarize(
    n_codes = n_distinct(nace_r2),
    a10 = all(a10_set %in% nace_r2),
    a21 = all(a21_set %in% nace_r2),
    .groups = "drop") |>
  mutate(
    grain = case_when(
      n_codes >= 50 ~ "A64",
      n_codes >= 25 ~ "A38",
      a21 ~ "A21",
      a10 ~ "A10",
      .default = "partiel"))

total_tab <- nfa |>
  filter(nace_r2 == "TOTAL") |>
  distinct(asset10, geo, year)

grain_pays_actif <- function(an) {
  grain_tab |>
    filter(year == an) |>
    full_join(total_tab |> filter(year == an) |> mutate(tot = TRUE), by = c("asset10", "geo", "year")) |>
    mutate(grain = coalesce(grain, "TOTAL"))
}

# Nombre de pays par grain et par actif, pour une année donnée
couv_actif_grain <- function(an) {
  grain_pays_actif(an) |>
    count(asset10, grain) |>
    pivot_wider(names_from = grain, values_from = n, values_fill = 0) |>
    mutate(
      actif = actifs[asset10],
      n_pays = rowSums(across(any_of(c("A64", "A38", "A21", "A10", "partiel", "TOTAL"))))) |>
    relocate(actif, .after = asset10) |>
    arrange(match(asset10, names(actifs)))
}

# Grain par pays et par actif (matrice pays x actif), année donnée
matrice_grain <- function(an) {
  grain_pays_actif(an) |>
    select(geo, asset10, grain) |>
    pivot_wider(names_from = asset10, values_from = grain) |>
    select(geo, all_of(names(actifs)))
}

# Couverture temporelle : première et dernière année du total, par actif
couv_temps <- nfa |>
  filter(nace_r2 == "TOTAL") |>
  group_by(asset10, geo) |>
  summarize(deb = min(year), fin = max(year), .groups = "drop")

# Cellules actif x branche A10, nombre de pays publiant la valeur l'année donnée
cellules_a10 <- function(an) {
  nfa |>
    filter(year == an, nace_r2 %in% a10_set, asset10 != "N11N") |>
    count(asset10, nace_r2) |>
    pivot_wider(names_from = nace_r2, values_from = n, values_fill = 0) |>
    select(asset10, all_of(a10_set)) |>
    arrange(match(asset10, names(actifs)))
}

# Contrôles de cohérence : écart relatif de la somme des composantes au total
large <- nfa |>
  pivot_wider(names_from = asset10, values_from = values)

ctrl <- function(d, tot, parts, nom) {
  d |>
    filter(if_all(all_of(c(tot, parts)), \(x) !is.na(x)), .data[[tot]] > 100) |>
    mutate(ecart = abs(rowSums(across(all_of(parts))) - .data[[tot]]) / .data[[tot]]) |>
    summarize(
      controle = nom, n = n(),
      mediane = median(ecart), p95 = quantile(ecart, .95), max = max(ecart),
      n_sup_1pc = sum(ecart > .01))
}

total_large <- large |> filter(nace_r2 == "TOTAL")

controles <- bind_rows(
  ctrl(total_large, "N11N", c("N111N", "N112N", "N11MN", "N115N", "N117N"),
       "total : N11N = logements + autres bâtiments + machines + biologiques + PI"),
  ctrl(total_large, "N11MN", c("N1131N", "N1132N", "N11ON"),
       "total : machines = transport + TIC + autres"),
  ctrl(large |> filter(nace_r2 %in% a10_set), "N11N", c("N111N", "N112N", "N11MN", "N115N", "N117N"),
       "A10 : somme des actifs = N11N, par branche"),
  large |>
    filter(nace_r2 %in% a10_set) |>
    group_by(geo, year) |>
    filter(n_distinct(nace_r2) == 10, !any(is.na(N11N))) |>
    summarize(s10 = sum(N11N), .groups = "drop") |>
    inner_join(total_large |> select(geo, year, tot = N11N), by = c("geo", "year")) |>
    mutate(ecart = abs(s10 - tot) / tot) |>
    summarize(
      controle = "N11N : somme des 10 branches A10 = total", n = n(),
      mediane = median(ecart), p95 = quantile(ecart, .95), max = max(ecart),
      n_sup_1pc = sum(ecart > .01)))

return(list(
  actifs = actifs,
  couv_actif_grain = couv_actif_grain(2022),
  matrice_grain = matrice_grain(2022),
  couv_temps = couv_temps,
  cellules_a10 = cellules_a10(2022),
  controles = controles))
