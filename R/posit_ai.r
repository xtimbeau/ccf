library(tidyverse)
library(jsonlite)

# Relevé des consommations Posit Assistant à partir des journaux locaux.
#
# Le script ne retourne que des agrégats techniques : les prompts, réponses et
# contenus d'outils ne sont pas présents dans les tables retournées, donc pas
# dans le cache source_data(). Seuls les chemins de fichiers du projet sont
# agrégés pour les outils edit/write.
#
# Paramètres disponibles via source_data("posit_ai.r", args = list(...)) :
#   chemins_projet : chemins associés au projet, dans l'ordre de présentation ;
#   racine_posit   : dossier des workspaces Posit Assistant ;
#   exclure        : identifiants de conversation à exclure (notamment celle
#                    qui produit l'annexe) ;
#   exclure_running : si TRUE, exclure aussi toutes les conversations marquées
#                    "running" dans execution-state.json (FALSE par défaut) ;
#   libelles_conversations : vecteur nommé id = libellé court pour les tableaux ;
#   taux_eur_usd   : dollars pour un euro (1,1 signifie 1 € = 1,10 $) ;
#   majoration_positai : majoration appliquée aux appels providerId = positai ;
#   majoration_defaut  : majoration appliquée si providerId est absent.
#
# Nettoyage des appels modèle, dans chaque conversation :
#   1. conserver les lignes avec usage et requestStartedAt non nul ;
#   2. exclure ainsi les ajustements de totalTokens sans horodatage de requête ;
#   3. retirer les doublons stricts (modèle, horodatages et usage identiques).
#
# Pour Mistral, le SDK AI mappe prompt_tokens - cached_tokens dans le champ
# normalisé cacheWriteTokens, avec un vrai cacheWrite indéfini. Ce champ est
# donc reclassé en entrée standard, sans frais d'écriture de cache. Source :
# https://raw.githubusercontent.com/vercel/ai/main/packages/mistral/src/convert-mistral-usage.ts
#
# Les événements classifier, keepalive et webfetch de usage-events.jsonl ne
# sont pas ajoutés aux appels modèle ni aux appels d'outils. Les appels
# d'outils sont les contenus tool-call des lm-messages.jsonl, sous-agents inclus.

params <- if (exists("args", inherits = FALSE) && is.list(args)) args else list()
chemins_projet <- params$chemins_projet %||% character()
if (!length(chemins_projet)) {
  stop("Renseigner args$chemins_projet avec les chemins Posit du projet.")
}
racine_posit <- params$racine_posit %||% path.expand("~/.posit/assistant/workspaces")
exclure <- params$exclure %||% character()
exclure_running <- params$exclure_running %||% FALSE
libelles_conversations <- params$libelles_conversations %||%
  setNames(character(), character())
taux_eur_usd <- params$taux_eur_usd %||% 1.1
majoration_positai <- params$majoration_positai %||% 0.10
majoration_defaut <- params$majoration_defaut %||% 0

libre_json <- function(path) {
  jsonlite::read_json(path, simplifyVector = FALSE)
}

lire_jsonl <- function(path) {
  if (!file.exists(path)) return(list())
  lignes <- readLines(path, warn = FALSE, encoding = "UTF-8")
  lignes <- lignes[nzchar(trimws(lignes))]
  if (!length(lignes)) return(list())
  jsonlite::fromJSON(
    paste0("[", paste(lignes, collapse = ","), "]"),
    simplifyVector = FALSE, flatten = FALSE)
}

champ <- function(x, ...) {
  for (nom in c(...)) {
    if (is.null(x) || !is.list(x) || is.null(x[[nom]])) return(NULL)
    x <- x[[nom]]
  }
  x
}

numerique <- function(x, defaut = 0) {
  if (is.null(x) || !length(x)) return(defaut)
  valeur <- suppressWarnings(as.numeric(x[[1]]))
  if (!length(valeur) || is.na(valeur)) defaut else valeur
}

texte <- function(x) {
  if (is.null(x) || !length(x) || is.list(x)) return(NA_character_)
  as.character(x[[1]])
}

premier_texte <- function(...) {
  for (x in list(...)) {
    valeur <- texte(x)
    if (!is.na(valeur) && nzchar(valeur)) return(valeur)
  }
  NA_character_
}

horodatage_ms <- function(x) {
  valeur <- numerique(x, NA_real_)
  as.POSIXct(valeur / 1000, origin = "1970-01-01", tz = "UTC")
}

contenus <- function(message) {
  x <- champ(message, "content")
  if (is.list(x) && !is.null(names(x))) return(list(x))
  if (is.list(x)) return(x)
  list()
}

# Extrait uniquement les métadonnées d'usage, jamais message$content.
extraire_appel <- function(ligne, chemin_projet, perimetre, conversation_id,
                           sous_agent = FALSE) {
  p <- champ(ligne, "message", "providerOptions", "providerMetadata", "positai")
  usage <- champ(p, "usage")
  if (is.null(p) || is.null(usage)) return(NULL)

  tibble(
    chemin_projet = chemin_projet,
    perimetre = perimetre,
    conversation_id = conversation_id,
    sous_agent = sous_agent,
    modele_id = texte(p$modelId),
    modele = premier_texte(p$modelName, p$modelId),
    provider_id = texte(p$providerId),
    provider = texte(p$providerName),
    timestamp = numerique(p$timestamp, NA_real_),
    request_started_at = numerique(p$requestStartedAt, NA_real_),
    response_started_at = numerique(p$responseStartedAt, NA_real_),
    response_completed_at = numerique(p$responseCompletedAt, NA_real_),
    input_tokens = numerique(usage$inputTokens),
    output_tokens = numerique(usage$outputTokens),
    total_tokens = numerique(usage$totalTokens),
    cache_write_tokens = numerique(usage$cacheWriteTokens),
    cache_read_tokens = numerique(usage$cacheReadTokens),
    cache_write_5m_tokens = numerique(usage$cacheWrite5mTokens),
    cache_write_1h_tokens = numerique(usage$cacheWrite1hTokens)
  )
}

extraire_appels <- function(lignes, ...) {
  rows <- lapply(lignes, extraire_appel, ...)
  rows <- rows[!vapply(rows, is.null, logical(1))]
  list_rbind(rows)
}

# Compte les tool-call sans conserver leurs identifiants, noms ou arguments.
compter_outils <- function(lignes) {
  somme <- 0
  for (ligne in lignes) {
    if (!identical(texte(champ(ligne, "message", "role")), "assistant")) next
    somme <- somme + sum(vapply(
      contenus(champ(ligne, "message")),
      function(x) identical(texte(champ(x, "type")), "tool-call"),
      logical(1)
    ))
  }
  somme
}

# Seuls les chemins des fichiers du projet sont retournés. Les contenus
# old_string/new_string/content des outils ne sont jamais copiés dans le résultat.
extraire_fichiers_modifies <- function(lignes, chemin_projet) {
  chemins <- character()
  for (ligne in lignes) {
    if (!identical(texte(champ(ligne, "message", "role")), "assistant")) next
    for (x in contenus(champ(ligne, "message"))) {
      if (!identical(texte(champ(x, "type")), "tool-call") ||
          !texte(champ(x, "toolName")) %in% c("edit", "write")) next
      chemin <- texte(champ(x, "input", "file_path"))
      if (is.na(chemin)) next
      if (!grepl("^/", chemin)) chemin <- file.path(chemin_projet, chemin)
      chemins <- c(chemins, chemin)
    }
  }
  if (!length(chemins)) return(character())
  chemins <- suppressWarnings(normalizePath(chemins, mustWork = FALSE))
  racine <- suppressWarnings(normalizePath(chemin_projet, mustWork = FALSE))
  prefixe <- paste0(sub("/$", "", racine), .Platform$file.sep)
  chemins <- chemins[startsWith(chemins, prefixe)]
  substring(chemins, nchar(prefixe) + 1)
}

table_fichiers <- function(lignes, chemin_projet, perimetre,
                           conversation_id, sous_agent) {
  fichiers <- extraire_fichiers_modifies(lignes, chemin_projet)
  if (!length(fichiers)) return(NULL)
  tibble(
    chemin_projet = chemin_projet,
    perimetre = perimetre,
    conversation_id = conversation_id,
    sous_agent = sous_agent,
    fichier = fichiers)
}

compter_auxiliaires <- function(path, chemin_projet, perimetre, conversation_id) {
  evenements <- lire_jsonl(path)
  if (!length(evenements)) return(NULL)
  kinds <- vapply(evenements, function(x) texte(x$kind), character(1))
  tibble(kind = kinds) |>
    count(kind, name = "evenements") |>
    mutate(
      chemin_projet = chemin_projet,
      perimetre = perimetre,
      conversation_id = conversation_id,
      .before = 1)
}

espaces <- list.dirs(racine_posit, recursive = FALSE, full.names = TRUE)
conversations <- list()
appels_retenus <- list()
fichiers <- list()
auxiliaires <- list()
running_tous <- character()
espaces_trouves <- 0

for (i in seq_along(chemins_projet)) {
  chemin_projet <- chemins_projet[[i]]
  perimetre <- case_when(
    i == 1 ~ "chemin_actuel",
    i == 2 ~ "ancien_chemin",
    .default = paste0("chemin_", i))
  workspace <- NULL

  for (d in espaces) {
    meta_path <- file.path(d, "workspace.json")
    if (!file.exists(meta_path)) next
    meta <- libre_json(meta_path)
    if (identical(texte(meta$path), chemin_projet)) {
      workspace <- d
      break
    }
  }
  if (is.null(workspace)) {
    warning("Aucun espace Posit Assistant trouvé pour ", chemin_projet)
    next
  }
  espaces_trouves <- espaces_trouves + 1

  index <- libre_json(file.path(workspace, "index.json"))
  execution_path <- file.path(workspace, "execution-state.json")
  running <- if (file.exists(execution_path)) {
    names(champ(libre_json(execution_path), "running"))
  } else character()
  if (is.null(running)) running <- character()
  running_tous <- union(running_tous, running)
  ids_exclus <- unique(c(if (exclure_running) running else character(), exclure))

  for (conv in index$conversations) {
    conversation_id <- texte(conv$id)
    if (conversation_id %in% ids_exclus) next
    dossier <- file.path(workspace, conversation_id)
    lm_path <- file.path(dossier, "lm-messages.jsonl")
    ui_path <- file.path(dossier, "ui-messages.jsonl")
    if (!file.exists(lm_path)) next

    lm <- lire_jsonl(lm_path)
    ui <- lire_jsonl(ui_path)
    principaux <- extraire_appels(
      lm, chemin_projet, perimetre, conversation_id, FALSE)

    sub_paths <- list.files(
      file.path(dossier, "subagents"), pattern = "^lm-messages[.]jsonl$",
      recursive = TRUE, full.names = TRUE)
    sub_lm <- lapply(sub_paths, lire_jsonl)
    sous_agents <- list()
    for (j in seq_along(sub_lm)) {
      x <- extraire_appels(
        sub_lm[[j]], chemin_projet, perimetre, conversation_id, TRUE)
      if (nrow(x)) sous_agents <- c(sous_agents, list(x))
    }
    sous_agents <- list_rbind(sous_agents)
    outils_sub <- sum(vapply(sub_lm, compter_outils, numeric(1)))

    brut <- bind_rows(principaux, sous_agents)
    if (nrow(brut)) {
      candidats <- brut |>
        filter(!is.na(request_started_at), request_started_at > 0)
      cles <- c(
        "modele_id", "provider_id", "timestamp", "request_started_at",
        "response_started_at", "response_completed_at", "input_tokens",
        "output_tokens", "total_tokens", "cache_write_tokens",
        "cache_read_tokens", "cache_write_5m_tokens", "cache_write_1h_tokens")
      retenus <- candidats |>
        distinct(pick(all_of(cles)), sous_agent, .keep_all = TRUE)
      appels_retenus <- c(appels_retenus, list(retenus))
    } else {
      candidats <- brut
      retenus <- brut
    }

    conversations <- c(conversations, list(tibble(
      chemin_projet = chemin_projet,
      perimetre = perimetre,
      conversation_id = conversation_id,
      created_utc = horodatage_ms(conv$timestamp),
      last_activity_utc = horodatage_ms(conv$lastActivityAt),
      messages_utilisateur = sum(vapply(ui,
        function(x) identical(texte(x$role), "user"), logical(1))),
      appels_principaux = sum(!retenus$sous_agent),
      sous_agents = length(sub_paths),
      appels_sous_agents = sum(retenus$sous_agent),
      appels_outils_principaux = compter_outils(lm),
      appels_outils_sous_agents = outils_sub,
      ajustements_exclus = nrow(brut) - nrow(candidats),
      doublons_exclus = nrow(candidats) - nrow(retenus)
    )))

    fichiers <- c(fichiers, list(
      table_fichiers(lm, chemin_projet, perimetre, conversation_id, FALSE),
      map(sub_lm, table_fichiers, chemin_projet, perimetre,
        conversation_id, TRUE) |> list_rbind()))
    auxiliaires <- c(auxiliaires, list(compter_auxiliaires(
      file.path(dossier, "usage-events.jsonl"),
      chemin_projet, perimetre, conversation_id)))
  }
}

if (!espaces_trouves || !length(conversations)) {
  stop("Aucun journal Posit Assistant exploitable pour les chemins demandés.")
}

if (!length(appels_retenus)) {
  stop("Aucun appel modèle avec usage exploitable dans les conversations retenues.")
}
appels <- list_rbind(appels_retenus)
conversations <- list_rbind(conversations) |>
  mutate(
    appels_outils = appels_outils_principaux + appels_outils_sous_agents,
    appels_modele = appels_principaux + appels_sous_agents) |>
  select(-appels_outils_principaux, -appels_outils_sous_agents)

# Libellés courts fournis par l'appelant ; les titres libres ne sont pas conservés.
conversations <- conversations |>
  mutate(titre_affiche = coalesce(
    unname(libelles_conversations[conversation_id]),
    paste0("Conversation ", substr(conversation_id, 1, 8))))

# Volumes normalisés bruts et volumes réellement valorisés.
appels <- appels |>
  mutate(
    famille_modele = case_when(
      modele_id == "claude-sonnet-5-5" ~ "Claude Sonnet 5.5",
      modele_id %in% c("mistral-5-flash", "mistral-5-0-flash") ~ "Mistral 5 Flash",
      .default = modele),
    entree_standard = if_else(
      famille_modele == "Mistral 5 Flash",
      input_tokens + cache_write_tokens,
      input_tokens),
    ecriture_cache_5m = if_else(
      famille_modele == "Mistral 5 Flash", 0, cache_write_5m_tokens),
    ecriture_cache_1h = if_else(
      famille_modele == "Mistral 5 Flash", 0, cache_write_1h_tokens),
    # Repli pour les anciens journaux sans ventilation 5 min/1 h.
    ecriture_cache_5m = if_else(
      ecriture_cache_5m + ecriture_cache_1h == 0 &
        famille_modele != "Mistral 5 Flash",
      cache_write_tokens, ecriture_cache_5m),
    lecture_cache = cache_read_tokens)

colonnes_somme <- c(
  "input_tokens", "output_tokens", "total_tokens", "cache_write_tokens",
  "cache_read_tokens", "entree_standard", "ecriture_cache_5m",
  "ecriture_cache_1h", "lecture_cache")

volumes <- appels |>
  summarise(
    appels = n(),
    across(all_of(colonnes_somme), sum),
    .by = c(chemin_projet, perimetre, famille_modele))

volumes_perimetre <- appels |>
  summarise(
    across(all_of(colonnes_somme), sum),
    hors_cache_relu = sum(input_tokens + output_tokens + cache_write_tokens),
    .by = c(chemin_projet, perimetre))

# Tarifs publics en dollars par million de tokens, figés pour reproduire
# l'estimation du 26 décembre 2026. Les écrire ici évite une dépendance web
# lors du rendu et rend toute révision tarifaire explicite.
tarifs <- tribble(
  ~famille_modele, ~tarif_entree, ~tarif_sortie, ~tarif_ecriture_5m,
  ~tarif_ecriture_1h, ~tarif_lecture_cache,
  "Claude Sonnet 5.5", 2, 10, 2.5, 4, 0.1,
  "Mistral 5 Flash", 0.21, 0.60, NA_real_, NA_real_, 0.025)

modeles_sans_tarif <- setdiff(unique(appels$famille_modele), tarifs$famille_modele)
if (length(modeles_sans_tarif)) {
  stop("Tarif manquant pour : ", paste(modeles_sans_tarif, collapse = ", "))
}

volumes_fournisseur <- appels |>
  summarise(
    appels = n(),
    across(all_of(colonnes_somme), sum),
    .by = c(chemin_projet, perimetre, famille_modele, provider_id))

couts_fournisseur <- volumes_fournisseur |>
  left_join(tarifs, by = "famille_modele") |>
  mutate(
    majoration = case_when(
      provider_id == "positai" ~ majoration_positai,
      is.na(provider_id) ~ majoration_defaut,
      .default = 0),
    cout_api_usd = (
      entree_standard * tarif_entree + output_tokens * tarif_sortie +
        ecriture_cache_5m * coalesce(tarif_ecriture_5m, 0) +
        ecriture_cache_1h * coalesce(tarif_ecriture_1h, 0) +
        lecture_cache * tarif_lecture_cache) / 1e6,
    cout_retenu_usd = cout_api_usd * (1 + majoration),
    cout_retenu_eur = cout_retenu_usd / taux_eur_usd)

# Regroupe les deux identifiants Mistral, qui désignent la même version.
couts <- couts_fournisseur |>
  summarise(
    appels = sum(appels),
    entree_standard = sum(entree_standard),
    sortie = sum(output_tokens),
    ecriture_cache = sum(ecriture_cache_5m + ecriture_cache_1h),
    lecture_cache = sum(lecture_cache),
    cout_api_usd = sum(cout_api_usd),
    majoration = weighted.mean(majoration, cout_api_usd),
    cout_retenu_usd = sum(cout_retenu_usd),
    cout_retenu_eur = sum(cout_retenu_eur),
    .by = c(chemin_projet, perimetre, famille_modele)) |>
  mutate(perimetre_modele = str_c(
    if_else(perimetre == "chemin_actuel", "Actuel", "Ancien"),
    " — ", famille_modele))

couts_perimetre <- couts_fournisseur |>
  summarise(
    cout_api_usd = sum(cout_api_usd),
    cout_retenu_usd = sum(cout_retenu_usd),
    cout_retenu_eur = sum(cout_retenu_eur),
    .by = c(chemin_projet, perimetre))

total_conditionnel <- couts_fournisseur |>
  summarise(
    perimetre = "conditionnel",
    cout_api_usd = sum(cout_api_usd),
    cout_retenu_usd = sum(cout_retenu_usd),
    cout_retenu_eur = sum(cout_retenu_eur))

fichiers_modifies <- list_rbind(fichiers) |>
  filter(!is.na(fichier), fichier != "") |>
  summarise(
    appels = n(),
    conversations = n_distinct(conversation_id),
    .by = c(chemin_projet, perimetre, fichier)) |>
  arrange(chemin_projet, desc(appels), fichier)

controles <- conversations |>
  summarise(
    conversations = n(),
    messages_utilisateur = sum(messages_utilisateur),
    appels_principaux = sum(appels_principaux),
    sous_agents = sum(sous_agents),
    appels_sous_agents = sum(appels_sous_agents),
    appels_outils = sum(appels_outils),
    ajustements_exclus = sum(ajustements_exclus),
    doublons_exclus = sum(doublons_exclus),
    .by = c(chemin_projet, perimetre))

return(list(
  conversations = conversations,
  volumes = volumes,
  volumes_perimetre = volumes_perimetre,
  tarifs = tarifs,
  couts = couts,
  couts_fournisseur = couts_fournisseur,
  couts_perimetre = couts_perimetre,
  total_conditionnel = total_conditionnel,
  fichiers_modifies = fichiers_modifies,
  auxiliaires = list_rbind(auxiliaires),
  controles = controles,
  parametres = list(
    chemins_projet = chemins_projet,
    conversations_running = running_tous,
    conversations_running_excluded = if (exclure_running) running_tous else character(),
    conversations_manually_excluded = exclure,
    exclure_running = exclure_running,
    taux_eur_usd = taux_eur_usd,
    majoration_positai = majoration_positai,
    majoration_defaut = majoration_defaut,
    tarifs = tarifs),
  date_extraction = Sys.time()))
