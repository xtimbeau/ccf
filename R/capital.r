library(tidyverse)
library(eurostat)
library(ofce)

nace <- source_data("nace.r")$nace
nace10 <- source_data("nace.r")$nace10
a21 <- source_data("nace.r")$a21
pays <- source_data("nace.r")$pays
pays_ref <- source_data("nace.r")$pays_ref

# Stock de capital fixe (net N11N, brut N11G) en coût de remplacement courant, par branche.
# Le détail publié dépend du pays : A64 (ou presque), A38 (agrégats de type C16-C18) ou seulement A21.
stock <- "nama_10_nfa_st" |>
  get_eurostat(
    filters = list(
      unit = "CRC_MEUR",
      asset10 = c("N11N", "N11G"),
      geo = c(pays, pays_ref))) |>
  drop_na(values) |>
  select(geo, time, nace_r2, asset10, values) |>
  pivot_wider(names_from = asset10, values_from = values) |>
  rename(k_net = N11N, k_brut = N11G)

ccf <- source_data("ccf.r")

# Pour l'A64, les branches D35, L68, O84 et P85 sont publiées sous le code de leur section (D, L, O, P)
a64_stock <- nace |> select(a64, a64_stock)

stock_a64 <- stock |>
  inner_join(a64_stock, by = c("nace_r2" = "a64_stock")) |>
  mutate(nace_r2 = a64) |>
  select(-a64)

# Taux de consommation de capital fixe : CCF rapportée au stock net moyen de l'année,
# et intensité capitalistique (stock net rapporté à la VAB)
calcule_taux <- function(ccf_niv, stock_niv) {
  ccf_niv |>
    inner_join(stock_niv, by = c("geo", "time", "nace_r2")) |>
    arrange(geo, nace_r2, time) |>
    group_by(niveau, geo, nace_r2) |>
    mutate(
      k_prec = if_else(year(time) - lag(year(time)) == 1, lag(k_net), NA),
      k_net_moy = (k_net + k_prec) / 2,
      k_vab = if_else(vab > 0, k_net / vab, NA),
      taux_ccf = if_else(k_net_moy > 0, ccf / k_net_moy, NA)) |>
    ungroup() |>
    select(-k_prec)
}

taux <- bind_rows(
  calcule_taux(ccf$ccf_a64, stock_a64),
  calcule_taux(ccf$ccf_a21, stock),
  calcule_taux(ccf$ccf_a10, stock))

dom <- stock |>
  group_by(geo) |>
  summarize(
    deb = year(min(time)), fin = year(max(time)),
    n_a64 = n_distinct(nace_r2[nace_r2 %in% nace$a64_stock]),
    .groups = "drop")

# Couverture A64 du stock net, par pays et par année : nombre de branches A64 disponibles
# et part du stock net total couverte par ces branches
couv_ann <- stock_a64 |>
  drop_na(k_net) |>
  group_by(geo, time) |>
  summarize(n_a64 = n_distinct(nace_r2), k_a64 = sum(k_net), .groups = "drop") |>
  left_join(
    stock |> filter(nace_r2 == "TOTAL") |> select(geo, time, k_tot = k_net),
    by = c("geo", "time")) |>
  mutate(part_k = k_a64 / k_tot)

# Année de référence pour comparer les pays : 2022, dernière année publiée par tous les pays de l'UE
an_k <- 2022

couv_a64 <- couv_ann |>
  filter(geo %in% c(pays, pays_ref)) |>
  group_by(geo) |>
  summarize(
    n_max = max(n_a64),
    # dernière année où le détail est (presque) complet : les années provisoires sont souvent plus agrégées
    fin_detail = year(max(time[n_a64 >= 0.9 * n_max])),
    n_ref = n_a64[year(time) == an_k][1],
    part_ref = part_k[year(time) == an_k][1],
    .groups = "drop") |>
  mutate(
    grain = case_when(
      n_max >= 50 ~ "A64",
      n_max >= 15 ~ "partiel (A38)",
      .default = "A21"))

# Disponibilité branche par branche, sur toute l'histoire de chaque pays
dispo_a64 <- stock_a64 |>
  drop_na(k_net) |>
  group_by(geo, nace_r2) |>
  summarize(deb = min(year(time)), fin = max(year(time)), .groups = "drop")

return(list(stock = stock, stock_a64 = stock_a64, taux = taux, dom = dom,
            couv_ann = couv_ann, couv_a64 = couv_a64, dispo_a64 = dispo_a64))
