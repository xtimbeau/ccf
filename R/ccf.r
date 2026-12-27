library(tidyverse)
library(eurostat)
library(ofce)

nace <- source_data("nace.r")$nace
nace10 <- source_data("nace.r")$nace10
a21 <- source_data("nace.r")$a21
pays <- source_data("nace.r")$pays
pays6 <- source_data("nace.r")$pays6
pays_ref <- source_data("nace.r")$pays_ref

a64 <- nace |> pull(a64)
a64_m <- nace |> filter(m) |> pull(a64)
a64_mhi <- nace |> filter(m, hi) |> pull(a64)

a10 <- nace |> pull(a10)
a10_m <- nace |> filter(m) |> pull(a10)
a10_mhi <- nace |> filter(m, hi) |> pull(a10)

# CCF (P51C) et valeur ajoutée brute (B1G), aux prix courants, en millions d'euros
# (CP_MEUR), toutes branches publiées. Aucune série en monnaie nationale n'est mélangée.
# nama_10_a64 contient aussi les sections (A21), les agrégats A10 et le total : pas besoin de ré-agréger
# (nama_10_a10 ne publie pas la CCF).
ccf_all <- "nama_10_a64" |>
  get_eurostat(
    filters = list(
      unit = "CP_MEUR",
      na_item = c("B1G", "P51C"),
      geo = c(pays, pays_ref))) |>
  drop_na(values) |>
  select(geo, time, nace_r2, na_item, values) |>
  pivot_wider(names_from = na_item, values_from = values) |>
  rename(vab = B1G, ccf = P51C) |>
  drop_na(vab, ccf) |>
  # branches à VAB nulle (ex. extraterritorial) : ratio non défini
  mutate(ccf_vab = if_else(vab > 0, ccf / vab, NA)) |>
  left_join(
    nace |> select(a64, m, hi, hifi, hfi),
    join_by(nace_r2 == a64)) |>
  mutate(
    is.a64 = !is.na(m)) |>
  left_join(
    nace |> group_by(a10) |> summarize(across(c(m, hi, hifi, hfi), ~first(.x))),
    join_by(nace_r2 == a10), suffix = c("", ".a10")) |>
  mutate(
    is.a10 = !is.na(m.a10),
    m  = if_else(is.na(m), m.a10, m),
    hi  = if_else(is.na(hi), hi.a10, hi),
    hifi  = if_else(is.na(hifi), hifi.a10, hifi),
    hfi  = if_else(is.na(hfi), hfi.a10, hfi) ) |>
  select(-c(m.a10, hi.a10, hifi.a10, hfi.a10)) |>
  left_join(
    nace |> group_by(section) |> summarize(across(c(m, hi, hifi, hfi), ~first(.x))),
    join_by(nace_r2 == section), suffix = c("", ".a21")) |>
  mutate(
    is.a21 = !is.na(m.a21),
    m  = if_else(is.na(m), m.a21, m),
    hi  = if_else(is.na(hi), hi.a21, hi),
    hifi  = if_else(is.na(hifi), hifi.a21, hifi),
    hfi  = if_else(is.na(hfi), hfi.a21, hfi) ) |>
  select(-c(m.a21, hi.a21, hifi.a21, hfi.a21)) |>
  mutate(across(c(m, hi, hfi, hifi, is.a64, is.a10, is.a21), ~replace_na(.x, 0)))

# Une même branche peut appartenir à plusieurs niveaux (F est à la fois A64, A21 et A10)
ccf_a64 <- ccf_all |> filter(nace_r2 %in% nace$a64) |> mutate(niveau = "a64")
ccf_a21 <- ccf_all |> filter(nace_r2 %in% a21) |> mutate(niveau = "a21")
ccf_a10 <- ccf_all |>
  filter(nace_r2 %in% c(nace10$a10, "TOTAL")) |>
  mutate(niveau = if_else(nace_r2 == "TOTAL", "total", "a10"))
# ATTENTION : pour m, mhi, mhfi et mhifi, les agrégats A10 publiés sont sommés
# à chaque date sans imposer un périmètre constant. L'apparition ou la disparition
# d'une branche peut donc provoquer une rupture dans les séries d'autres pays.
# Vérification du 18/12/2026 : pour DE, FR, IT, ES, NL et BE, les six pays de
# fig-total, les listes de branches sont strictement constantes sur 1995-2025
# (9 lignes pour m, 8 pour mhi/mhfi, 7 pour mhifi), sans année manquante.
# Refaire ce contrôle si les données, les pays ou la période changent.
ccf_m <- bind_rows(
  ccf_all |> filter(nace_r2 == "TOTAL") |> mutate(nace_r2 = "ens"),
  ccf_all |>
    filter(is.a10, m) |>
    group_by(geo, time) |>
    summarize(across(c(ccf, vab), ~sum(.x)),
              .groups = "drop") |>
    mutate(ccf_vab = ccf/vab,
           nace_r2 = "m"),
  ccf_all |>
    filter(is.a10, m&hi) |>
    group_by(geo, time) |>
    summarize(across(c(ccf, vab), ~sum(.x)),
              .groups = "drop") |>
    mutate(ccf_vab = ccf/vab,
           nace_r2 = "mhi"),
  ccf_all |>
    filter(is.a10, m&hfi) |>
    group_by(geo, time) |>
    summarize(across(c(ccf, vab), ~sum(.x)),
              .groups = "drop") |>
    mutate(ccf_vab = ccf/vab,
           nace_r2 = "mhfi"),
  ccf_all |>
    filter(is.a10, m&hifi) |>
    group_by(geo, time) |>
    summarize(across(c(ccf, vab), ~sum(.x)),
              .groups = "drop") |>
    mutate(ccf_vab = ccf/vab,
           nace_r2 = "mhifi") )
# Regroupements publiés par Eurostat à côté de l'A64 (A38) : quand un pays ne publie pas tous les
# membres d'un regroupement, le regroupement lui-même est parfois disponible.
groupes <- tibble(
  groupe = c("C16-C18", "C22_C23", "C24_C25", "C29_C30", "C31-C33", "J58-J60", "M69-M71", "M73-M75"),
  membres = list(c("C16", "C17", "C18"), c("C22", "C23"), c("C24", "C25"), c("C29", "C30"),
                 c("C31_C32", "C33"), c("J58", "J59_J60"), c("M69_M70", "M71"), c("M73", "M74_M75")))

# Couverture : période et nombre de branches disponibles par niveau et par pays
av <- ccf_all |>
  filter(time == "2023-01-01") |>
  select(geo, nace_r2, vab)

# Pour chaque pays et chaque regroupement dont au moins un membre manque :
# le regroupement est-il publié, quels membres manquent, quelle VAB reste visible seulement en regroupé
dom_g <- expand_grid(geo = unique(av$geo), groupes) |>
  mutate(
    manque = map2(geo, membres, \(g, m) setdiff(m, av$nace_r2[av$geo == g])),
    publie = map2_lgl(geo, groupe, \(g, x) x %in% av$nace_r2[av$geo == g]),
    vab_g = map2_dbl(geo, groupe, \(g, x) sum(av$vab[av$geo == g & av$nace_r2 == x])),
    vab_presents = map2_dbl(geo, membres, \(g, m) sum(av$vab[av$geo == g & av$nace_r2 %in% m])),
    vab_reste = if_else(publie, vab_g - vab_presents, 0)) |>
  filter(lengths(manque) > 0) |>
  group_by(geo) |>
  summarize(
    regroup = str_c(groupe[publie], " (", map_chr(manque[publie], str_c, collapse = "+"), ")", collapse = ", "),
    m_regroup = list(unlist(manque[publie])),
    vab_regroup = sum(vab_reste),
    .groups = "drop")

dom <- ccf_all |>
  group_by(geo) |>
  mutate(
    deb = year(min(time)), fin = year(max(time))  ) |>
  filter(time=="2023-01-01") |>
  summarize(
    deb = first(deb), fin = first(fin),
    n_a64 = n_distinct(nace_r2[nace_r2 %in% a64]),
    m_a64_tot = list(setdiff(a64, unique(nace_r2[nace_r2 %in% a64]))),
    pct_a64 = sum(vab[nace_r2 %in% a64]) / vab[nace_r2 == "TOTAL"],
    n_a21 = n_distinct(nace_r2[nace_r2 %in% a21]),
    m_a21 = str_c(setdiff(a21, unique(nace_r2[nace_r2 %in% a21])), collapse = ", "),
    n_a10 = n_distinct(nace_r2[nace_r2 %in% a10]),
    vab_tot = vab[nace_r2 == "TOTAL"],
    .groups = "drop") |>
  left_join(dom_g, join_by(geo)) |>
  mutate(
    regroup = replace_na(regroup, ""),
    vab_regroup = replace_na(vab_regroup, 0),
    n_regroup = map_int(m_regroup, \(x) length(x)),
    # branches absentes, y compris sous forme regroupée
    m_a64_l = map2(m_a64_tot, m_regroup, \(m, r) setdiff(m, r)),
    m_a64 = map_chr(m_a64_l, \(m) str_c(m, collapse = ", ")),
    # sections dont l'A64 est incomplet (hors T et U, absents de toute façon) : le taux de la section
    # reste comparable en A21 si la section est publiée, sinon la section est perdue
    sec_incompl = map(m_a64_l, \(m) setdiff(unique(nace$section[match(m, nace$a64)]), c("T", "U"))),
    sec_a21_ok = map2_chr(sec_incompl, m_a21, \(x, y) str_c(setdiff(x, str_split_1(y, ", ")), collapse = ", ")),
    sec_a21_perdue = map2_chr(sec_incompl, m_a21, \(x, y) str_c(intersect(x, str_split_1(y, ", ")), collapse = ", ")),
    n_a64_reg = n_a64 + n_regroup,
    pct_a64_reg = pct_a64 + vab_regroup / vab_tot) |>
  select(-m_a64_tot, -m_a64_l, -sec_incompl, -m_regroup, -vab_tot, -vab_regroup)

wdom.raw <- ccf_all |>
  filter(geo %in% pays)

wdom_t <- wdom.raw |>
  group_by(time) |>
  summarize(
    pct_a64 = sum(vab[nace_r2 %in% a64])/sum(vab[nace_r2 == "TOTAL"]),
    pct_a64_6 = sum(vab[nace_r2 %in% a64 & geo %in% pays6])/sum(vab[nace_r2 == "TOTAL" & geo %in% pays6]),
    pct_a64_a10_m = sum(vab[nace_r2 %in% a64 & m])/sum(vab[nace_r2 %in% a10 & m]),
    .groups = "drop")

wdom_geo <- function(year) {
  wdom.raw |>
  filter(time == ymd(str_c(year, "-01-01"))) |>
  group_by(geo) |>
  summarize(
    pct_a64 = sum(vab[nace_r2 %in% a64], na.rm = TRUE)/sum(vab[nace_r2 == "TOTAL"], na.rm = TRUE),
    pct_a64_a10_m = sum(vab[nace_r2 %in% a64 & m])/sum(vab[nace_r2 %in% a10 & m]),
    .groups = "drop") }

return(list(ccf_all = ccf_all,
            ccf_a64 = ccf_a64, ccf_a21 = ccf_a21, ccf_a10 = ccf_a10, ccf_m = ccf_m,
            dom = dom, wdom_t = wdom_t, wdom_geo = wdom_geo))
