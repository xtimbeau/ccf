# Suivi des changements et problèmes restants

**Date :** 27 décembre 2026  
**Périmètres :** figures des effets pays et de branche et section « Tendances » dans branches-capital.qmd ; audit des unités monétaires dans les scripts R et chapitres Quarto  
**Diagnostic général :** DIAGNOSTIC.md (casse majuscule ; aucun fichier diagnostics.md n'a été créé)

## État en une phrase

La section « Tendances » est maintenant alignée sur le script et le rendu HTML aboutit sans erreur R ni renvoi non résolu ; restent la validation visuelle et PDF ainsi que l'arbitrage statistique sur les IC pays du panel.

## Changements réalisés

### Figures dans branches-capital.qmd

- [x] `fig-effets-branche` et `fig-effets-pays` ont chacune deux onglets : **Trois périodes** (2022, 2019 et moyenne 2008-2018 superposées) et **Panel 1995-2022**.
- [x] Les trois périodes utilisent `ofce_palette(3)` et une légende commune. Les pays restent classés par effet croissant en 2022 dans les deux onglets.
- [x] Les effets de branche conservent des IC à 95 % HC1 groupés par pays, avec `G - 1` degrés de liberté. La branche A reste la référence nulle.
- [x] Les effets pays des trois coupes transversales restent sans IC. La note explique la limitation de la covariance groupée par pays pour des effets fixes définis au niveau des clusters.
- [x] Le commentaire sur les pays a été actualisé : France devant la Pologne, Roumanie et Malte négatives, Croatie négative sur les trois périodes mais positive dans le panel.
- [x] Les notes distinguent désormais explicitement le panel avec effets fixes année, utilisé pour ces figures, des deux modèles de tendance sans effets année.
- [x] Le tabset `fig-effets-branche` est réglé avec `pdf = "all"` ; `fig-effets-pays` n'a pas cette option explicite. Le PDF n'a pas encore été contrôlé.

### Correction de la section « Tendances »

- [x] `coef_tendance()` et `regression_tendance()` (`R/capital_decomp.r:475-549`) estiment les deux modèles décrits dans `branches-capital.qmd:434-448`, sans effets fixes année qui absorberaient les tendances.
- [x] `reg_tendance$coef_commune` contient l'estimation de la tendance commune, son erreur standard HC1 groupée par pays, son test de Student et son IC à 95 %.
- [x] `reg_tendance$pentes` contient les **huit pentes absolues**, y compris celle de la branche A, et non sept différences par rapport à A.
- [x] `test_nullite` porte sur les huit pentes ; `test_egalite` utilise les sept contrastes $\lambda_i-\lambda_A$ et leur covariance transformée ; `test_branche` teste les sept effets de branche dans le modèle à tendance commune.
- [x] Le tableau `tbl-tendance-k`, la figure `fig-tendance-k` et le commentaire en ligne utilisent ces objets. La robustesse avec effets fixes pays × branche et année reste estimée séparément par `reg_tendance_fe` (`R/capital_decomp.r:684-730`).

### Calculs du panel dans R/capital_decomp.r

- [x] `donnees_panel` et `reg_panel` (`R/capital_decomp.r:555-564`) définissent un panel distinct avec effets fixes pays, branche et année pour les figures d'effets.
- [x] `effets_fixes_contrastes()` (`R/capital_decomp.r:572-592`) construit les contrastes, centre les effets pays et propage leur covariance.
- [x] `V_panel`, `effets_pays_panel` et `effets_branche_panel` (`R/capital_decomp.r:594-600`) utilisent `reg_panel`, et non l'ancien `reg_tendance$m_base`, supprimé.
- [x] `effets_pays_panel` contient 27 effets centrés ; ses IC utilisent `vcov(reg_panel)` et les degrés de liberté résiduels. `effets_branche_panel` contient 8 effets, dont A = 0, avec covariance HC1 groupée par pays et 26 degrés de liberté.

## Validations effectuées

- [x] Rechargement de `R/capital_decomp.r` et contrôles `stopifnot()` : modèles de rang plein, coefficients finis, une tendance commune, huit pentes et degrés de liberté 8/7/7 pour les trois tests.
- [x] Vérification algébrique indépendante avec une paramétrisation « tendance commune + sept contrastes » : valeurs ajustées, huit pentes, statistique F et p-value de l'égalité reproduites.
- [x] Évaluation des chunks concernés : 15 lignes dans `tbl_tendance_k`, 8 branches dans `d_tendance` et 12 lignes dans `tbl_tendance_fe_k`, sans erreur d'exécution ; les valeurs affichées sont non manquantes et les IC des lignes de test/échantillon restent `NA` par construction.
- [x] `quarto render branches-capital.qmd --to html` terminé avec le code 0 ; aucune `cell-output-error`, erreur R, taille de tibble incompatible, référence `?@...` ou `Div ... unclosed` détectée dans le HTML, le document knit ou le journal.
- [x] Valeurs corrigées présentes dans `_site/branches-capital.html` : tendance commune −0,014 point par an, IC à 95 % [−0,053 ; 0,026], *p* = 0,793 pour la nullité des huit pentes et *p* = 0,741 pour leur égalité. Le test des effets de branche donne *p* = 7,2e−07 ; la robustesse donne *F*(7,26) = 0,73 et *p* = 0,650.
- [x] Les modifications concurrentes préexistantes du chapitre ont été préservées pendant la correction.
- [ ] Inspection visuelle humaine des graphiques HTML : dodging, drapeaux, légendes, chevauchements et nouvelle figure des huit pentes.
- [ ] Rendu et inspection du PDF, y compris les deux onglets de chaque tabset.

Le contrôle HTML porte sur la version effectivement rendue le 27 décembre. Toute modification ultérieure du QMD, notamment de mise en page, nécessite un nouveau rendu avant validation finale.

## Problèmes restants

### 1. À arbitrer : nature des IC pays du panel

Les IC actuellement affichés sont des **IC de modèle MCO**, pas des IC robustes groupés par pays. Ils supposent des erreurs homoscédastiques et indépendantes ; la variance inclut le centrage et les covariances entre pays.

**Action requise :** confirmer que ce choix est acceptable pour la publication. Ne pas remplacer simplement `vcov()` par `vcovCL()` sur les indicatrices pays : les scores groupés des effets fixes pays sont nuls par construction et le diagnostic avec `sandwich` 3.1.3 avait produit certaines variances `NA`. Si une inférence robuste est exigée, choisir et documenter une autre méthode.

### 2. Validation visuelle et PDF

Le rendu HTML technique est validé, mais cela ne remplace pas la relecture visuelle. Le PDF et les tabsets n'ont pas été inspectés après la correction des tendances.

## Audit des unités monétaires du 27 décembre 2026

### Corrections effectuées

- [x] Les flux de CCF/VAB et les stocks des chapitres principaux utilisaient déjà `CP_MEUR` et `CRC_MEUR`. Les commentaires et notes précisent désormais que les niveaux sont en **millions d'euros** et que les ratios ne mélangent pas de devises.
- [x] `R/rentabilite_capital.r` n'utilise plus `CP_MNAC`, `CRC_MNAC`, `PYR_MNAC`, `PYP_MNAC` ou `PD_PCH_PRE_NAC`. Les revenus, stocks, investissements, gains et résidus sont calculés à partir des séries publiées en euros : `CP_MEUR`, `CRC_MEUR`, `PYR_MEUR`, `PYP_MEUR` et `PD_PCH_PRE_EUR`. Des `stopifnot()` interdisent le retour de colonnes monétaires nationales.
- [x] `R/melodi_patrimoine.r` importe et valide `UNIT_MEASURE = "XDC"` et `UNIT_MULT = 6`, documentés par l'Insee comme euros et millions, avant de conserver les valeurs en millions d'euros. Les 402 lignes de `fr_actif` sont strictement inchangées par rapport à l'import précédent.
- [x] `R/capital_a10.r` réconcilie explicitement Mélodi et Eurostat : 297 comparaisons de stocks et de CCF du total/des branches A10 et 135 comparaisons de stocks par actif, toutes exactement égales à partir de 1999 dans les millésimes communs. Les assertions échouent en cas de divergence ou de valeur manquante. Le texte de `capital.qmd` est limité à ces grandeurs testées, sans affirmer une réconciliation de la CCF par actif.
- [x] Les tableaux et notes de `rentabilite-capital.qmd` affichent les unités en millions d'euros ; les écarts de déflateurs sont séparément exprimés en points de pourcentage. La note de `annexe-capital.qmd` utilise bien le stock net de fin d'année, comme le code.
- [x] Le contrôle implicite/publié des déflateurs en euros est ajouté : 5 811 cellules, écart absolu médian 0,027 point et maximal 2,922 points. Son échelle a été vérifiée indépendamment après correction d'une double conversion pourcentage dans la première version du contrôle.

### Validations et réserve méthodologique

- [x] Le pipeline de rentabilité aboutit avec 8 613 lignes de contrôle et conserve le panel équilibré de 27 pays, huit branches et 4 752 observations sur 2001-2022. La couverture est recalculée : `CRC_MEUR` couvre 18 pays en 1995-1999 puis 27 à partir de 2000 ; `PYR_MEUR` couvre 14 pays en 1995, 18 en 1996-1999, 25 en 2000 et 27 à partir de 2001.
- [x] Les résultats agrégés 2022 restent, à l'arrondi affiché près, VNN/K = 46,6 %, B2A3N/K = 16,7 %, contribution des gains = 8,7 points et rendement total = 25,4 %. Certains ratios pays/années changent sensiblement parce que les flux et stocks utilisent désormais leurs conversions en euros publiées chaque année, au lieu d'un taux implicite unique déduit de la VAB.
- [ ] **Réserve explicite, documentée dans le chapitre :** pour les pays hors zone euro, les séries en euros intègrent les taux de change historiques. Une moyenne entre le stock publié en t-1 et celui publié en t peut donc mêler des bases de change différentes ; gains, résidus et comparaisons de prix ne sont pas des mesures à taux de change constant. Ne pas affirmer le contraire. Une mesure à euro courant commun nécessiterait une méthode de conversion supplémentaire validée, pas un simple renommage des séries.
- [x] Les **sept** chapitres affectés par les scripts partagés aboutissent avec le code 0 : `capital.qmd`, `annexe-capital.qmd`, `branches-capital.qmd`, `rentabilite-capital.qmd`, `ccf-donnees.qmd`, `ccf-comparaison.qmd` et `ccf-decomposition.qmd`. Les journaux et HTML ne contiennent aucune erreur R, référence `?@...`, bloc `Div ... unclosed` ou ancien code monétaire dans les calculs. Les libellés `CRC_MEUR`/`PYR_MEUR` et les valeurs 0,027/2,922 points sont présents dans le HTML de rentabilité.
- [ ] L'inspection visuelle des HTML et le rendu/contrôle des PDF restent à faire ; les contrôles techniques ne les remplacent pas.

## Fichiers et artefacts

- Modifiés pour la correction des tendances : `branches-capital.qmd` et `R/capital_decomp.r`.
- Modifiés pour l'audit monétaire : `R/rentabilite_capital.r`, `rentabilite-capital.qmd`, `R/melodi_patrimoine.r`, `R/capital_a10.r`, `R/capital.r`, `R/ccf.r`, `capital.qmd` et `annexe-capital.qmd`.
- Mis à jour pour le suivi : `status.md` et `DIAGNOSTIC.md`.
- Générés par les contrôles : les HTML de `capital`, `annexe-capital`, `branches-capital`, `rentabilite-capital`, `ccf-donnees`, `ccf-comparaison` et `ccf-decomposition` dans `_site/` ; aucun fichier intermédiaire `.knit.md` ou journal de rendu n'a été laissé à la racine du projet. Les rafraîchissements forcés ont aussi créé de nouveaux fichiers de cache non suivis dans `.sourcoise/R/` ; ils sont conservés pour revue, sans suppression ni commit.
- Aucun commit réalisé.
- Les autres points ouverts du diagnostic général, notamment ceux concernant `index.qmd`, les périmètres, la bibliographie et les anciens avertissements Typst, ne sont pas marqués comme résolus par ce suivi.

## Prochaine action recommandée

Faire valider le choix d'inférence pour les IC pays, inspecter visuellement le HTML, relancer le rendu après les dernières modifications du QMD, puis produire et contrôler le PDF. La section « Tendances » ne présente plus d'incohérence connue entre le modèle, les objets retournés, le tableau, la figure et le commentaire.
