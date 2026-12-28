# Décomposition de l'écart de CCF/VAB en structure, taux de CCF et intensité capitalistique (A10).
# Chargé avec source() depuis R/setup_capital.r ; suppose que R/setup.r a été exécuté
# (ccf_src, nace10, pays, periodes_k, an_k) et que `ca` contient le résultat de R/capital_a10.r.
#
# Pour une branche i, rho = CCF/VAB = tau x kappa avec tau = CCF/K (taux de CCF) et kappa = K/VAB
# (intensité capitalistique). L'écart à la référence se scinde sans terme croisé :
#   rho_c - rho_r = (tau_c - tau_r) x kappa_moy + tau_moy x (kappa_c - kappa_r)
# où tau_moy et kappa_moy sont les moyennes du pays et de la référence. L'écart total du ratio agrégé
# s'écrit alors : structure + effet taux + effet intensité, avec les mêmes poids que la décomposition
# structure / intra-branche de la CCF.

# branches exclues, comme pour tbl-decomp : L (immobilier) et O-Q (non marchand)
hors10_k <- c("L", "O-Q")

# classes d'actifs de la ventilation du stock : bâtiments (hors logements), machines, propriété intellectuelle ;
# « autres » est le solde du stock net (logements hors L, ressources biologiques cultivées, et les classes
# non publiées par certains pays dans certaines branches)
classes_k <- c("k_batiment", "k_machine", "k_pi", "k_autres")
classes_lib <- c(
  k_batiment = "Autres bâtiments et ouvrages", k_machine = "Machines et équipements",
  k_pi = "Propriété intellectuelle", k_autres = "Autres actifs")

# coupe : une année, ou moyenne 2008-2018. Pour la moyenne, on moyenne les niveaux (VAB, CCF, stock)
# sur les années où les trois sont publiés (au moins 6 sur 11) et on forme les ratios ensuite,
# de sorte que rho = tau x kappa reste exact.
coupe_niveaux <- function(df, p, annees_min = 6) {
  d <- df |> drop_na(vab, ccf, k_net)
  if (p != "2008-2018") return(d |> filter(year(time) == as.integer(p)))
  d |>
    filter(year(time) %in% 2008:2018) |>
    group_by(geo, nace_r2) |>
    summarise(n_ans = n(), across(c(vab, ccf, k_net, any_of(c(classes_k, "cl_ok"))), mean), .groups = "drop") |>
    filter(n_ans >= annees_min)
}

decompose_k <- function(p, ref = "EU27_2020") {
  d <- ca$base_a10 |>
    filter(nace_r2 %in% nace10$a10, !nace_r2 %in% hors10_k) |>
    mutate(
      cl_ok = as.numeric(!is.na(k_batiment) & !is.na(k_machine) & !is.na(k_pi)),
      across(c(k_batiment, k_machine, k_pi), \(x) replace_na(x, 0)),
      k_autres = k_net - k_batiment - k_machine - k_pi) |>
    coupe_niveaux(p) |>
    filter(vab > 0, k_net > 0) |>
    mutate(rho = ccf / vab, tau = ccf / k_net, kappa = k_net / vab)

  # branches communes au pays et à la référence : on garde les pays pour lesquels les 8 branches sont publiées
  n_br <- length(setdiff(nace10$a10, hors10_k))
  complets <- d |> summarise(n = n_distinct(nace_r2), .by = geo) |> filter(n == n_br) |> pull(geo)

  r <- d |>
    filter(geo == ref) |>
    mutate(w_r = vab / sum(vab), rho_r = rho, tau_r = tau, kappa_r = kappa) |>
    select(nace_r2, w_r, rho_r, tau_r, kappa_r)

  br <- d |>
    filter(geo %in% setdiff(intersect(complets, pays), ref)) |>
    group_by(geo) |>
    mutate(w = vab / sum(vab)) |>
    ungroup() |>
    left_join(r, by = "nace_r2") |>
    mutate(
      structure = (w - w_r) * rho_r,
      d_tau = w * (tau - tau_r) * (kappa + kappa_r) / 2,
      d_kappa = w * (tau + tau_r) / 2 * (kappa - kappa_r),
      intra = w * (rho - rho_r))

  pays_dec <- br |>
    summarise(
      ratio = sum(w * rho), ratio_r = sum(w_r * rho_r),
      structure = sum(structure), intra = sum(intra),
      effet_taux = sum(d_tau), effet_intensite = sum(d_kappa),
      .by = geo) |>
    mutate(ecart = ratio - ratio_r) |>
    arrange(desc(ecart))

  # écart d'intensité capitalistique agrégée (stock net / VAB sur le périmètre) ventilé par classe d'actifs :
  # contribution de la classe a = somme_i w_i K_ia/VAB_i, pays moins référence. Les classes somment au total.
  # Référence : pool des pays dont les classes (bâtiments, machines, propriété intellectuelle) sont publiées
  # dans toutes les branches du périmètre (l'agrégat UE27 d'Eurostat n'a pas ces classes pour B-E et M_N).
  pool_cl <- d |>
    filter(geo %in% intersect(complets, pays)) |>
    summarise(ok = all(cl_ok == 1), .by = geo) |>
    filter(ok) |>
    pull(geo)
  r_cl <- d |>
    filter(geo %in% pool_cl) |>
    summarise(vab = sum(vab), across(c(k_net, all_of(classes_k)), sum), .by = nace_r2) |>
    mutate(w_r = vab / sum(vab)) |>
    summarise(across(all_of(classes_k), \(x) sum(w_r * x / vab)), kappa_r = sum(w_r * k_net / vab))
  cl <- d |>
    filter(geo %in% intersect(complets, pays)) |>
    group_by(geo) |>
    mutate(w = vab / sum(vab)) |>
    summarise(across(all_of(classes_k), \(x) sum(w * x / vab)), kappa = sum(w * kappa), cl_ok = all(cl_ok == 1)) |>
    mutate(across(all_of(classes_k), \(x) x - r_cl[[cur_column()]]), ecart_kappa = kappa - r_cl$kappa_r)
  ecart_cl <- with(cl, max(abs(ecart_kappa - (k_batiment + k_machine + k_pi + k_autres))))
  stopifnot(ecart_cl < 1e-12)

  # identité : écart = structure + effet taux + effet intensité (à la précision machine)
  ecart_id <- with(pays_dec, max(abs(ecart - (structure + effet_taux + effet_intensite))))
  stopifnot(ecart_id < 1e-12)

  list(pays = pays_dec, branches = br, ref = r, classes = cl, pool_cl = pool_cl, ecart_identite = ecart_id)
}

Dk <- map(periodes_k, decompose_k) |> set_names(periodes_k)

# Séries annuelles sur le périmètre de la décomposition (8 branches A10, hors L et O-Q) :
# rapports de sommes, pour les années où les 8 branches sont publiées avec VAB, CCF et stock.
ts_k <- ca$base_a10 |>
  filter(nace_r2 %in% setdiff(nace10$a10, hors10_k), geo %in% c(pays, "EU27_2020")) |>
  group_by(geo, time) |>
  filter(n() == length(setdiff(nace10$a10, hors10_k)), !if_any(c(vab, ccf, k_net), is.na)) |>
  summarise(across(c(vab, ccf, k_net), sum), .groups = "drop") |>
  mutate(ccf_vab = ccf / vab, taux = ccf / k_net, intensite = k_net / vab)

# Composition du capital et taux de CCF, ensemble de l'économie : part due à la composition en actifs
# lorsque chaque classe est valorisée au taux de CCF français de la même période (source : Insee, Mélodi).
# Hypothèse : les taux de CCF par classe d'actifs sont ceux de la France dans tous les pays.
#   tau_c = somme_a s_ca tau_a(obs) ; composition_c = somme_a (s_ca - s_ra) tau_FR,a ; reste = écart - composition
classes_tot <- c("logement", "batiment", "machine", "pi", "bio")

taux_fr_periode <- function(p) {
  d <- me$fr_actif |> filter(classe %in% classes_tot)
  if (p == "2008-2018") {
    d |> filter(annee %in% 2008:2018) |> summarise(tau_fr = sum(ccf) / sum(k_net), .by = classe)
  } else {
    d |> filter(annee == as.integer(p)) |> transmute(classe, tau_fr = taux)
  }
}

compo_taux <- function(p, ref = "EU27_2020", annees_min = 6) {
  d <- ca$base_a10 |>
    filter(nace_r2 == "TOTAL", geo %in% c(pays, ref)) |>
    drop_na(ccf, k_net, all_of(str_c("k_", classes_tot)))
  d <- if (p == "2008-2018") {
    d |>
      filter(year(time) %in% 2008:2018) |>
      summarise(n_ans = n(), across(c(ccf, k_net, all_of(str_c("k_", classes_tot))), mean), .by = geo) |>
      filter(n_ans >= annees_min)
  } else {
    d |> filter(year(time) == as.integer(p))
  }
  parts <- d |>
    select(geo, ccf, k_net, all_of(str_c("k_", classes_tot))) |>
    pivot_longer(all_of(str_c("k_", classes_tot)), names_to = "classe", names_prefix = "k_", values_to = "k") |>
    mutate(s = k / k_net) |>
    left_join(taux_fr_periode(p), by = "classe")
  stopifnot(parts |> summarise(e = abs(sum(s) - 1), .by = geo) |> pull(e) |> max() < 1e-3)
  attendu <- parts |>
    summarise(tau = first(ccf / k_net), tau_attendu = sum(s * tau_fr), .by = geo)
  r <- attendu |> filter(geo == ref)
  r_parts <- parts |> filter(geo == ref) |> select(classe, s_r = s)
  parts |>
    filter(geo != ref) |>
    left_join(r_parts, by = "classe") |>
    summarise(composition = sum((s - s_r) * tau_fr), tau = first(ccf / k_net), .by = geo) |>
    mutate(
      ecart = tau - r$tau,
      reste = ecart - composition,
      tau_r = r$tau)
}

Ck <- map(periodes_k, compo_taux) |> set_names(periodes_k)

# Effet propre aux branches après contrôle de la composition du stock.
# tau_ci = alpha + gamma_c + beta_i + delta_B s_ci,B + delta_M s_ci,M
#          + delta_PI s_ci,PI + epsilon_ci.
# Les parts sont exprimées en points de pourcentage ; les autres actifs et la
# branche A sont les catégories de référence. Les effets pays gamma_c sont inclus.
# H0 : beta_i = 0 pour toutes les branches. Covariance groupée par pays et tests
# de Student/Fisher avec G - 1 degrés de liberté, où G est le nombre de pays.
# Les 1 % de taux les plus faibles et les plus élevés sont exclus de chaque
# échantillon d'estimation, avec des quantiles propres à chaque période ou année.
# Les cellules exclues restent dans les données sources pour les prédictions
# agrégeant les huit branches françaises.
filtrer_taux_extremes <- function(d, probabilites = c(0.01, 0.99)) {
  bornes <- quantile(d$taux, probabilites, names = FALSE, na.rm = TRUE)
  list(
    data = d |> filter(taux >= bornes[1], taux <= bornes[2]),
    bornes = bornes,
    exclus = d |> filter(taux < bornes[1] | taux > bornes[2]))
}

regression_branches <- function(p) {
  branches_reg <- setdiff(nace10$a10, hors10_k)
  d_source <- Dk[[p]]$branches |>
    filter(cl_ok == 1) |>
    drop_na(ccf, k_net, k_batiment, k_machine, k_pi) |>
    mutate(
      taux = ccf / k_net,
      s_batiment = 100 * k_batiment / k_net,
      s_machine = 100 * k_machine / k_net,
      s_pi = 100 * k_pi / k_net,
      geo = factor(geo),
      nace_r2 = factor(nace_r2, levels = branches_reg))
  filtre <- filtrer_taux_extremes(d_source)
  d <- filtre$data

  m0 <- lm(taux ~ geo + s_batiment + s_machine + s_pi, data = d)
  m1 <- lm(taux ~ geo + nace_r2 + s_batiment + s_machine + s_pi, data = d)
  V <- sandwich::vcovCL(m1, cluster = d$geo, type = "HC1")
  b <- coef(m1)
  es <- sqrt(diag(V))
  df2 <- n_distinct(d$geo) - 1

  coef_tab <- tibble(
    term = names(b), estimate = unname(b), es = unname(es)) |>
    mutate(
      statistic = estimate / es,
      p_value = 2 * pt(-abs(statistic), df = df2),
      bas = estimate - qt(0.975, df2) * es,
      haut = estimate + qt(0.975, df2) * es)

  idx <- grep("^nace_r2", names(b))
  q <- b[idx]
  W <- V[idx, idx, drop = FALSE]
  df1 <- length(idx)
  f_stat <- drop(crossprod(q, solve(W, q))) / df1
  test <- tibble(
    F = f_stat, df1 = df1, df2 = df2,
    p_value = pf(f_stat, df1, df2, lower.tail = FALSE))

  list(
    data = d, data_source = d_source, exclus = filtre$exclus,
    bornes_taux = filtre$bornes,
    m0 = m0, m1 = m1, coef = coef_tab, test = test,
    nobs = nobs(m1), npays = n_distinct(d$geo),
    r2_ajuste_sans = summary(m0)$adj.r.squared,
    r2_ajuste = summary(m1)$adj.r.squared)
}

reg_k <- map(periodes_k, regression_branches) |> set_names(periodes_k)

# Effets pays centrés sur leur moyenne non pondérée dans chaque échantillon.
# Le centrage ne change pas les prédictions ; il rend les effets comparables
# entre périodes malgré le changement de pays de référence ou de composition.
# Pas d'intervalles groupés par pays : chaque effet fixe est propre à un cluster
# et son score groupé est nul. La covariance de modèle reste calculable sous ses
# hypothèses propres, notamment pour le panel où les observations sont répétées.
effets_pays <- function(r) {
  pays_reg <- levels(r$data$geo)
  b <- coef(r$m1)
  effets_bruts <- set_names(c(0, b[str_c("geo", pays_reg[-1])]), pays_reg)
  tibble(
    geo = factor(pays_reg, levels = pays_reg),
    estimate = unname(effets_bruts - mean(effets_bruts)))
}

effets_pays_reg <- map(reg_k, effets_pays) |> set_names(periodes_k)

# Même régression réestimée chaque année pour obtenir le taux ajusté français.
# Le périmètre complet est déterminé avant de retenir les cellules dont les trois
# principales classes d'actifs sont publiées, comme dans regression_branches().
# Les données non filtrées sont conservées pour prédire les huit branches françaises.
donnees_regression_annuelle <- function(annee, filtrer_extremes = TRUE) {
  branches_reg <- setdiff(nace10$a10, hors10_k)
  d <- ca$base_a10 |>
    filter(
      nace_r2 %in% branches_reg, geo %in% pays,
      year(time) == annee) |>
    drop_na(vab, ccf, k_net) |>
    filter(vab > 0, k_net > 0) |>
    mutate(cl_ok = as.numeric(
      !is.na(k_batiment) & !is.na(k_machine) & !is.na(k_pi)))
  complets <- d |>
    summarise(n = n_distinct(nace_r2), .by = geo) |>
    filter(n == length(branches_reg)) |>
    pull(geo)

  d <- d |>
    filter(geo %in% complets, cl_ok == 1) |>
    drop_na(k_batiment, k_machine, k_pi) |>
    mutate(
      taux = ccf / k_net,
      s_batiment = 100 * k_batiment / k_net,
      s_machine = 100 * k_machine / k_net,
      s_pi = 100 * k_pi / k_net,
      geo = factor(geo),
      nace_r2 = factor(nace_r2, levels = branches_reg))
  if (filtrer_extremes) filtrer_taux_extremes(d)$data else d
}

matrice_prediction <- function(m, newdata) {
  model.matrix(
    delete.response(terms(m)), newdata,
    contrasts.arg = m$contrasts, xlev = m$xlevels)
}

# Prédiction avec l'effet pays moyen des pays d'estimation. Comme le modèle est
# linéaire, moyenner les matrices de prédiction revient à moyenner les prédictions.
# Cette convention est invariante au choix du pays de référence des indicatrices.
matrice_prediction_pays_moyen <- function(m, newdata) {
  pays_reg <- m$xlevels$geo
  stopifnot(!is.null(pays_reg), length(pays_reg) >= 2)
  X_pays <- map(pays_reg, \(g) {
    matrice_prediction(
      m,
      newdata |> mutate(geo = factor(g, levels = pays_reg)))
  })
  Reduce(`+`, X_pays) / length(X_pays)
}

# Estimation et erreur standard groupée par pays d'une moyenne de prédictions.
# X contient une ligne par branche française et poids les parts des stocks.
# Les intervalles mesurent l'incertitude des coefficients, conditionnellement
# aux stocks et à la composition observés, pas celle des résidus individuels.
prediction_agregee <- function(m, X, poids, cluster) {
  if (m$rank < length(coef(m)) || n_distinct(cluster) < 2) {
    return(tibble(taux = NA_real_, es = NA_real_, bas = NA_real_, haut = NA_real_))
  }
  a <- as.vector(crossprod(X, poids))
  V <- sandwich::vcovCL(m, cluster = cluster, type = "HC1")
  est <- drop(crossprod(a, coef(m)))
  es <- sqrt(max(0, drop(crossprod(a, V %*% a))))
  ddl <- n_distinct(cluster) - 1
  ic_bas <- 100 * (est - qt(0.975, ddl) * es)
  ic_haut <- 100 * (est + qt(0.975, ddl) * es)
  tibble(
    taux = 100 * est, es = 100 * es,
    bas = ic_bas, haut = ic_haut)
}

# Prédictions par branche française, conservées pour le futur contrefactuel PIM.
# Les taux sont en pourcentage, comme les taux agrégés existants. k_net, ccf_predit
# et les stocks sources sont en millions d'euros (CP_MEUR/CRC_MEUR). Les parts de
# composition restent observées : ces prédictions ne recalculent pas le stock et ne
# doivent donc pas être appliquées récursivement sans nouvelle hypothèse.
prediction_branches_fr <- function(m, X, fr, annee, modele, echantillon) {
  if (nrow(fr) == 0) {
    return(tibble(
      annee = annee, time = as.Date(str_c(annee, "-01-01")),
      modele = modele, echantillon = echantillon,
      nace_r2 = character(), k_net = double(),
      taux_predit = double(), ccf_predit = double()))
  }
  taux <- if (m$rank < length(coef(m))) {
    rep(NA_real_, nrow(fr))
  } else {
    100 * drop(X %*% coef(m))
  }
  tibble(
    annee = annee, time = as.Date(str_c(annee, "-01-01")),
    modele = modele, echantillon = echantillon,
    geo = "FR", nace_r2 = as.character(fr$nace_r2), k_net = fr$k_net,
    stock_observe = TRUE, composition_observee = TRUE,
    taux_predit = taux) |>
    mutate(ccf_predit = k_net * taux_predit / 100)
}

regression_annuelle_fr <- function(annee) {
  d_source <- donnees_regression_annuelle(annee, filtrer_extremes = FALSE)
  filtre <- filtrer_taux_extremes(d_source)
  d <- filtre$data
  fr <- d_source |> filter(geo == "FR")
  resultat <- tibble(
    annee = annee, time = as.Date(str_c(annee, "-01-01")),
    observations = nrow(d), pays = n_distinct(d$geo),
    exclus = nrow(filtre$exclus),
    borne_basse = 100 * filtre$bornes[1], borne_haute = 100 * filtre$bornes[2],
    taux_observe = 100 * sum(fr$ccf) / sum(fr$k_net),
    taux_ajuste = NA_real_, es_ajuste = NA_real_,
    bas_ajuste = NA_real_, haut_ajuste = NA_real_,
    pays_hors_fr = NA_integer_,
    observations_hors_fr = NA_integer_, exclus_hors_fr = NA_integer_,
    borne_basse_hors_fr = NA_real_, borne_haute_hors_fr = NA_real_,
    taux_hors_fr = NA_real_, es_hors_fr = NA_real_,
    bas_hors_fr = NA_real_, haut_hors_fr = NA_real_)
  if (nrow(fr) == 0 || n_distinct(d$geo) < 2) return(resultat)

  poids <- fr$k_net / sum(fr$k_net)

  # Ajustement dans l'échantillon, avec l'effet pays français estimé. La matrice
  # de prédiction reprend les huit branches sources, y compris celles exclues
  # de l'estimation par le filtre sur les taux extrêmes.
  m <- lm(taux ~ geo + nace_r2 + s_batiment + s_machine + s_pi, data = d)
  X <- matrice_prediction(
    m, fr |> mutate(geo = factor("FR", levels = levels(d$geo))))
  dans <- prediction_agregee(m, X, poids, d$geo)
  resultat <- resultat |>
    mutate(
      taux_ajuste = dans$taux, es_ajuste = dans$es,
      bas_ajuste = dans$bas, haut_ajuste = dans$haut)

  # Estimation sans la France, avec ses propres quantiles. Son effet pays
  # n'étant pas identifiable, on moyenne les prédictions obtenues en attribuant
  # successivement à la France chacun des effets pays estimés (poids égaux).
  filtre0 <- d_source |>
    filter(geo != "FR") |>
    mutate(geo = droplevels(geo)) |>
    filtrer_taux_extremes()
  d0 <- filtre0$data
  if (n_distinct(d0$geo) >= 2) {
    resultat <- resultat |>
      mutate(
        pays_hors_fr = n_distinct(d0$geo),
        observations_hors_fr = nrow(d0), exclus_hors_fr = nrow(filtre0$exclus),
        borne_basse_hors_fr = 100 * filtre0$bornes[1],
        borne_haute_hors_fr = 100 * filtre0$bornes[2])
    m0 <- lm(taux ~ geo + nace_r2 + s_batiment + s_machine + s_pi, data = d0)
    X0 <- matrice_prediction_pays_moyen(m0, fr)
    hors <- prediction_agregee(m0, X0, poids, d0$geo)
    resultat <- resultat |>
      mutate(
        taux_hors_fr = hors$taux, es_hors_fr = hors$es,
        bas_hors_fr = hors$bas, haut_hors_fr = hors$haut)
  }
  resultat
}

annees_reg <- ca$base_a10 |>
  filter(geo == "FR", nace_r2 %in% setdiff(nace10$a10, hors10_k)) |>
  distinct(annee = year(time)) |>
  arrange(annee) |>
  pull(annee)
reg_annuel_fr <- map_dfr(annees_reg, regression_annuelle_fr) |>
  mutate(
    ecart = taux_ajuste - taux_observe,
    ecart_hors_fr = taux_hors_fr - taux_observe)

# Rejouer les prédictions sans modifier les objets agrégés utilisés par les
# graphiques existants. Les deux échantillons sont distingués explicitement.
predictions_annuelles_branches_fr <- map_dfr(annees_reg, \(annee) {
  d_source <- donnees_regression_annuelle(annee, filtrer_extremes = FALSE)
  fr <- d_source |> filter(geo == "FR")
  if (nrow(fr) == 0) return(tibble())

  d <- filtrer_taux_extremes(d_source)$data
  bind_rows(
    if (n_distinct(d$geo) >= 2) {
      m <- lm(taux ~ geo + nace_r2 + s_batiment + s_machine + s_pi, data = d)
      X <- matrice_prediction(
        m, fr |> mutate(geo = factor("FR", levels = levels(d$geo))))
      prediction_branches_fr(m, X, fr, annee, "annuel", "france_incluse")
    },
    {
      d0 <- d_source |>
        filter(geo != "FR") |>
        mutate(geo = droplevels(geo)) |>
        filtrer_taux_extremes() |>
        pluck("data")
      if (n_distinct(d0$geo) >= 2) {
        m0 <- lm(taux ~ geo + nace_r2 + s_batiment + s_machine + s_pi, data = d0)
        X0 <- matrice_prediction_pays_moyen(m0, fr)
        prediction_branches_fr(m0, X0, fr, annee, "annuel", "france_exclue")
      }
    })
})

# Extension sur panel annuel : une tendance ne peut pas être identifiée dans les
# coupes transversales de regression_branches(), ni dans la moyenne 2008-2018.
# On empile donc les estimations annuelles, en conservant le filtre des taux
# extrêmes calculé séparément pour chaque année. La période s'arrête en an_k
# pour rester comparable aux coupes transversales et éviter les années incomplètes.
annees_tendance <- annees_reg[annees_reg >= 1995 & annees_reg <= an_k]
annee_debut_tendance <- min(annees_tendance)

donnees_tendance <- map_dfr(annees_tendance, \(a) {
  donnees_regression_annuelle(a) |>
    mutate(annee = a, temps = a - annee_debut_tendance)
}) |>
  mutate(
    geo = factor(geo),
    nace_r2 = factor(nace_r2, levels = setdiff(nace10$a10, hors10_k)))

# Test de Wald avec covariance groupée par pays et loi de Fisher à G - 1 ddl.
wald_tendance <- function(q, W, df2) {
  df1 <- length(q)
  f_stat <- drop(crossprod(q, solve(W, q))) / df1
  tibble(
    F = f_stat, df1 = df1, df2 = df2,
    p_value = pf(f_stat, df1, df2, lower.tail = FALSE))
}

coef_tendance <- function(m, V, termes, df2) {
  crit <- qt(0.975, df2)
  b <- coef(m)
  tibble(
    term = termes,
    estimate = unname(b[termes]),
    es = unname(sqrt(diag(V)[termes]))) |>
    mutate(
      statistic = estimate / es,
      p_value = 2 * pt(-abs(statistic), df = df2),
      bas = estimate - crit * es,
      haut = estimate + crit * es)
}

regression_tendance <- function(d) {
  branches_reg <- levels(d$nace_r2)
  annee_debut <- min(d$annee)
  annee_fin <- max(d$annee)
  d <- d |>
    mutate(
      annee_f = factor(annee),
      geo = relevel(geo, ref = "FR"))
  code_branche <- function(x) str_replace_all(x, "[^A-Za-z0-9]", "_")
  for (i in branches_reg) {
    d[[str_c("pente_", code_branche(i))]] <- if_else(
      d$nace_r2 == i, d$temps, 0)
  }
  termes_pentes <- str_c("pente_", code_branche(branches_reg))
  controles <- c("geo", "nace_r2", "s_batiment", "s_machine", "s_pi")
  # Sans effets année, temps identifie la tendance commune lambda. Dans le
  # second modèle, les huit interactions temps x branche sont simultanément
  # incluses avec les effets de branche : chacune estime une pente absolue.
  m_commune <- lm(
    reformulate(c(controles, "temps"), response = "taux"), data = d)
  m_branches <- lm(
    reformulate(c(controles, termes_pentes), response = "taux"), data = d)
  stopifnot(
    m_commune$rank == length(coef(m_commune)),
    m_branches$rank == length(coef(m_branches)),
    !anyNA(coef(m_commune)), !anyNA(coef(m_branches)))

  df2 <- n_distinct(d$geo) - 1
  V_commune <- sandwich::vcovCL(m_commune, cluster = d$geo, type = "HC1")
  V_branches <- sandwich::vcovCL(m_branches, cluster = d$geo, type = "HC1")
  coef_commune <- coef_tendance(m_commune, V_commune, "temps", df2)
  pentes <- coef_tendance(m_branches, V_branches, termes_pentes, df2) |>
    mutate(branche = branches_reg, .before = term)
  b <- unname(coef(m_branches)[termes_pentes])
  test_nullite <- wald_tendance(
    b, V_branches[termes_pentes, termes_pentes, drop = FALSE], df2)
  # Contrastes lambda_i - lambda_A : la première ligne de A est soustraite
  # aux sept autres pour tester l'égalité des huit pentes.
  A_egalite <- cbind(-1, diag(length(branches_reg) - 1))
  contrastes_egalite <- drop(A_egalite %*% b)
  V_egalite <- A_egalite %*%
    V_branches[termes_pentes, termes_pentes, drop = FALSE] %*% t(A_egalite)
  test_egalite <- wald_tendance(contrastes_egalite, V_egalite, df2)

  # Les effets de branche sont testés dans le modèle à tendance commune.
  termes_branche <- str_c("nace_r2", branches_reg[-1])
  test_branche <- wald_tendance(
    unname(coef(m_commune)[termes_branche]),
    V_commune[termes_branche, termes_branche, drop = FALSE], df2)

  list(
    data = d, m_commune = m_commune, m_branches = m_branches,
    coef_commune = coef_commune, pentes = pentes,
    test_nullite = test_nullite, test_egalite = test_egalite,
    test_branche = test_branche,
    nobs = nobs(m_branches), npays = n_distinct(d$geo),
    nannees = n_distinct(d$annee),
    annee_debut = annee_debut, annee_fin = annee_fin,
    r2_ajuste_commune = summary(m_commune)$adj.r.squared,
    r2_ajuste_branches = summary(m_branches)$adj.r.squared)
}

reg_tendance <- regression_tendance(donnees_tendance)

# Panel avec effets année, distinct des deux modèles de tendance : il sert aux
# effets pays et branche et conserve une spécification flexible dans le temps.
donnees_panel <- donnees_tendance |>
  mutate(
    annee_f = factor(annee),
    geo = relevel(geo, ref = "FR"))
reg_panel <- lm(
  taux ~ geo + nace_r2 + annee_f + s_batiment + s_machine + s_pi,
  data = donnees_panel)
stopifnot(
  reg_panel$rank == length(coef(reg_panel)),
  !anyNA(coef(reg_panel)), nobs(reg_panel) == nrow(donnees_panel))

# Effets pays et branche du panel principal. Les contrastes intègrent le centrage
# des effets pays : la variance de chaque effet centré tient compte de la covariance
# avec les autres pays, pas seulement de la variance de sa variable indicatrice.
# Pour les pays, vcovCL() groupée par pays ne peut pas identifier leur variance
# propre (l'effet fixe est défini au niveau du cluster) ; on groupe donc par
# pays × branche, niveau des effets fixes de la tendance, qui autorise
# hétéroscédasticité et autocorrélation temporelle dans chaque série. La corrélation
# résiduelle moyenne entre branches d'un même pays et d'une même année est faible
# (0,05) ; elle n'est pas prise en compte. Les effets de branche conservent la
# covariance groupée par pays utilisée dans les autres tableaux.
effets_fixes_contrastes <- function(m, prefixe, niveaux, centrer = FALSE,
                                    V = vcov(m), df = df.residual(m)) {
  b <- coef(m)
  termes <- str_c(prefixe, niveaux)
  termes <- set_names(if_else(termes %in% names(b), termes, NA_character_), niveaux)
  A <- matrix(0, nrow = length(niveaux), ncol = length(b),
    dimnames = list(niveaux, names(b)))
  for (i in seq_along(niveaux)) {
    if (!is.na(termes[[i]])) A[i, termes[[i]]] <- 1
  }
  if (centrer) A <- sweep(A, 2, colMeans(A))
  estimate <- drop(A %*% b)
  es <- sqrt(pmax(0, diag(A %*% V %*% t(A))))
  crit <- qt(0.975, df)
  tibble(
    niveau = niveaux,
    estimate = estimate,
    es = es,
    bas = estimate - crit * es,
    haut = estimate + crit * es)
}

V_panel <- sandwich::vcovCL(
  reg_panel, cluster = donnees_panel$geo, type = "HC1")
cellules_panel <- interaction(donnees_panel$geo, donnees_panel$nace_r2, drop = TRUE)
V_panel_cellules <- sandwich::vcovCL(
  reg_panel, cluster = cellules_panel, type = "HC1")
stopifnot(!anyNA(V_panel_cellules))
effets_pays_panel <- effets_fixes_contrastes(
  reg_panel, "geo", levels(donnees_panel$geo), centrer = TRUE,
  V = V_panel_cellules, df = nlevels(cellules_panel) - 1)
# Version MCO conservée pour comparaison (non utilisée dans les graphiques).
effets_pays_panel_mco <- effets_fixes_contrastes(
  reg_panel, "geo", levels(donnees_panel$geo), centrer = TRUE)
effets_branche_panel <- effets_fixes_contrastes(
  reg_panel, "nace_r2", levels(donnees_panel$nace_r2),
  V = V_panel, df = n_distinct(donnees_tendance$geo) - 1)

# Prédiction contrefactuelle de la France avec le modèle de panel principal,
# estimé sans elle. La France est retirée avant le filtre annuel des taux
# extrêmes, comme dans regression_annuelle_fr(). Son effet pays n'étant pas
# identifiable, on retient la moyenne non pondérée des effets pays estimés.
# Les huit branches françaises sources sont prédites, y compris celles exclues
# de l'estimation, puis agrégées avec les stocks nets comme poids.
donnees_panel_hors_fr <- map_dfr(annees_tendance, \(a) {
  d <- donnees_regression_annuelle(a, filtrer_extremes = FALSE) |>
    filter(geo != "FR") |>
    mutate(geo = droplevels(geo))
  filtrer_taux_extremes(d)$data |>
    mutate(annee = a)
}) |>
  mutate(
    geo = factor(geo),
    nace_r2 = factor(nace_r2, levels = setdiff(nace10$a10, hors10_k)),
    annee_f = factor(annee))

reg_panel_hors_fr <- lm(
  taux ~ geo + nace_r2 + annee_f + s_batiment + s_machine + s_pi,
  data = donnees_panel_hors_fr)
stopifnot(
  reg_panel_hors_fr$rank == length(coef(reg_panel_hors_fr)),
  !anyNA(coef(reg_panel_hors_fr)),
  !"FR" %in% levels(donnees_panel_hors_fr$geo))

prediction_panel_hors_fr <- function(m, d, annees, par_branche = FALSE) {
  predictions <- map(annees, \(a) {
    fr <- donnees_regression_annuelle(a, filtrer_extremes = FALSE) |>
      filter(geo == "FR") |>
      mutate(
        nace_r2 = factor(nace_r2, levels = levels(d$nace_r2)),
        annee_f = factor(a, levels = levels(d$annee_f)))
    if (nrow(fr) == 0) {
      if (par_branche) return(tibble())
      return(tibble(
        annee = a, time = as.Date(str_c(a, "-01-01")),
        panel = NA_real_, panel_bas = NA_real_, panel_haut = NA_real_))
    }
    X <- matrice_prediction_pays_moyen(m, fr)
    if (par_branche) {
      return(prediction_branches_fr(
        m, X, fr, a, "panel_effets_fixes", "france_exclue"))
    }
    pred <- prediction_agregee(m, X, fr$k_net / sum(fr$k_net), d$geo)
    tibble(
      annee = a, time = as.Date(str_c(a, "-01-01")),
      panel = pred$taux, panel_bas = pred$bas, panel_haut = pred$haut)
  })
  list_rbind(predictions)
}

reg_panel_fr <- prediction_panel_hors_fr(
  reg_panel_hors_fr, donnees_panel_hors_fr, annees_tendance)
reg_panel_branches_fr <- prediction_panel_hors_fr(
  reg_panel_hors_fr, donnees_panel_hors_fr, annees_tendance, par_branche = TRUE)

# Contrôle : les agrégations branche par branche retrouvent les taux déjà
# affichés, à l'arrondi numérique près. Les stocks observés restent les poids.
controle_prediction_annuelle <- predictions_annuelles_branches_fr |>
  filter(!is.na(taux_predit)) |>
  summarise(taux = sum(ccf_predit) / sum(k_net) * 100,
            .by = c(annee, modele, echantillon)) |>
  inner_join(
    reg_annuel_fr |>
      select(annee, france_incluse = taux_ajuste, france_exclue = taux_hors_fr) |>
      pivot_longer(-annee, names_to = "echantillon", values_to = "aggregate"),
    by = c("annee", "echantillon")) |>
  mutate(ecart = taux - aggregate)
stopifnot(all(abs(controle_prediction_annuelle$ecart) < 1e-8, na.rm = TRUE))

controle_prediction_panel <- reg_panel_branches_fr |>
  filter(!is.na(taux_predit)) |>
  summarise(taux = sum(ccf_predit) / sum(k_net) * 100, .by = annee) |>
  inner_join(reg_panel_fr |> select(annee, aggregate = panel), by = "annee") |>
  mutate(ecart = taux - aggregate)
stopifnot(all(abs(controle_prediction_panel$ecart) < 1e-8, na.rm = TRUE))

# Robustesse : effets fixes pays x branche et année. Les effets année absorbent
# la tendance commune ; seules les différences de pente par rapport à la branche
# A sont identifiées. Les indicateurs de tendance évitent les noms de coefficients
# contenant les tirets des branches B-E, G-I et R-U.
regression_tendance_effets_fixes <- function(d) {
  branches_reg <- levels(d$nace_r2)
  code_branche <- function(x) str_replace_all(x, "[^A-Za-z0-9]", "_")
  d <- d |>
    mutate(
      cellule = interaction(geo, nace_r2, drop = TRUE, sep = " / "),
      annee_f = factor(annee))
  for (i in branches_reg[-1]) {
    d[[str_c("pente_", code_branche(i))]] <- if_else(
      d$nace_r2 == i, d$temps, 0)
  }
  termes_pentes <- str_c("pente_", code_branche(branches_reg[-1]))
  m <- lm(
    reformulate(
      c("cellule", "annee_f", "s_batiment", "s_machine", "s_pi", termes_pentes),
      response = "taux"),
    data = d)
  stopifnot(
    m$rank == length(coef(m)), !anyNA(coef(m)), nobs(m) == nrow(d))

  V <- sandwich::vcovCL(m, cluster = d$geo, type = "HC1")
  df2 <- n_distinct(d$geo) - 1
  crit <- qt(0.975, df2)
  b <- coef(m)
  contrastes <- tibble(
    branche = branches_reg[-1],
    term = termes_pentes,
    estimate = unname(b[termes_pentes]),
    es = unname(sqrt(diag(V)[termes_pentes]))) |>
    mutate(
      statistic = estimate / es,
      p_value = 2 * pt(-abs(statistic), df = df2),
      bas = estimate - crit * es,
      haut = estimate + crit * es)
  test_egalite <- wald_tendance(
    unname(b[termes_pentes]),
    V[termes_pentes, termes_pentes, drop = FALSE], df2)

  list(
    data = d, m = m, contrastes = contrastes, test_egalite = test_egalite,
    nobs = nobs(m), npays = n_distinct(d$geo),
    ncellules = n_distinct(d$cellule), nannees = n_distinct(d$annee),
    annee_debut = min(d$annee), annee_fin = max(d$annee),
    r2_ajuste = summary(m)$adj.r.squared)
}

reg_tendance_fe <- regression_tendance_effets_fixes(donnees_tendance)
