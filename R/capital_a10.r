library(tidyverse)
library(eurostat)
library(ofce)

# Stocks nets de capital fixe en A10, par classe d'actifs, et rapprochement avec la CCF et la VAB.
# Source : Eurostat nama_10_nfa_st, coût de remplacement courant (CRC_MEUR), stock net de fin d'année.
# Les classes d'actifs sont additives : N11N = N111N + N112N + N11MN + N115N + N117N.

nace_s <- source_data("nace.r")
nace10 <- nace_s$nace10
pays <- nace_s$pays
pays_ref <- nace_s$pays_ref

ccf <- source_data("ccf.r")
me <- source_data("melodi_patrimoine.r")

actifs <- tribble(
  ~asset10, ~actif,       ~libelle,
  "N111N",  "logement",   "Logements",
  "N112N",  "batiment",   "Autres bâtiments et ouvrages",
  "N11MN",  "machine",    "Machines et équipements",
  "N117N",  "pi",         "Propriété intellectuelle",
  "N115N",  "bio",        "Ressources biologiques cultivées")

branches <- c(nace10$a10, "TOTAL")

# L'API refuse les extractions trop grosses : un appel par actif.
fetch_actif <- function(a) {
  for (k in 1:3) {
    r <- try(get_eurostat(
      "nama_10_nfa_st",
      filters = list(unit = "CRC_MEUR", asset10 = a, nace_r2 = branches, geo = c(pays, pays_ref)),
      cache = FALSE), silent = TRUE)
    if (!inherits(r, "try-error")) break
    if (grepl("any values", conditionMessage(attr(r, "condition")))) return(tibble())
    Sys.sleep(2)
  }
  if (inherits(r, "try-error")) stop("échec du téléchargement de ", a)
  r |>
    drop_na(values) |>
    select(geo, time, nace_r2, asset10, values)
}

stock_actifs <- map(c("N11N", actifs$asset10), fetch_actif) |>
  list_rbind() |>
  left_join(actifs |> select(asset10, actif), by = "asset10") |>
  mutate(actif = replace_na(actif, "total")) |>
  select(-asset10) |>
  pivot_wider(names_from = actif, values_from = values, names_prefix = "k_") |>
  rename(k_net = k_total)

# Base : CCF, VAB (CP_MEUR) et stocks (CRC_MEUR) par branche A10, tous en millions
# d'euros, et total de l'économie. Les sommes et ratios ne mélangent donc pas de devises.
base_a10 <- ccf$ccf_a10 |>
  select(geo, time, nace_r2, vab, ccf) |>
  inner_join(stock_actifs, by = c("geo", "time", "nace_r2")) |>
  mutate(
    ccf_vab = if_else(vab > 0, ccf / vab, NA),
    taux = if_else(k_net > 0, ccf / k_net, NA),
    intensite = if_else(vab > 0, k_net / vab, NA))

# Contrôles : (1) somme des classes d'actifs = total ; (2) somme des branches = total.
classes <- str_c("k_", actifs$actif)
ctrl_actifs <- base_a10 |>
  filter(!if_any(all_of(c("k_net", classes)), is.na), k_net > 100) |>
  mutate(ecart = abs(rowSums(across(all_of(classes))) - k_net) / k_net) |>
  summarize(
    controle = "somme des classes d'actifs = total (par branche)", n = n(),
    mediane = median(ecart), p95 = quantile(ecart, .95), max = max(ecart))

ctrl_branches <- base_a10 |>
  filter(nace_r2 != "TOTAL") |>
  group_by(geo, time) |>
  filter(n() == length(nace10$a10), !any(is.na(k_net))) |>
  summarize(s = sum(k_net), .groups = "drop") |>
  inner_join(base_a10 |> filter(nace_r2 == "TOTAL") |> select(geo, time, tot = k_net), by = c("geo", "time")) |>
  mutate(ecart = abs(s - tot) / tot) |>
  summarize(
    controle = "somme des 10 branches A10 = total", n = n(),
    mediane = median(ecart), p95 = quantile(ecart, .95), max = max(ecart))

# Réconciliation France Mélodi/Eurostat, toutes les valeurs en millions d'euros.
# Depuis 1999, les totaux, branches A10 et stocks par classe doivent coïncider
# exactement dans les millésimes communs ; avant 1999, les millésimes peuvent différer.
fr_eurostat_a10 <- base_a10 |>
  filter(geo == "FR") |>
  transmute(nace_r2, annee = year(time), k_eurostat = k_net, ccf_eurostat = ccf)
fr_melodi_a10 <- me$fr_a10 |>
  transmute(nace_r2, annee, k_melodi = k_net, ccf_melodi = ccf)
reconciliation_a10 <- fr_eurostat_a10 |>
  inner_join(fr_melodi_a10, by = c("nace_r2", "annee")) |>
  mutate(
    ecart_k = k_melodi - k_eurostat,
    ecart_ccf = ccf_melodi - ccf_eurostat)
reconciliation_a10_post1999 <- reconciliation_a10 |> filter(annee >= 1999)
stopifnot(
  nrow(reconciliation_a10_post1999) > 0,
  all(!is.na(reconciliation_a10_post1999$ecart_k) &
        reconciliation_a10_post1999$ecart_k == 0),
  all(!is.na(reconciliation_a10_post1999$ecart_ccf) &
        reconciliation_a10_post1999$ecart_ccf == 0))

fr_eurostat_actifs <- base_a10 |>
  filter(geo == "FR", nace_r2 == "TOTAL", year(time) >= 1999) |>
  transmute(annee = year(time), across(all_of(classes), ~.x, .names = "eurostat_{.col}"))
fr_melodi_actifs <- me$fr_actif |>
  filter(annee >= 1999, classe %in% actifs$actif) |>
  select(classe, annee, k_melodi = k_net) |>
  pivot_wider(names_from = classe, values_from = k_melodi, names_prefix = "melodi_k_")
reconciliation_actifs <- fr_eurostat_actifs |>
  inner_join(fr_melodi_actifs, by = "annee") |>
  pivot_longer(-annee, names_to = "serie", values_to = "valeur") |>
  mutate(
    source = str_extract(serie, "^(eurostat|melodi)"),
    classe = str_remove(serie, "^(eurostat_k_|melodi_k_)")) |>
  select(-serie) |>
  pivot_wider(names_from = source, values_from = valeur) |>
  mutate(ecart_k = melodi - eurostat)
stopifnot(
  nrow(reconciliation_actifs) > 0,
  all(!is.na(reconciliation_actifs$ecart_k) & reconciliation_actifs$ecart_k == 0))

# Cellules manquantes en 2022 (pays x branche x classe), à signaler dans les notes
manquants <- base_a10 |>
  filter(year(time) == 2022, geo %in% pays, nace_r2 != "TOTAL") |>
  select(geo, nace_r2, all_of(classes)) |>
  pivot_longer(all_of(classes), names_to = "actif", values_to = "k", names_prefix = "k_") |>
  filter(is.na(k)) |>
  count(geo, actif, name = "n_branches")

return(list(
  actifs = actifs,
  base_a10 = base_a10,
  controles = bind_rows(ctrl_actifs, ctrl_branches),
  reconciliation_a10 = reconciliation_a10,
  reconciliation_actifs = reconciliation_actifs,
  manquants = manquants))
