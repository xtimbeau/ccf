# Audit de la couverture des stocks de capital (phase 2)

Date : 21 décembre 2026. Script : `R/capital_audit.r` (tables mises en cache par `source_data()`). Source : Eurostat, `nama_10_nfa_st` (« Capital stocks by industry (NACE Rev.2) and detailed asset type », mis à jour le 11 décembre 2026), 27 pays de l'UE, prix courants (`CRC_MEUR`), stocks nets.

La source Mélodi n'est pas auditée : elle reste à identifier (voir la fin du document).

## Ce que contient la table

- Dimensions : unité, branche (`nace_r2`, 91 codes pour la France), actif (`asset10`, 42 codes), pays, année.
- Unités : `CRC_MEUR` (coût de remplacement courant), `CLV15_MEUR` et `CLV20_MEUR` (volumes chaînés), `PYR_MEUR` (prix de l'année précédente), et les variantes en monnaie nationale (`_MNAC`).
- Stocks bruts (`N11G`, etc.) et nets (`N11N`, etc.).
- L'extraction complète dépasse la limite de l'API (5 millions de lignes) : il faut télécharger actif par actif.

## Période

Le total de l'économie existe pour les 27 pays et les 11 actifs principaux. Début : 1995 (médiane), 2000 au plus tard (1975 pour un pays). Dernière année : 2022 au minimum (la Bulgarie s'arrête en 2022), 2024 en médiane, 2025 au plus. L'année commune à tous les pays reste donc 2022, comme dans `R/capital.r`.

## Grain par actif, année 2022 (nombre de pays par grain maximal publié)

| Actif | A64 | A38 | A21 ou A10 | partiel | total seul |
|---|---|---|---|---|---|
| Total (N11N) | 9 | 15 | 3 | 0 | 0 |
| Logements (N111N) | 10 | 12 | 2 | 3 (DE, HU, SE) | 0 |
| Autres bâtiments et ouvrages (N112N) | 9 | 15 | 3 | 0 | 0 |
| Machines et équipements (N11MN) | 9 | 14 | 3 | 1 (IE) | 0 |
| Matériel de transport (N1131N) | 9 | 14 | 3 | 1 (IE) | 0 |
| Équipement TIC (N1132N) | 8 | 7 | 2 | 2 (BG, IE) | 8 (DE, DK, ES, HR, HU, PL, PT, RO) |
| Ressources biologiques cultivées (N115N) | 9 | 13 | 2 | 3 (DE, HU, SE) | 0 |
| Produits de propriété intellectuelle (N117N) | 9 | 14 | 3 | 1 (IE) | 0 |
| R&D (N1171N) | 10 | 7 | 3 | 1 (IE) | 6 (CY, DK, ES, HR, PL, PT) |
| Logiciels et bases de données (N1173N) | 8 | 8 | 2 | 2 (BG, IE) | 7 (CY, DK, ES, HR, MT, PL, PT) |

Lecture : « partiel » signifie que le détail par branche est incomplet (certaines branches A10 manquent). Pays au grain A64 pour le total : AT, BG, CZ, EL, FI, LU, LV, SE, SK. Le détail TIC et le détail de la propriété intellectuelle sont les plus lacunaires.

## Cellules actif x branche A10, 2022 (nombre de pays sur 27)

Les quatre grandes classes d'actifs (logements, autres bâtiments, machines, propriété intellectuelle) sont publiées en A10 pour 24 à 27 pays selon la branche. Les ressources biologiques cultivées le sont pour 24 à 27 pays (utile surtout pour l'agriculture). Le détail TIC et le détail autres machines ne le sont que pour 17 pays, la R&D pour 20 pays, les logiciels pour 18 pays.

## Contrôles de cohérence (prix courants)

| Contrôle | Observations | Écart relatif médian | Écart max |
|---|---|---|---|
| Total : N11N = logements + autres bâtiments + machines + biologiques + PI | 795 | 1e-16 | 9e-6 |
| Total : machines = transport + TIC + autres | 795 | 0 | 4e-5 |
| A10 : somme des actifs = N11N, par branche | 7 262 | 1e-16 | 9e-4 |
| N11N : somme des 10 branches A10 = total | 798 | 2e-16 | 2e-5 |

Les stocks sont additifs, à l'arrondi près, entre actifs et entre branches. Dans `nama_10_nfa_st`, la branche L existe avec ou sans loyers imputés (`L` et `L68A`) : pour retrouver le total, la somme A10 doit utiliser `L`, pas `L` plus `L68A`.

## Mesures

- Prix courants : couverture la plus complète (environ 1 350 séries pays x branche pour le total en 2022).
- Volumes chaînés (`CLV15`, `CLV20`) : couverture voisine pour le total, les autres bâtiments, les machines et la propriété intellectuelle, mais nettement plus faible pour les logements (environ 750 séries contre 1 320 en prix courants) et pour les ressources biologiques (environ 600 contre 1 250).
- Stocks bruts : un pays de moins que les stocks nets pour la plupart des actifs (26 pays en 2022).

## Autres tables Eurostat

- `nama_10_nfa_fl` (flux) : n'existe pas.
- La CCF par type d'actif n'est pas publiée par Eurostat. Un taux de CCF par actif ne peut donc pas se calculer directement.
- `nama_10_a64_p5` (formation brute de capital fixe par branche A64 et 18 types d'actifs, prix courants) : à tester pour approcher un taux de renouvellement par actif, et comme contrôle de cohérence avec les variations de stock.
- `nama_10_cp_a21` (indicateurs fondés sur le stock net) : fournit stock net sur VAB et VAB sur stock net en indices et en variations (`I15`, `I20`, `PCH_*`), en A21 et en volumes. Pas de niveaux : utile pour vérifier les tendances, pas pour comparer les niveaux.
- `nama_10_nfa_bs` (stocks par secteur et actif) : par secteur institutionnel, pas par branche.

## Recommandation (à discuter à la phase 3)

1. **Comparaison entre pays** : rester en A10 pour les 27 pays pour le stock total et pour les quatre grandes classes d'actifs (logements, autres bâtiments, machines, propriété intellectuelle). C'est le grain où la couverture est quasi complète et où les contrôles de cohérence passent.
2. **Détail A64** : seulement pour les 9 pays à détail complet (AT, BG, CZ, EL, FI, LU, LV, SE, SK), comme dans le chapitre actuel. Le panel est trop petit pour une décomposition structure et intra-branche comparable à celle de la CCF.
3. **Détail par actif** : la décomposition du stock par classe d'actifs est possible en A10 (stocks additifs). Elle donne la composition du capital par branche, pas le taux de CCF par actif, puisque la CCF par actif n'est pas publiée. TIC, R&D et logiciels sont à réserver à des études de cas (17 à 20 pays au plus).
4. **Prix courants** : mesure de référence, cohérente avec le calcul CCF/K. Les volumes chaînés sont à réserver à une analyse de prix relatifs, avec une couverture réduite pour les logements.

## Mélodi (Insee), France seulement

Mélodi est la plateforme de données de l'Insee (API `https://api.insee.fr/melodi`, catalogue `https://api.insee.fr/melodi/catalog/all`, accès public sans clé pour les fichiers). Le jeu de données pertinent est `DD_CNA_PATRIMOINE_BRANCHES` (« Comptes de patrimoine par branches », comptes nationaux annuels base 2020, mis à jour le 31 août 2026, 936 227 observations, France entière). Fichier CSV zippé (7 Mo) : `https://api.insee.fr/melodi/file/DD_CNA_PATRIMOINE_BRANCHES/DD_CNA_PATRIMOINE_BRANCHES_CSV_FR`. Le jeu voisin `DD_CNA_PATRIMOINE` (secteurs institutionnels) n'a pas de détail par branche.

Contenu vérifié (France, unité monétaire nationale, années 1959 à 2025) :

- Variable `STO` : `LE` (stock de clôture), `P51C` (CCF), `P51G` (FBCF), plus variations de stocks et objets de valeur.
- Variable `PRICES` : `V` (valeur, prix courants), `U` (coût de remplacement), `O`, `Y`, `L` et `LFA` (volumes chaînés).
- Stocks (`LE`, `U`) : actifs détaillés (logements N111, autres bâtiments N112, machines N11M, propriété intellectuelle N117, etc., bruts `G` et nets `N`), 55 branches pour le total, 91 pour les logements. Les codes de branche sont plus fins que l'A10 (100 codes dont A64 et agrégats).
- CCF (`P51C`, `V`) : par branche (53 à 99 codes) pour tous les actifs confondus, mais par type d'actif **seulement pour l'ensemble de l'économie** (une seule branche, `_T`).

Ce que Mélodi apporte par rapport à Eurostat, pour la France : une histoire plus longue (1959), le CCF par type d'actif pour l'ensemble de l'économie, donc des taux de CCF par actif (CCF de l'actif sur stock net de l'actif) que `nama_10_nfa_st` ne permet pas de calculer, et une réconciliation possible des stocks par branche avec les comptes nationaux français. Limite : un seul pays, et une révision méthodologique des comptes de patrimoine a eu lieu en 2026, donc les millésimes Eurostat et Insee peuvent différer.

Réconciliation avec Eurostat (script `R/melodi_patrimoine.r`, comparaison sur le stock net et la CCF des dix branches A10 et du total) :

- De 1999 à 2025, les valeurs sont identiques (écart relatif inférieur à 1e-3) pour le total, les branches A10 et les cinq classes d'actifs.
- Avant 1999 (1975 à 1998), les séries diffèrent : jusqu'à 1 % en 1996-1998, jusqu'à 19 % avant. Ce sont des millésimes différents (révision 2026 du compte de patrimoine de l'Insee).
- Mélodi apporte donc, pour la France, la CCF par classe d'actifs (ensemble de l'économie, 1959-2025), pas de stocks différents d'Eurostat sur la période récente. Taux de CCF par classe en 2022 : logements 1,8 %, autres bâtiments 5,6 %, machines 16,3 %, propriété intellectuelle 27,7 %, ensemble 5,2 %. La somme des classes égale le total pour la CCF et le stock (écart de l'ordre de 1e-16).

## Décision de la phase 3

Option retenue : A10 pour les 27 pays, quatre classes d'actifs (logements, autres bâtiments, machines et équipements, produits de propriété intellectuelle), prix courants, stock net de fin d'année. Le plan du chapitre est dans `/Users/xt/.posit/assistant/plans/2026-12-21-capital-chapter-plan.md`.
