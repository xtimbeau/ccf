library(tidyverse)
library(lubridate)

# Récursion comptable de type inventaire permanent pour la France, en euros
# courants. Ce script n'est pas un PIM par cohortes : les durées de vie et
# profils de déclassement ne sont pas estimés. Il utilise le modèle hors France
# et les fonctions de prédiction construits dans R/capital_decomp.r, chargé
# avant ce script par R/setup_capital.r.
#
# La récursion en valeur distingue les gains de détention Z_t du résidu R_t
# qui les exclut. La réévaluation est proportionnelle au stock d'ouverture :
#   zeta_t = p_t - 1 = K_t^CRC / K_t^PYR - 1,
#   Z_t = zeta_t * K_{t-1},
#   K_t = (1 + zeta_t) * K_{t-1} + I_t - CCF_t + R_t.
# Le résidu observé est déduit par :
#   R_t = K_t - (1 + zeta_t) * K_{t-1} - I_t + CCF_t.
# Dans les deux scénarios, le taux de CCF s'applique au stock de clôture simulé
# et le taux de réévaluation observé au stock d'ouverture simulé :
#   K_t = ((1 + zeta_t) * K_{t-1} + I_t + R_t) / (1 + tau_t),
#   Z_t = zeta_t * K_{t-1},   CCF_t = tau_t * K_t.
# Le scénario de reproduction utilise tau_t = CCF_t observé / K_t observé et
# retrouve les publications. Le scénario alternatif substitue le taux prédit par
# le panel économétrique hors France. Les montants sont en millions d'euros
# courants ; I_t, R_t et zeta_t sont repris observés dans les deux scénarios,
# mais le montant Z_t est recalculé sur le stock d'ouverture simulé. Cette
# convention sur stock d'ouverture diffère de l'approximation sur stock moyen
# de R/rentabilite_capital.r ; l'écart est absorbé dans R_t.

branches_pim <- setdiff(nace10$a10, c("L", "O-Q"))
annee_initialisation <- 1995L
annee_fin_pim <- max(annees_tendance)
annees_pim <- seq.int(annee_initialisation, annee_fin_pim)

source_fr <- rc$base_controle |>
  filter(
    geo == "FR", nace_r2 %in% branches_pim,
    year(time) %in% annees_pim) |>
  transmute(
    annee = year(time), time, nace_r2,
    k_observe = k_crc,
    k_ouverture_observe = k_ouverture,
    k_moyen_observe = k_moyen,
    investissement = i_cp,
    ccf_observe = ccf_meur,
    residu_total_observe = residu_stock_flux,
    zeta_observe = prix_stock - 1,
    revalorisation_observe = zeta_observe * k_ouverture_observe,
    residu_observe = residu_total_observe - revalorisation_observe,
    vab = vab_meur,
    d1 = CP_MEUR_D1,
    b2a3n_observe = b2a3n_meur) |>
  arrange(nace_r2, annee)

composition_initiale <- ca$base_a10 |>
  filter(
    geo == "FR", year(time) == annee_initialisation,
    nace_r2 %in% branches_pim) |>
  transmute(
    nace_r2,
    k_initial_composition = k_net,
    s_batiment = 100 * k_batiment / k_net,
    s_machine = 100 * k_machine / k_net,
    s_pi = 100 * k_pi / k_net)

stopifnot(
  nrow(source_fr) == length(annees_pim) * length(branches_pim),
  !anyDuplicated(source_fr[c("annee", "nace_r2")]),
  nrow(composition_initiale) == length(branches_pim),
  !anyNA(source_fr[c(
    "k_observe", "k_ouverture_observe", "k_moyen_observe", "investissement",
    "ccf_observe", "residu_total_observe", "zeta_observe",
    "revalorisation_observe",
    "residu_observe", "vab", "d1", "b2a3n_observe")]),
  !anyNA(composition_initiale[c(
    "s_batiment", "s_machine", "s_pi")]),
  all(source_fr$k_ouverture_observe > 0),
  all(source_fr$k_observe > 0),
  max(abs(
    source_fr$residu_total_observe - source_fr$revalorisation_observe -
      source_fr$residu_observe)) < 1e-6)

# La composition est celle de 1995 dans chaque branche. Elle est constante dans
# le temps et identique dans tous les scénarios : le taux prédit ne dépend donc
# pas du stock simulé. L'effet pays français est absent du modèle estimé hors
# France ; on moyenne les prédictions sur les effets pays estimés, comme dans
# reg_panel_branches_fr. Les effets année restent ceux du panel 1995-2022.
nouvelles_donnees <- source_fr |>
  distinct(annee, nace_r2) |>
  left_join(
    composition_initiale |> select(-k_initial_composition),
    by = "nace_r2") |>
  mutate(
    nace_r2 = factor(nace_r2, levels = levels(donnees_panel_hors_fr$nace_r2)),
    annee_f = factor(annee, levels = levels(donnees_panel_hors_fr$annee_f)),
    geo = factor(
      reg_panel_hors_fr$xlevels$geo[1],
      levels = reg_panel_hors_fr$xlevels$geo))

stopifnot(
  !anyNA(nouvelles_donnees),
  all(annees_pim %in% as.integer(levels(donnees_panel_hors_fr$annee_f))))

X_pim <- matrice_prediction_pays_moyen(reg_panel_hors_fr, nouvelles_donnees)
taux_pim <- nouvelles_donnees |>
  mutate(
    nace_r2 = as.character(nace_r2),
    taux_predit = drop(X_pim %*% coef(reg_panel_hors_fr))) |>
  select(annee, nace_r2, taux_predit)

cellules <- source_fr |>
  left_join(taux_pim, by = c("annee", "nace_r2")) |>
  mutate(taux_observe = ccf_observe / k_observe)

stopifnot(
  !anyNA(cellules$taux_predit),
  all(cellules$taux_predit > -1),
  all(cellules$taux_observe > -1),
  all(cellules$zeta_observe > -1))

# Le premier stock d'ouverture est le stock net publié à la fin de 1994. Aucun
# stock antérieur n'est reconstruit : l'exercice commence donc en 1995, pas à
# l'origine du PIM. Les deux scénarios résolvent simultanément le stock de
# clôture et la CCF, avec respectivement le taux observé et le taux alternatif.
recursion_pim <- function(d, taux) {
  stopifnot(taux %in% names(d))
  d |>
    arrange(nace_r2, annee) |>
    group_by(nace_r2) |>
    group_modify(~{
      n <- nrow(.x)
      k_simule <- numeric(n)
      ccf_simule <- numeric(n)
      revalorisation_simule <- numeric(n)
      k_ouverture <- numeric(n)
      precedent <- .x$k_ouverture_observe[1]
      for (j in seq_len(n)) {
        k_ouverture[j] <- precedent
        taux_courant <- .x[[taux]][j]
        revalorisation_simule[j] <- .x$zeta_observe[j] * precedent
        avant_ccf <- precedent + .x$investissement[j] +
          revalorisation_simule[j] + .x$residu_observe[j]
        k_simule[j] <- avant_ccf / (1 + taux_courant)
        ccf_simule[j] <- taux_courant * k_simule[j]
        precedent <- k_simule[j]
      }
      .x |>
        mutate(
          k_ouverture_simule = k_ouverture,
          k_simule = k_simule,
          ccf_simule = ccf_simule,
          revalorisation_simule = revalorisation_simule,
          zeta_simule = revalorisation_simule / k_ouverture_simule,
          taux_utilise = .x[[taux]])
    }) |>
    ungroup()
}

trajectoires <- bind_rows(
  recursion_pim(cellules, "taux_observe") |>
    mutate(scenario = "Reproduction observée"),
  recursion_pim(cellules, "taux_predit") |>
    mutate(scenario = "Taux alternatif")) |>
  mutate(
    scenario = factor(scenario, c("Reproduction observée", "Taux alternatif")),
    taux_simule = ccf_simule / k_simule,
    k_moyen_simule = (k_ouverture_simule + k_simule) / 2,
    van_observe = vab - ccf_observe,
    van_simule = vab - ccf_simule,
    b1n_simule = van_simule,
    b2a3n_simule = b2a3n_observe + ccf_observe - ccf_simule,
    r_b2a3n_observe = b2a3n_observe / k_moyen_observe,
    r_b2a3n_simule = b2a3n_simule / k_moyen_simule,
    ecart_rendement = r_b2a3n_simule - r_b2a3n_observe,
    d1_van_observe = d1 / van_observe,
    d1_van_simule = d1 / van_simule)

# Contrôle de validation : en réintroduisant le taux, la CCF, la revalorisation
# et le résidu observés, la récursion doit retrouver exactement les publications.
controle_observation <- trajectoires |>
  filter(scenario == "Reproduction observée")
stopifnot(
  max(abs(controle_observation$k_simule - controle_observation$k_observe)) < 1e-6,
  max(abs(controle_observation$ccf_simule - controle_observation$ccf_observe)) < 1e-6,
  max(abs(controle_observation$revalorisation_simule -
          controle_observation$revalorisation_observe)) < 1e-6,
  max(abs(controle_observation$r_b2a3n_simule -
            controle_observation$r_b2a3n_observe)) < 1e-12,
  all(trajectoires$k_simule > 0),
  all(trajectoires$ccf_simule > 0))

controle_identite <- trajectoires |>
  mutate(ecart = abs(
    k_simule - k_ouverture_simule - investissement -
      revalorisation_simule - residu_observe + ccf_simule),
    ecart_zeta = abs(zeta_simule - zeta_observe)) |>
  summarise(
    max_abs = max(ecart),
    max_abs_zeta = max(ecart_zeta),
    .by = scenario)
stopifnot(
  max(controle_identite$max_abs) < 1e-6,
  max(controle_identite$max_abs_zeta) < 1e-12)

# La VAN est la valeur ajoutée brute moins la CCF. Dans le scénario alternatif,
# la VAB et D1 sont conservés observés : seul le dénominateur est recalculé.
controle_van <- trajectoires |>
  mutate(
    ecart_observe = abs(van_observe - (vab - ccf_observe)),
    ecart_simule = abs(van_simule - (vab - ccf_simule)),
    ecart_b1n = abs(b1n_simule - van_simule)) |>
  summarise(
    max_abs = max(c(ecart_observe, ecart_simule, ecart_b1n)),
    .by = scenario)
stopifnot(
  max(controle_van$max_abs) < 1e-6,
  all(trajectoires$van_observe > 0),
  all(trajectoires$van_simule > 0))

agrege <- trajectoires |>
  summarise(
    across(c(
      k_observe, k_moyen_observe, ccf_observe, investissement,
      revalorisation_observe, revalorisation_simule, residu_observe,
      k_ouverture_simule, k_moyen_simule, k_simule, ccf_simule, vab, d1,
      van_observe, van_simule, b1n_simule,
      b2a3n_observe, b2a3n_simule), sum),
    .by = c(annee, time, scenario)) |>
  mutate(
    taux_simule = ccf_simule / k_simule,
    taux_observe = ccf_observe / k_observe,
    ccf_vab_observe = ccf_observe / vab,
    ccf_vab_simule = ccf_simule / vab,
    r_b2a3n_observe = b2a3n_observe / k_moyen_observe,
    r_b2a3n_simule = b2a3n_simule / k_moyen_simule,
    ecart_rendement = r_b2a3n_simule - r_b2a3n_observe,
    d1_van_observe = d1 / van_observe,
    d1_van_simule = d1 / van_simule,
    ecart_d1_van = d1_van_simule - d1_van_observe)

# Le rendement observé agrégé doit être identique à celui du chapitre sur la
# rentabilité : même numérateur B2A3N, même stock net moyen et ratios de sommes.
controle_rendement <- agrege |>
  filter(scenario == "Reproduction observée") |>
  select(time, r_b2a3n_observe) |>
  inner_join(
    rc$pays_ensemble |>
      filter(geo == "FR") |>
      select(time, r_reference = r_b2a3n),
    by = "time")
stopifnot(
  nrow(controle_rendement) == length(annees_pim),
  max(abs(controle_rendement$r_b2a3n_observe -
            controle_rendement$r_reference)) < 1e-12)

# Les ratios agrégés sont des rapports de sommes, pas des moyennes de ratios.
# Le contrôle refait une agrégation indépendante depuis les cellules.
controle_d1_van <- trajectoires |>
  summarise(
    d1_controle = sum(d1),
    van_observe_controle = sum(van_observe),
    van_simule_controle = sum(van_simule),
    .by = c(annee, scenario)) |>
  inner_join(
    agrege |>
      select(annee, scenario, d1_van_observe, d1_van_simule, ecart_d1_van),
    by = c("annee", "scenario")) |>
  mutate(
    ecart_observe = abs(
      d1_van_observe - d1_controle / van_observe_controle),
    ecart_simule = abs(
      d1_van_simule - d1_controle / van_simule_controle),
    ecart_ecart = abs(
      ecart_d1_van - (d1_van_simule - d1_van_observe))) |>
  summarise(
    n = n(),
    max_abs = max(c(ecart_observe, ecart_simule, ecart_ecart)))
stopifnot(
  controle_d1_van$n == 2 * length(annees_pim),
  controle_d1_van$max_abs < 1e-12)

points_reperes <- agrege |>
  filter(annee %in% c(1995L, 2008L, 2019L, annee_fin_pim))

return(list(
  cellules = cellules,
  trajectoires = trajectoires,
  agrege = agrege,
  points_reperes = points_reperes,
  composition_initiale = composition_initiale,
  controle_identite = controle_identite,
  controle_van = controle_van,
  controle_d1_van = controle_d1_van,
  controle_observation = tibble(
    ecart_stock_max = max(abs(
      controle_observation$k_simule - controle_observation$k_observe)),
    ecart_ccf_max = max(abs(
      controle_observation$ccf_simule - controle_observation$ccf_observe)),
    ecart_revalorisation_max = max(abs(
      controle_observation$revalorisation_simule -
        controle_observation$revalorisation_observe))),
  controle_rendement = tibble(
    ecart_max = max(abs(
      controle_rendement$r_b2a3n_observe - controle_rendement$r_reference))),
  parametres = list(
    branches = branches_pim,
    annees = annees_pim,
    annee_initialisation = annee_initialisation,
    annee_fin = annee_fin_pim,
    convention = "CCF = taux × stock de clôture simulé ; Z = (prix CRC/PYR - 1) × stock d'ouverture simulé ; investissement, taux de réévaluation et résidu hors revalorisation observés",
    composition = "Parts d'actifs de 1995, constantes par branche",
    prediction = "Panel hors France, effets pays moyennés, effets branche et année conservés")))
