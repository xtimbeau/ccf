library(tidyverse)
library(eurostat)
library(ofce)

nace <- source_data("nace.r")$nace
nace10 <- source_data("nace.r")$nace10
a21 <- source_data("nace.r")$a21
pays <- source_data("nace.r")$pays
pays_ref <- source_data("nace.r")$pays_ref

# CCF (P51C) et valeur ajoutée brute (B1G), aux prix courants, toutes branches publiées.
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
  mutate(ccf_vab = if_else(vab > 0, ccf / vab, NA))

# Une même branche peut appartenir à plusieurs niveaux (F est à la fois A64, A21 et A10)
ccf_a64 <- ccf_all |> filter(nace_r2 %in% nace$a64) |> mutate(niveau = "a64")
ccf_a21 <- ccf_all |> filter(nace_r2 %in% a21) |> mutate(niveau = "a21")
ccf_a10 <- ccf_all |>
  filter(nace_r2 %in% c(nace10$a10, "TOTAL")) |>
  mutate(niveau = if_else(nace_r2 == "TOTAL", "total", "a10"))

# Couverture : période et nombre de branches disponibles par niveau et par pays
dom <- ccf_all |>
  group_by(geo) |>
  summarize(
    deb = year(min(time)), fin = year(max(time)),
    n_a64 = n_distinct(nace_r2[nace_r2 %in% nace$a64]),
    n_a21 = n_distinct(nace_r2[nace_r2 %in% a21]),
    n_a10 = n_distinct(nace_r2[nace_r2 %in% nace10$a10]),
    .groups = "drop")

return(list(ccf_all = ccf_all, ccf_a64 = ccf_a64, ccf_a21 = ccf_a21, ccf_a10 = ccf_a10, dom = dom))
