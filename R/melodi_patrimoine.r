library(tidyverse)
library(ofce)

# Insee, Mélodi : jeu de données DD_CNA_PATRIMOINE_BRANCHES (comptes de patrimoine par branches,
# comptes nationaux annuels base 2020). France entière, millions d'euros, 1959-2025.
# STO : LE = stock de clôture (PRICES U = coût de remplacement), P51C = CCF (PRICES V = prix courants).
# Le CCF par type d'actif n'existe que pour l'ensemble de l'économie (ACTIVITY = "_T").
# UNIT_MEASURE = XDC désigne ici explicitement les euros et UNIT_MULT = 6 les millions :
# ces métadonnées sont validées avant tout calcul, plutôt que supposées dans un commentaire.
# Toutes les valeurs monétaires conservées dans les objets retournés sont en millions d'euros.

url <- "https://api.insee.fr/melodi/file/DD_CNA_PATRIMOINE_BRANCHES/DD_CNA_PATRIMOINE_BRANCHES_CSV_FR"
zip_f <- tempfile(fileext = ".zip")
download.file(url, zip_f, mode = "wb", quiet = TRUE)
csv_f <- unzip(zip_f, files = "DD_CNA_PATRIMOINE_BRANCHES_data.csv", exdir = tempdir())

mel <- read_delim(
  csv_f, delim = ";", show_col_types = FALSE,
  col_select = c(ACTIVITY, INSTR_ASSET, PRICES, STO, ACCOUNTING_ENTRY,
                 UNIT_MEASURE, UNIT_MULT, TIME_PERIOD, OBS_VALUE),
  col_types = cols(.default = col_character(), TIME_PERIOD = col_integer(),
                   UNIT_MULT = col_integer(), OBS_VALUE = col_double()),
  locale = locale(decimal_mark = ".")) |>
  drop_na(OBS_VALUE) |>
  filter(
    (STO == "LE" & PRICES == "U") | (STO == "P51C" & PRICES == "V"))

stopifnot(
  !anyNA(mel$UNIT_MEASURE), !anyNA(mel$UNIT_MULT),
  all(mel$UNIT_MEASURE == "XDC"),
  all(mel$UNIT_MULT == 6L))

mel <- mel |>
  # Conserver explicitement les millions d'euros dans toutes les tables en aval.
  mutate(valeur_meur = OBS_VALUE * 10^(UNIT_MULT - 6L)) |>
  # des observations apparaissent en double : on garde une seule ligne par clé
  distinct(ACTIVITY, INSTR_ASSET, STO, TIME_PERIOD, valeur_meur) |>
  rename(branche = ACTIVITY, actif = INSTR_ASSET, annee = TIME_PERIOD,
         valeur = valeur_meur, sto = STO)

# Classes d'actifs : le CCF est codé sans suffixe (N111), les stocks nets avec (N111N)
# machines = N113 (machines et équipements) + N114 (systèmes d'armes) = N11M
classes <- tribble(
  ~classe,      ~actif_ccf, ~actif_k,
  "total",      "N11",      "N11N",
  "logement",   "N111",     "N111N",
  "batiment",   "N112",     "N112N",
  "machine",    "N11M",     "N11MN",
  "pi",         "N117",     "N117N",
  "bio",        "N115",     "N115N")

# N11M n'est pas publié pour le CCF : somme de N113 et N114
ccf_actif <- mel |>
  filter(sto == "P51C", branche == "_T") |>
  select(actif, annee, valeur) |>
  pivot_wider(names_from = actif, values_from = valeur) |>
  mutate(N11M = N113 + N114) |>
  pivot_longer(-annee, names_to = "actif_ccf", values_to = "ccf") |>
  inner_join(classes, by = "actif_ccf")

k_actif <- mel |>
  filter(sto == "LE", branche == "_T", actif %in% classes$actif_k) |>
  select(actif_k = actif, annee, k_net = valeur)

fr_actif <- ccf_actif |>
  inner_join(k_actif, by = c("actif_k", "annee")) |>
  mutate(taux = ccf / k_net) |>
  select(classe, annee, ccf, k_net, taux) |>
  arrange(classe, annee)

# Contrôle : somme des classes = total, pour le CCF et pour le stock
ctrl <- fr_actif |>
  select(classe, annee, ccf, k_net) |>
  pivot_wider(names_from = classe, values_from = c(ccf, k_net)) |>
  mutate(
    ecart_ccf = abs(ccf_logement + ccf_batiment + ccf_machine + ccf_pi + ccf_bio - ccf_total) / ccf_total,
    ecart_k = abs(k_net_logement + k_net_batiment + k_net_machine + k_net_pi + k_net_bio - k_net_total) / k_net_total) |>
  summarize(across(c(ecart_ccf, ecart_k), list(max = max, med = median)))

# Branches A10 : stock net total et CCF (tous actifs), pour la réconciliation avec Eurostat
a10_codes <- c(A = "A", BTE = "B-E", F = "F", GTI = "G-I", J = "J", K = "K", L = "L", M_N = "M_N", OTQ = "O-Q", RTU = "R-U", `_T` = "TOTAL")

fr_a10 <- mel |>
  filter(branche %in% names(a10_codes)) |>
  filter((sto == "LE" & actif == "N11N") | (sto == "P51C" & actif %in% c("N11", "_Z"))) |>
  mutate(nace_r2 = a10_codes[branche], var = if_else(sto == "LE", "k_net", "ccf")) |>
  # pour le CCF : N11 si disponible, sinon _Z (tous actifs)
  arrange(nace_r2, var, annee, actif) |>
  distinct(nace_r2, var, annee, .keep_all = TRUE) |>
  select(nace_r2, annee, var, valeur) |>
  pivot_wider(names_from = var, values_from = valeur)

return(list(fr_actif = fr_actif, controles = ctrl, fr_a10 = fr_a10, classes = classes))
