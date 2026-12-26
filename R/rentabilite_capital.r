library(tidyverse)
library(httr2)
library(lubridate)

# Rentabilité comptable par branche A10. Les téléchargements et les calculs sont
# regroupés ici pour que les chunks du chapitre ne contiennent aucun appel API.
# Les prix et les gains de détention sont calculés en monnaie nationale ; les
# conversions en euros interviennent ensuite, uniquement pour les agrégations.

nace_s <- source_data("nace.r")
nace10 <- nace_s$nace10
pays <- nace_s$pays
pays_ref <- nace_s$pays_ref

branches <- setdiff(nace10$a10, c("L", "O-Q"))
branches_controle <- c(nace10$a10, "TOTAL")
geos <- c(pays, pays_ref)
# Les agrégats Eurostat sont téléchargés pour les contrôles, mais jamais additionnés
# aux pays pour construire une UE27 : cela dupliquerait les niveaux.
geos_donnees <- pays
an_debut <- 1995L
an_fin <- 2022L
an_panel <- 2001L

actifs <- tribble(
  ~asset10, ~actif, ~libelle,
  "N11N", "total", "Total des actifs fixes",
  "N111N", "logement", "Logements",
  "N112N", "batiment", "Autres bâtiments et ouvrages",
  "N11MN", "machine", "Machines et équipements",
  "N117N", "pi", "Produits de propriété intellectuelle",
  "N115N", "bio", "Ressources biologiques cultivées")

actifs_investissement <- tribble(
  ~asset10, ~actif,
  "N11G", "total",
  "N111G", "logement",
  "N112G", "batiment",
  "N11MG", "machine",
  "N117G", "pi",
  "N115G", "bio")

stock_vers_investissement <- actifs |>
  select(asset_stock = asset10, actif) |>
  inner_join(actifs_investissement |> select(asset_investissement = asset10, actif),
             by = "actif")

# L'API JSON-stat conserve les drapeaux, contrairement aux requêtes filtrées de
# get_eurostat(). Les valeurs nulles publiées restent des zéros : seuls les
# dénominateurs non positifs sont exclus des ratios.
fetch_jsonstat <- function(table, filters, depuis = an_debut) {
  url <- str_c(
    "https://ec.europa.eu/eurostat/api/dissemination/statistics/1.0/data/",
    table)
  requete <- request(url) |>
    req_url_query(
      !!!filters, sinceTimePeriod = as.character(depuis),
      untilTimePeriod = as.character(an_fin), format = "JSON", lang = "en",
      .multi = "explode") |>
    req_user_agent("https://github.com/xtimbeau/ccf") |>
    req_retry(max_tries = 3, max_seconds = 60) |>
    req_timeout(120)
  reponse <- req_perform(requete)
  j <- resp_body_json(reponse, simplifyVector = FALSE)
  if (!is.null(j$error)) {
    stop("Eurostat ", table, " : ", j$error$label)
  }

  ids <- unlist(j$id)
  dimensions <- map(ids, \(id) {
    index <- j$dimension[[id]]$category$index
    if (is.list(index)) index <- unlist(index)
    tibble(code = names(index), position = as.integer(index)) |>
      arrange(position) |>
      pull(code)
  })
  # Dans JSON-stat, la dernière dimension varie le plus vite.
  d <- expand.grid(rev(dimensions), KEEP.OUT.ATTRS = FALSE,
                   stringsAsFactors = FALSE) |>
    as_tibble()
  names(d) <- rev(ids)
  d <- d |> select(all_of(ids))
  d$values <- NA_real_
  d$flag <- NA_character_
  if (length(j$value)) {
    i <- as.integer(names(j$value)) + 1L
    d$values[i] <- as.numeric(unlist(j$value))
  }
  if (length(j$status)) {
    i <- as.integer(names(j$status)) + 1L
    d$flag[i] <- as.character(unlist(j$status))
  }
  d <- d |>
    mutate(time = as.Date(str_c(time, "-01-01")), .after = time) |>
    mutate(source_updated = j$updated, .after = flag)
  cle <- c(ids, "time")
  if (anyDuplicated(d[cle])) {
    stop("Doublons dans la réponse Eurostat ", table)
  }
  d
}

fetch_revenus <- function(unit) {
  fetch_jsonstat(
    "nama_10_a64",
    list(
      unit = unit,
      na_item = c("B1G", "P51C", "B2A3N", "D1", "D29X39"),
      nace_r2 = branches_controle,
      geo = geos_donnees))
}

revenus_bruts <- bind_rows(
  fetch_revenus("CP_MNAC") |> mutate(monnaie = "CP_MNAC"),
  fetch_revenus("CP_MEUR") |> mutate(monnaie = "CP_MEUR"))

wide_revenus <- function(d) {
  cle <- c("geo", "time", "nace_r2", "monnaie")
  valeurs <- d |>
    select(all_of(c(cle, "na_item", "values"))) |>
    pivot_wider(names_from = na_item, values_from = values)
  drapeaux <- d |>
    select(all_of(c(cle, "na_item", "flag"))) |>
    pivot_wider(names_from = na_item, values_from = flag) |>
    rename_with(~str_c("flag_", .x), -all_of(cle))
  left_join(valeurs, drapeaux, by = cle)
}

revenus <- wide_revenus(revenus_bruts) |>
  pivot_wider(
    names_from = monnaie,
    values_from = c(B1G, P51C, B2A3N, D1, D29X39,
                    flag_B1G, flag_P51C, flag_B2A3N, flag_D1, flag_D29X39),
    names_glue = "{monnaie}_{.value}")

# Un appel par actif évite les erreurs 413 de l'API. Le stock 1994 est nécessaire
# pour construire le stock d'ouverture et le stock moyen de 1995.
fetch_stocks <- function(asset) {
  fetch_jsonstat(
    "nama_10_nfa_st",
    list(
      unit = c("CRC_MNAC", "PYR_MNAC", "CRC_MEUR"),
      asset10 = asset,
      nace_r2 = branches_controle,
      geo = geos_donnees),
    depuis = an_debut - 1L) |>
    mutate(asset10 = asset)
}

stocks_bruts <- map(actifs$asset10, fetch_stocks) |> list_rbind()

stocks <- stocks_bruts |>
  pivot_wider(
    names_from = unit,
    values_from = c(values, flag),
    names_glue = "{unit}_{.value}") |>
  rename(
    k_crc = CRC_MNAC_values,
    k_pyr = PYR_MNAC_values,
    k_meur_publie = CRC_MEUR_values,
    flag_k_crc = CRC_MNAC_flag,
    flag_k_pyr = PYR_MNAC_flag,
    flag_k_meur = CRC_MEUR_flag) |>
  left_join(actifs |> select(asset10, actif), by = "asset10")

fetch_investissement <- function(asset) {
  fetch_jsonstat(
    "nama_10_a64_p5",
    list(
      unit = c("CP_MNAC", "PYP_MNAC", "PD_PCH_PRE_NAC"),
      na_item = "P51G",
      asset10 = asset,
      nace_r2 = branches_controle,
      geo = geos_donnees))
}

investissement_brut <- map(actifs_investissement$asset10, fetch_investissement) |>
  list_rbind()

investissement <- investissement_brut |>
  pivot_wider(
    names_from = unit,
    values_from = c(values, flag),
    names_glue = "{unit}_{.value}") |>
  rename(
    i_cp = CP_MNAC_values,
    i_pyp = PYP_MNAC_values,
    i_deflateur_publie = PD_PCH_PRE_NAC_values,
    flag_i_cp = CP_MNAC_flag,
    flag_i_pyp = PYP_MNAC_flag,
    flag_i_deflateur = PD_PCH_PRE_NAC_flag) |>
  left_join(actifs_investissement, by = "asset10")

# Emplois, heures et indépendants : ces séries permettent de documenter la
# faisabilité d'une ventilation du revenu mixte, pas de l'identifier à elles
# seules. La table ne publie ni le revenu mixte seul ni les impôts sur le capital.
emploi_brut <- fetch_jsonstat(
  "nama_10_a64_e",
  list(
    unit = c("THS_PER", "THS_HW", "THS_JOB"),
    na_item = c("EMP_DC", "SAL_DC", "SELF_DC"),
    nace_r2 = branches_controle,
    geo = geos_donnees))

emploi <- emploi_brut |>
  pivot_wider(
    names_from = c(unit, na_item),
    values_from = c(values, flag),
    names_glue = "{unit}_{na_item}_{.value}") |>
  rename_with(~str_replace(.x, "_values$", ""), -c(geo, time, nace_r2))

# Base nationale, y compris TOTAL/L/O-Q pour les contrôles de sommes. Les ratios
# analytiques sont ensuite restreints aux huit branches demandées.
base_controle <- revenus |>
  full_join(
    stocks |> filter(asset10 == "N11N") |> select(-asset10, -actif),
    by = c("geo", "time", "nace_r2")) |>
  full_join(
    investissement |> filter(asset10 == "N11G") |> select(-asset10, -actif),
    by = c("geo", "time", "nace_r2"))

base_controle <- base_controle |>
  arrange(geo, nace_r2, time) |>
  group_by(geo, nace_r2) |>
  mutate(
    annee_ouverture = lag(year(time)),
    k_ouverture = lag(k_crc),
    k_ouverture_meur_publie = lag(k_meur_publie)) |>
  ungroup()

# Le taux de conversion implicite de la VAB convertit les flux et les stocks après
# les calculs nationaux. Il n'intervient jamais dans le calcul des prix CRC/PYR.
base_controle <- base_controle |>
  mutate(
    taux_conversion = CP_MNAC_B1G / CP_MEUR_B1G,
    vnn = CP_MNAC_B1G - CP_MNAC_P51C,
    ecart_identite_b2 = CP_MNAC_B2A3N -
      (CP_MNAC_B1G - CP_MNAC_D1 - CP_MNAC_D29X39 - CP_MNAC_P51C),
    k_moyen = if_else(
      annee_ouverture == year(time) - 1L & k_ouverture > 0 & k_crc > 0,
      (k_ouverture + k_crc) / 2, NA_real_),
    k_moyen_debut = if_else(
      annee_ouverture == year(time) - 1L & k_ouverture > 0 & k_pyr > 0,
      (k_ouverture + k_pyr) / 2, NA_real_),
    prix_stock = if_else(k_crc > 0 & k_pyr > 0, k_crc / k_pyr, NA_real_),
    gain_detention = if_else(
      !is.na(prix_stock) & !is.na(k_moyen_debut),
      (prix_stock - 1) * k_moyen_debut, NA_real_),
    residu_stock_flux = if_else(
      !is.na(k_ouverture) & !is.na(i_cp) & !is.na(CP_MNAC_P51C),
      k_crc - k_ouverture - i_cp + CP_MNAC_P51C, NA_real_),
    autres_variations = residu_stock_flux - gain_detention,
    residu_taux = if_else(k_moyen > 0, residu_stock_flux / k_moyen, NA_real_),
    autres_variations_taux = if_else(
      k_moyen > 0, autres_variations / k_moyen, NA_real_))

# Conversions après calcul des grandeurs nationales. Les colonnes *_meur sont
# utilisées pour les rapports de sommes ; les colonnes publiées restent des
# contrôles et ne remplacent pas ces conversions.
base_controle <- base_controle |>
  mutate(
    vnn_meur = vnn / taux_conversion,
    b2a3n_meur = CP_MNAC_B2A3N / taux_conversion,
    k_moyen_meur = k_moyen / taux_conversion,
    k_fin_meur = k_crc / taux_conversion,
    gain_meur = gain_detention / taux_conversion,
    residu_meur = residu_stock_flux / taux_conversion,
    autres_variations_meur = autres_variations / taux_conversion,
    i_meur = i_cp / taux_conversion,
    ccf_meur = CP_MNAC_P51C / taux_conversion)

base <- base_controle |>
  filter(geo %in% pays, nace_r2 %in% branches,
         year(time) >= an_debut, year(time) <= an_fin) |>
  mutate(
    r_vnn = if_else(k_moyen > 0, vnn / k_moyen, NA_real_),
    r_b2a3n = if_else(k_moyen > 0, CP_MNAC_B2A3N / k_moyen, NA_real_),
    r_vnn_fin = if_else(k_crc > 0, vnn / k_crc, NA_real_),
    r_b2a3n_fin = if_else(k_crc > 0, CP_MNAC_B2A3N / k_crc, NA_real_),
    contribution_gains = if_else(k_moyen > 0, gain_detention / k_moyen, NA_real_),
    r_vnn_total = if_else(
      k_moyen > 0 & !is.na(gain_detention),
      (vnn + gain_detention) / k_moyen, NA_real_),
    r_b2a3n_total = if_else(
      k_moyen > 0 & !is.na(gain_detention),
      (CP_MNAC_B2A3N + gain_detention) / k_moyen, NA_real_))

stopifnot(!anyDuplicated(base[c("geo", "time", "nace_r2")]))

# Gains par actif : aucune imputation des logements, ressources biologiques ou
# autres cellules manquantes. Les gains sont conservés cellule par cellule ; le
# total N11N reste la mesure principale et n'est pas reconstruit par somme.
gains_actifs <- stocks |>
  filter(geo %in% pays, nace_r2 %in% branches, asset10 != "N11N") |>
  arrange(geo, nace_r2, asset10, time) |>
  group_by(geo, nace_r2, asset10) |>
  mutate(
    annee_ouverture = lag(year(time)),
    k_ouverture = lag(k_crc)) |>
  ungroup() |>
  mutate(
    k_moyen_debut = if_else(
      annee_ouverture == year(time) - 1L & k_ouverture > 0 & k_pyr > 0,
      (k_ouverture + k_pyr) / 2, NA_real_),
    prix_stock = if_else(k_crc > 0 & k_pyr > 0, k_crc / k_pyr, NA_real_),
    gain_detention = if_else(
      !is.na(prix_stock) & !is.na(k_moyen_debut),
      (prix_stock - 1) * k_moyen_debut, NA_real_)) |>
  filter(year(time) >= an_debut, year(time) <= an_fin) |>
  select(geo, time, nace_r2, asset10, actif, k_crc, k_pyr, k_ouverture,
         k_moyen_debut, prix_stock, gain_detention, flag_k_crc, flag_k_pyr)

# Contrôles comptables et de couverture.
resume_ecart <- function(d, variable, nom) {
  d |>
    filter(!is.na(.data[[variable]])) |>
    summarise(
      controle = nom,
      n = n(),
      mediane_abs = median(abs(.data[[variable]])),
      max_abs = max(abs(.data[[variable]])),
      .groups = "drop")
}

controle_identite <- base_controle |>
  filter(geo %in% pays, nace_r2 %in% branches,
         year(time) >= an_debut, year(time) <= an_fin) |>
  resume_ecart("ecart_identite_b2", "Identité B2A3N (écart en millions de monnaie nationale)")

controle_conversion <- base_controle |>
  filter(geo %in% pays, nace_r2 %in% branches,
         year(time) >= an_debut, year(time) <= an_fin) |>
  mutate(
    ecart_conversion = CP_MEUR_B1G - CP_MNAC_B1G / taux_conversion,
    ecart_conversion_stock = k_meur_publie - k_crc / taux_conversion,
    ecart_conversion_stock_rel = abs(ecart_conversion_stock) /
      pmax(1, abs(k_meur_publie))) |>
  summarise(
    controle = "Conversion MNAC vers EUR, VAB et stock CRC (écarts en millions d'euros)",
    n = sum(!is.na(ecart_conversion_stock)),
    mediane_abs = median(abs(ecart_conversion_stock), na.rm = TRUE),
    max_abs = max(abs(ecart_conversion_stock), na.rm = TRUE),
    mediane_rel = median(ecart_conversion_stock_rel, na.rm = TRUE),
    max_rel = max(ecart_conversion_stock_rel, na.rm = TRUE)) |>
  bind_rows(
    base_controle |>
      filter(geo %in% pays, nace_r2 %in% branches,
             year(time) >= an_debut, year(time) <= an_fin) |>
      mutate(ecart_conversion = CP_MEUR_B1G - CP_MNAC_B1G / taux_conversion) |>
      resume_ecart("ecart_conversion", "Contrôle arithmétique de conversion de la VAB"))

controle_stock_positif <- base |>
  summarise(
    controle = "Stocks CRC ou PYR nuls/négatifs (cellules)",
    n = sum((!is.na(k_crc) & k_crc <= 0) | (!is.na(k_pyr) & k_pyr <= 0)),
    mediane_abs = NA_real_, max_abs = NA_real_)

somme_branches <- function(d, variables, nom) {
  d |>
    filter(geo %in% pays, year(time) >= an_debut, year(time) <= an_fin,
           nace_r2 %in% branches_controle) |>
    select(geo, time, nace_r2, all_of(variables)) |>
    pivot_longer(all_of(variables), names_to = "variable", values_to = "valeur") |>
    pivot_wider(names_from = nace_r2, values_from = valeur) |>
    filter(if_all(all_of(nace10$a10), ~!is.na(.x)), !is.na(TOTAL)) |>
    mutate(ecart = rowSums(across(all_of(nace10$a10))) - TOTAL) |>
    group_by(variable) |>
    summarise(
      controle = str_c(nom, " : ", first(variable)),
      n = n(), mediane_abs = median(abs(ecart)), max_abs = max(abs(ecart)),
      .groups = "drop") |>
    select(-variable)
}

controles_branches <- bind_rows(
  somme_branches(base_controle, c("CP_MNAC_B1G", "CP_MNAC_P51C", "CP_MNAC_B2A3N"),
                 "Somme des dix branches A10 moins TOTAL"),
  somme_branches(base_controle, c("k_crc", "k_pyr", "i_cp", "i_pyp"),
                 "Somme des dix branches A10 moins TOTAL"))

# Somme des classes d'actifs pour le stock total, sans importer de zéro.
controle_actifs <- stocks |>
  filter(geo %in% pays, nace_r2 %in% branches_controle,
         year(time) >= an_debut, year(time) <= an_fin) |>
  select(geo, time, nace_r2, asset10, k_crc, k_pyr) |>
  pivot_longer(c(k_crc, k_pyr), names_to = "unit", values_to = "valeur") |>
  pivot_wider(names_from = asset10, values_from = valeur) |>
  filter(if_all(all_of(actifs$asset10), ~!is.na(.x))) |>
  mutate(ecart = N111N + N112N + N11MN + N117N + N115N - N11N) |>
  group_by(unit) |>
  summarise(
    controle = str_c("Somme des cinq actifs moins N11N (", first(unit), ")"),
    n = n(), mediane_abs = median(abs(ecart)), max_abs = max(abs(ecart)),
    .groups = "drop")

controles <- bind_rows(
  controle_identite, controle_conversion, controle_stock_positif,
  controles_branches, controle_actifs)

# Comparaison des prix implicites des stocks et des déflateurs de FBCF, au total
# et par actif lorsque les deux publications existent. Les codes N11N/N11G sont
# rapprochés par classe économique, sans supposer que leurs prix sont identiques.
comparaison_prix_actifs <- gains_actifs |>
  inner_join(
    stock_vers_investissement |> select(asset_stock, asset_investissement),
    by = c("asset10" = "asset_stock")) |>
  inner_join(
    investissement |>
      select(geo, time, nace_r2, asset_investissement = asset10,
             i_cp, i_pyp, i_deflateur_publie),
    by = c("geo", "time", "nace_r2", "asset_investissement")) |>
  mutate(
    variation_prix_stock = prix_stock - 1,
    variation_deflateur_fbcf = if_else(i_pyp > 0, i_cp / i_pyp - 1, NA_real_),
    deflateur_publie = i_deflateur_publie / 100,
    ecart_prix = variation_prix_stock - variation_deflateur_fbcf) |>
  select(geo, time, nace_r2, asset10, actif, variation_prix_stock,
         variation_deflateur_fbcf, deflateur_publie, ecart_prix)

comparaison_prix <- base |>
  mutate(
    variation_prix_stock = prix_stock - 1,
    variation_deflateur_fbcf = if_else(i_pyp > 0, i_cp / i_pyp - 1, NA_real_),
    deflateur_publie = i_deflateur_publie / 100,
    ecart_prix = variation_prix_stock - variation_deflateur_fbcf) |>
  select(geo, time, nace_r2, variation_prix_stock, variation_deflateur_fbcf,
         deflateur_publie, ecart_prix, flag_k_crc, flag_k_pyr,
         flag_i_cp, flag_i_pyp, flag_i_deflateur)

resume_prix <- function(d, ...) {
  d |>
    filter(!is.na(ecart_prix)) |>
    summarise(
      n = n(),
      mediane_ecart = median(ecart_prix),
      q1_ecart = quantile(ecart_prix, .25),
      q3_ecart = quantile(ecart_prix, .75),
      max_abs_ecart = max(abs(ecart_prix)),
      mediane_abs_ecart = median(abs(ecart_prix)),
      .by = c(...))
}

prix_controle <- resume_prix(comparaison_prix)
prix_controle_actifs <- resume_prix(comparaison_prix_actifs, asset10, actif)

prix_plus_grands_ecarts <- comparaison_prix |>
  filter(!is.na(ecart_prix)) |>
  arrange(desc(abs(ecart_prix))) |>
  slice_head(n = 20)

residu_controle <- base |>
  filter(!is.na(residu_stock_flux), !is.na(gain_detention)) |>
  summarise(
    n = n(),
    mediane_residu = median(residu_stock_flux),
    mediane_gain = median(gain_detention),
    mediane_autres_variations = median(autres_variations),
    correlation_residu_gain = cor(residu_stock_flux, gain_detention))

# Couverture : nombre de pays disposant des huit branches pour chaque variable.
couverture_long <- bind_rows(
  revenus_bruts |>
    filter(monnaie == "CP_MNAC", geo %in% pays, nace_r2 %in% branches) |>
    transmute(geo, time, nace_r2, variable = na_item, valeur = values, flag),
  stocks_bruts |>
    filter(geo %in% pays, nace_r2 %in% branches) |>
    transmute(geo, time, nace_r2,
              variable = str_c(asset10, "_", unit), valeur = values, flag),
  investissement_brut |>
    filter(geo %in% pays, nace_r2 %in% branches) |>
    transmute(geo, time, nace_r2,
              variable = str_c(asset10, "_", unit), valeur = values, flag),
  emploi_brut |>
    filter(geo %in% pays, nace_r2 %in% branches) |>
    transmute(geo, time, nace_r2,
              variable = str_c(unit, "_", na_item), valeur = values, flag))

missingness <- couverture_long |>
  filter(year(time) >= an_debut, year(time) <= an_fin) |>
  transmute(geo, time, nace_r2, variable, valeur, flag,
            disponible = !is.na(valeur),
            zero_publie = disponible & valeur == 0)

couverture_pays <- missingness |>
  summarise(n_branches = sum(disponible), .by = c(variable, time, geo)) |>
  mutate(complet = n_branches == length(branches))

couverture <- couverture_pays |>
  summarise(
    n_cellules = sum(n_branches),
    n_pays_complets = sum(complet),
    .by = c(variable, time)) |>
  arrange(variable, time)

couverture_actifs <- couverture |>
  filter(str_detect(variable, "^N11")) |>
  mutate(
    actif = str_extract(variable, "^N11[A-Z0-9]+"),
    unite = str_remove(variable, "^N11[A-Z0-9]+_")) |>
  left_join(actifs |> select(asset10, actif_label = libelle),
            by = c("actif" = "asset10"))

# Panel équilibré : une cellule pays × branche doit avoir les quatre ratios sur
# toutes les années 2001-2022. Les agrégats ne sont formés que sur ce panel.
vars_panel <- c("r_vnn", "r_b2a3n", "r_vnn_total", "r_b2a3n_total")
panel_cellules <- base |>
  filter(year(time) >= an_panel, year(time) <= an_fin) |>
  group_by(geo, nace_r2) |>
  mutate(
    n_annees = n_distinct(time),
    complet = n_annees == (an_fin - an_panel + 1L) &
      all(if_all(all_of(vars_panel), ~!is.na(.x)))) |>
  ungroup()

pays_panel <- panel_cellules |>
  summarise(complet = all(complet), .by = geo) |>
  filter(complet) |>
  pull(geo)

panel_eq <- panel_cellules |>
  filter(geo %in% pays_panel, complet)

panel_controle <- tibble(
  n_pays = length(pays_panel),
  n_branches = n_distinct(panel_eq$nace_r2),
  n_annees = n_distinct(panel_eq$time),
  n_cellules = nrow(panel_eq),
  complet_ue27 = length(pays_panel) == length(pays) &&
    nrow(panel_eq) == length(pays) * length(branches) * (an_fin - an_panel + 1L))

# Agrégation par rapports de sommes en euros. Chaque mesure est calculée sur un
# échantillon complet numérateur-dénominateur : en particulier, les flux des
# cellules sans stock moyen ne sont jamais ajoutés au numérateur seul.
agreger_rentabilite <- function(d, cles) {
  stopifnot(is.character(cles), length(cles) >= 1L)
  simples <- d |>
    filter(!is.na(vnn_meur), !is.na(b2a3n_meur), !is.na(k_moyen_meur)) |>
    summarise(
      n_cellules = n(), n_pays = n_distinct(geo),
      vnn = sum(vnn_meur), b2a3n = sum(b2a3n_meur),
      k_moyen = sum(k_moyen_meur),
      r_vnn = vnn / k_moyen, r_b2a3n = b2a3n / k_moyen,
      .by = all_of(cles))
  simples_fin <- d |>
    filter(!is.na(vnn_meur), !is.na(b2a3n_meur), !is.na(k_fin_meur)) |>
    summarise(
      n_cellules_fin = n(), n_pays_fin = n_distinct(geo),
      vnn_fin = sum(vnn_meur), b2a3n_fin = sum(b2a3n_meur),
      k_fin = sum(k_fin_meur),
      r_vnn_fin = vnn_fin / k_fin, r_b2a3n_fin = b2a3n_fin / k_fin,
      .by = all_of(cles))
  totaux <- d |>
    filter(!is.na(vnn_meur), !is.na(b2a3n_meur), !is.na(k_moyen_meur),
           !is.na(gain_meur)) |>
    summarise(
      n_gain = n(), gain = sum(gain_meur), k_moyen_gain = sum(k_moyen_meur),
      vnn_gain = sum(vnn_meur), b2a3n_gain = sum(b2a3n_meur),
      contribution_gains = gain / k_moyen_gain,
      r_vnn_total = (vnn_gain + gain) / k_moyen_gain,
      r_b2a3n_total = (b2a3n_gain + gain) / k_moyen_gain,
      .by = all_of(cles))
  residus <- d |>
    filter(!is.na(k_moyen_meur), !is.na(residu_meur), !is.na(gain_meur),
           !is.na(autres_variations_meur)) |>
    summarise(
      n_residu = n(), residu = sum(residu_meur),
      autres_variations = sum(autres_variations_meur),
      k_moyen_residu = sum(k_moyen_meur),
      residu_taux = residu / k_moyen_residu,
      autres_variations_taux = autres_variations / k_moyen_residu,
      .by = all_of(cles))
  simples |>
    full_join(simples_fin, by = cles) |>
    full_join(totaux, by = cles) |>
    full_join(residus, by = cles)
}

ue_ensemble <- agreger_rentabilite(base, "time") |>
  mutate(geo = "EU27_2020", nace_r2 = "HUIT_BRANCHES")
ue_ensemble_panel <- agreger_rentabilite(panel_eq, "time") |>
  mutate(geo = "EU27_2020", nace_r2 = "HUIT_BRANCHES")
ue_simples <- agreger_rentabilite(base, c("time", "nace_r2")) |>
  mutate(geo = "EU27_2020")
ue_simples_fin <- ue_simples |>
  select(geo, time, nace_r2, n_cellules = n_cellules_fin,
         n_pays = n_pays_fin, vnn = vnn_fin, b2a3n = b2a3n_fin,
         k_fin, r_vnn_fin, r_b2a3n_fin)
ue_simples_panel <- agreger_rentabilite(panel_eq, c("time", "nace_r2")) |>
  mutate(geo = "EU27_2020")
ue_totaux <- ue_simples
ue_totaux_panel <- ue_simples_panel

pays_ensemble <- agreger_rentabilite(base, c("geo", "time"))
pays_ensemble_panel <- agreger_rentabilite(panel_eq, c("geo", "time"))

# Couverture effectivement utilisée par les ratios, distincte de la couverture
# brute des variables téléchargées.
couverture_ratios <- bind_rows(
  base |>
    filter(!is.na(r_vnn), !is.na(r_b2a3n)) |>
    summarise(mesure = "Stock moyen : VNN/K et B2A3N/K",
              n_cellules = n(), n_pays = n_distinct(geo), .by = time),
  base |>
    filter(!is.na(r_vnn_fin), !is.na(r_b2a3n_fin)) |>
    summarise(mesure = "Stock de fin : VNN/K et B2A3N/K",
              n_cellules = n(), n_pays = n_distinct(geo), .by = time),
  base |>
    filter(!is.na(r_vnn_total), !is.na(r_b2a3n_total)) |>
    summarise(mesure = "Rendement incluant les gains",
              n_cellules = n(), n_pays = n_distinct(geo), .by = time))

ue_branches_periodes <- panel_eq |>
  filter(year(time) %in% c(2008:2018, 2019, an_fin)) |>
  mutate(periode = case_when(
    year(time) == an_fin ~ as.character(an_fin),
    year(time) == 2019 ~ "2019",
    TRUE ~ "2008-2018")) |>
  agreger_rentabilite(c("nace_r2", "periode"))

# Effectifs effectivement utilisés par les objets graphiques du chapitre.
effectifs <- bind_rows(
  base |>
    filter(!is.na(r_vnn) | !is.na(r_b2a3n)) |>
    summarise(figure = "fig-rentabilite-simple", n_cellules = n(),
              n_pays = n_distinct(geo), .by = time),
  panel_eq |>
    filter(!is.na(r_b2a3n_total)) |>
    summarise(figure = "fig-rentabilite-total", n_cellules = n(),
              n_pays = n_distinct(geo), .by = time))

# Diagnostic de faisabilité du revenu mixte : couverture des emploi salariés et
# indépendants. Aucun ratio OCDE strict n'est calculé à partir de cette seule
# information, car le revenu mixte et les impôts liés au capital ne sont pas
# publiés séparément dans les tables extraites.
diagnostic_mixte <- emploi |>
  filter(geo %in% pays, nace_r2 %in% branches,
         year(time) >= an_debut, year(time) <= an_fin) |>
  summarise(
    n_cellules = n(),
    n_salaries = sum(!is.na(THS_PER_SAL_DC)),
    n_independants = sum(!is.na(THS_PER_SELF_DC)),
    n_heures_salaries = sum(!is.na(THS_HW_SAL_DC)),
    n_heures_independants = sum(!is.na(THS_HW_SELF_DC)),
    .by = c(geo, time, nace_r2))

return(list(
  base = base,
  base_controle = base_controle,
  panel_eq = panel_eq,
  panel_controle = panel_controle,
  pays_panel = pays_panel,
  ue_simples = ue_simples,
  ue_ensemble = ue_ensemble,
  ue_ensemble_panel = ue_ensemble_panel,
  ue_simples_fin = ue_simples_fin,
  ue_simples_panel = ue_simples_panel,
  ue_totaux = ue_totaux,
  ue_totaux_panel = ue_totaux_panel,
  pays_ensemble = pays_ensemble,
  pays_ensemble_panel = pays_ensemble_panel,
  ue_branches_periodes = ue_branches_periodes,
  gains_actifs = gains_actifs,
  comparaison_prix = comparaison_prix,
  comparaison_prix_actifs = comparaison_prix_actifs,
  prix_controle = prix_controle,
  prix_controle_actifs = prix_controle_actifs,
  prix_plus_grands_ecarts = prix_plus_grands_ecarts,
  residu_controle = residu_controle,
  residu_stock_flux = base |> select(geo, time, nace_r2, residu_stock_flux,
                                     gain_detention, autres_variations,
                                     contribution_gains,
                                     residu_taux, autres_variations_taux),
  controles = controles,
  couverture = couverture,
  couverture_pays = couverture_pays,
  missingness = missingness,
  couverture_actifs = couverture_actifs,
  couverture_ratios = couverture_ratios,
  effectifs = effectifs,
  diagnostic_mixte = diagnostic_mixte,
  emploi = emploi,
  branches = branches,
  actifs = actifs,
  periode = c(debut = an_debut, fin = an_fin, panel = an_panel),
  telechargements = revenus_bruts |>
    distinct(table = "nama_10_a64", source_updated) |>
    bind_rows(
      stocks_bruts |> distinct(table = "nama_10_nfa_st", source_updated),
      investissement_brut |> distinct(table = "nama_10_a64_p5", source_updated),
      emploi_brut |> distinct(table = "nama_10_a64_e", source_updated)),
  date_extraction = Sys.time()))
