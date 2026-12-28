# Suivi des changements et problèmes restants

**Date :** 28 décembre 2026\
**Périmètres :** figures des effets pays et de branche et section « Tendances » dans branches-capital.qmd ; rentabilité du capital dans rentabilite-capital.qmd ; audit des unités monétaires dans les scripts R et chapitres Quarto\
**Diagnostic général :** DIAGNOSTIC.md (fichier suivi par Git ; la demande « diagnostic.md » désigne ce fichier, aucun doublon n'a été créé)

## État en une phrase

La section « Tendances » est alignée sur le script et le chapitre de rentabilité calcule désormais B1G/K et B2A3Nc/K avec D1 ; le rendu HTML actuel de rentabilité aboutit, mais les inspections visuelles et PDF ainsi que l'arbitrage statistique sur les IC pays du panel restent à faire.

## Changements réalisés

### Rentabilité du capital au 28 décembre 2026

- [x] `fig-rentabilite-branches` utilise désormais des **moyennes de taux**, et non des ratios de sommes. Les taux nominaux sont calculés dans chaque cellule pays × branche × année puis déflactés avec l'IPCH national. Ils sont moyennés simplement dans chaque pays et branche (onze années pour 2008-2018), puis agrégés entre les 27 pays avec la **VAB brute B1G de 2022** comme poids, séparément par branche et avec les mêmes poids fixes pour les trois périodes. Les composantes réelle du revenu, des gains et totale sont moyennées séparément pour conserver l'additivité. Les anciens objets d'agrégation par sommes propres à cette figure ont été remplacés dans `R/rentabilite_capital.r` ; les autres figures conservent leurs agrégats. Le rechargement confirme 24 groupes de 27 pays et une identité additive à la précision machine près. En 2022, F arrive en tête du B2A3N réel/K (42,2 %), devant K et M_N ; le commentaire est actualisé. Le contrôle du HTML impose de vérifier les erreurs incorporées malgré un code de sortie Quarto nul : deux formulations de la nouvelle note ont d'abord échoué sur l'interpolation `glue` ou les accolades LaTeX ; la note finale décrit la conversion en réel en texte pour éviter ce problème.
- [x] `B2A3Nc` retranche de `B2A3N` une rémunération imputée aux non-salariés calculée avec **D1**, et non D11 : dans chaque pays, branche et année, `B2A3Nc = B2A3N - SELF_DC × D1 / SAL_DC`. `D1`, `B2A3N` et le produit sont en millions d'euros ; les deux séries d'emploi sont en milliers de personnes, sans facteur de conversion supplémentaire. `D1` inclut les cotisations sociales des employeurs.
- [x] Le calcul exige `B2A3N`, `D1`, un emploi salarié strictement positif et un emploi non salarié non manquant. Les valeurs manquantes ne sont pas imputées et les `B2A3Nc` négatifs sont conservés. Il s'agit d'une convention d'imputation, pas d'une ventilation observée du revenu mixte ni du calcul OCDE strict.
- [x] `B2A3Nc` est disponible sur **6 031 cellules** et `r_b2a3nc` sur **5 485 cellules** ; 571 valeurs corrigées sont négatives. Les objets `controle_b2a3nc` et `couverture_b2a3nc` documentent cette couverture.
- [x] Les agrégats de `B2A3Nc` sont calculés séparément sur les cellules où le numérateur corrigé et le stock moyen sont disponibles, comme rapport des sommes. Ils ne modifient pas les échantillons des indicateurs `B1N` et `B2A3N`. Sur le panel équilibré 2022, la rémunération non salariée imputée s'élève à **921 085 millions d'euros**.
- [x] Le calcul `B1G/K` est ajouté avec `vab_meur = CP_MEUR_B1G` et `r_vab = B1G / k_moyen`. `B1N = B1G - P51C` ; l'agrégation `vab_nette` calcule `r_vab` et `r_vnn_vab` sur leur échantillon commun. Dans la seconde figure, `r_vnn` conserve l'échantillon de l'agrégation `B1N`/`B2A3N` : les deux colonnes ne sont donc pas interchangeables.
- [x] `fig-rentabilite-vab` compare **B1G/K et B1N/K** ; `fig-rentabilite-simple` compare **B1N/K, B2A3N/K et B2A3Nc/K**. Les deux figures couvrent l'UE et la France, l'Allemagne, l'Italie, l'Espagne et les Pays-Bas, en six panneaux à partir de 1996, avec infobulles interactives et `girafy()`. Les fonctions partagées `donnees_rentabilite()` et `graph_rentabilite()` évitent de dupliquer leur code.
- [x] La piste d'une courbe **B2N/K** a été abandonnée : `nama_10_a64` ne publie pas de `B2N` au niveau de branche, mais `B2A3N`, qui combine excédent net d'exploitation et revenu mixte. Les autres tables Eurostat inspectées n'ont pas fourni de source compatible ; le code temporaire `B2N` a été retiré. Le choix final est donc B1G/K et B1N/K seuls dans la première figure.
- [x] La version actuelle convertit aussi les rendements en réel avec l'IPCH total annuel de `prc_hicp_ainr` (`RCH_A_AVG`, `TOTAL`), après agrégation nominale : taux convertis par `(1 + r_nominal)/(1 + inflation) - 1`, composantes de revenu et de gains divisées par `1 + inflation`. Pour 2008-2018, les taux réels annuels par branche sont moyennés avec les stocks moyens comme poids. Pour les pays hors zone euro, ce réel ne sépare pas inflation et effets de change.
- [x] `fig-rentabilite-total` est refactorée en **un seul panneau** : les courbes `B2A3N réel/K` et rendement total réel partagent la même échelle, et `ggbraid::geom_braid()` colore l'écart additif entre elles selon qu'il correspond à des gains ou à des pertes. Les infobulles donnent les trois composantes. Le chunk et un test synthétique de changement de signe ont été exécutés dans la session.
- [x] `fig-rentabilite-total-pays` reprend la même décomposition pour la France, l'Allemagne, l'Italie, l'Espagne et les Pays-Bas, sur `pays_ensemble_panel` (2001-2022). Les cinq panneaux partagent une échelle verticale ; la tresse est groupée par pays. La courte note est placée sous la figure en texte Quarto avec un renvoi à `@fig-rentabilite-total`. Le code commun de `graph_rentabilite_total()` garantit les mêmes couleurs, courbes et infobulles que pour l'UE27.
- [x] **Le rendu HTML complet de `rentabilite-capital.qmd` aboutit avec le code 0.** Le HTML ne contient aucune erreur R détectée ni renvoi `?@fig-...` non résolu. Le SVG de la figure totale contient une tresse, deux courbes et 22 points par série ; `git diff --check` passe.
- [x] **Contrôle structurel de la nouvelle figure pays :** cinq panneaux, 220 cercles interactifs aux identifiants uniques, neuf polygones de tresse aux couleurs tan et rouge, une seule échelle verticale et identité additive respectée à la précision machine près. Des pertes réelles sont présentes en France (2 années), en Allemagne (2), en Italie (3) et en Espagne (6), mais pas aux Pays-Bas.
- [ ] **L'inspection visuelle et le rendu PDF de `rentabilite-capital.qmd` restent à faire.** Les contrôles structurels du HTML et du SVG ne valident pas la lisibilité effective des courbes, de la tresse et des légendes.
- [ ] **Anomalie de rendu des légendes ggplot à investiguer séparément :** avec `ggplot2` 4.0.5 et `ofce` 1.3.50, les textes `ofce_caption()` sont bien présents dans `labels$caption` des ggplot sauvegardés, mais ni les sources ni les notes des graphiques n'apparaissent dans le HTML contrôlé. Cela concerne aussi les figures préexistantes, pas seulement la nouvelle. La note pays a donc été placée en texte Quarto pour garantir un renvoi visible et cliquable ; ne pas conclure que les autres notes sont visibles sans correction ou inspection du mécanisme de rendu.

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
- [x] `V_panel`, `V_panel_cellules`, `effets_pays_panel` et `effets_branche_panel` (`R/capital_decomp.r:599-613`) utilisent `reg_panel`, et non l'ancien `reg_tendance$m_base`, supprimé.
- [x] `effets_pays_panel` contient 27 effets centrés ; ses IC utilisent `V_panel_cellules`, covariance HC1 groupée par pays × branche, avec `G - 1` degrés de liberté. La version MCO est conservée dans `effets_pays_panel_mco`. `effets_branche_panel` contient 8 effets, dont A = 0, avec covariance HC1 groupée par pays et 26 degrés de liberté.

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

### 1. IC pays du panel : covariance groupée par pays × branche (à valider)

Les IC des effets pays du panel utilisent désormais une covariance HC1 groupée par **pays × branche** (215 groupes, Student à 214 ddl), au lieu de `vcov()` MCO. Le groupement par pays reste impossible (l'effet fixe est défini au niveau du cluster) ; pays × branche autorise hétéroscédasticité et autocorrélation intra-série (autocorrélation résiduelle d'ordre 1 : 0,96). Les écarts-types sont 1,2 à 7,6 fois plus larges (médiane 3,3) ; 13 pays sur 27 ont un IC excluant zéro, contre 22 avec les MCO. Limite : la corrélation entre branches d'un même pays n'est pas prise en compte (0,05 en moyenne dans les résidus). Version MCO conservée dans `effets_pays_panel_mco` (`R/capital_decomp.r`).

**Action requise :** valider ce choix, puis refaire un rendu de `branches-capital.qmd` sur la version retenue.

### 2. Validation visuelle et PDF

Le rendu HTML technique du 27 décembre était validé pour la version alors rendue, mais cela ne remplace pas la relecture visuelle ni un nouveau rendu après modification. Le PDF et les tabsets n'ont pas été inspectés après la correction des tendances.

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
- [x] Les résultats agrégés 2022 **nominaux** restent, à l'arrondi affiché près, B1N/K = 46,6 %, B2A3N/K = 16,7 %, contribution des gains = 8,7 points et rendement total B2A3N + gains = 25,4 %. Certains ratios pays/années changent sensiblement parce que les flux et stocks utilisent désormais leurs conversions en euros publiées chaque année, au lieu d'un taux implicite unique déduit de la VAB. Les figures actuelles présentant ces grandeurs en réel doivent être distinguées de ces anciens totaux nominaux.
- [ ] **Réserve explicite, documentée dans le chapitre :** pour les pays hors zone euro, les séries en euros intègrent les taux de change historiques. Une moyenne entre le stock publié en t-1 et celui publié en t peut donc mêler des bases de change différentes ; gains, résidus et comparaisons de prix ne sont pas des mesures à taux de change constant. Ne pas affirmer le contraire. Une mesure à euro courant commun nécessiterait une méthode de conversion supplémentaire validée, pas un simple renommage des séries.
- [x] **Validation datée du 27 décembre, sur la version alors rendue :** les **sept** chapitres affectés par les scripts partagés aboutissaient avec le code 0 : `capital.qmd`, `annexe-capital.qmd`, `branches-capital.qmd`, `rentabilite-capital.qmd`, `ccf-donnees.qmd`, `ccf-comparaison.qmd` et `ccf-decomposition.qmd`. Les journaux et HTML contrôlés ne contenaient aucune erreur R, référence `?@...`, bloc `Div ... unclosed` ou ancien code monétaire dans les calculs. Les libellés `CRC_MEUR`/`PYR_MEUR` et les valeurs 0,027/2,922 points étaient présents dans le HTML de rentabilité. Ce contrôle ne couvre pas les modifications du 28 décembre.
- [ ] L'inspection visuelle des HTML et le rendu/contrôle des PDF restent à faire ; les contrôles techniques ne les remplacent pas.

## Fichiers et artefacts

- Modifiés pour la correction des tendances : `branches-capital.qmd` et `R/capital_decomp.r`.
- Modifiés pour l'audit monétaire : `R/rentabilite_capital.r`, `rentabilite-capital.qmd`, `R/melodi_patrimoine.r`, `R/capital_a10.r`, `R/capital.r`, `R/ccf.r`, `capital.qmd` et `annexe-capital.qmd`.
- Modifiés le 28 décembre pour les revenus corrigés, les rendements réels et les figures de rentabilité : `R/rentabilite_capital.r` et `rentabilite-capital.qmd`.
- Mis à jour pour le suivi : `status.md` et `DIAGNOSTIC.md` (casse majuscule du fichier existant).
- Générés par les contrôles : les HTML de `capital`, `annexe-capital`, `branches-capital`, `rentabilite-capital`, `ccf-donnees`, `ccf-comparaison` et `ccf-decomposition` dans `_site/` ; aucun fichier intermédiaire `.knit.md` ou journal de rendu n'a été laissé à la racine du projet. Les rafraîchissements forcés ont aussi créé de nouveaux fichiers de cache non suivis dans `.sourcoise/R/` ; ils sont conservés pour revue, sans suppression ni commit.
- Aucun commit réalisé.
- Les autres points ouverts du diagnostic général, notamment ceux concernant `index.qmd`, les périmètres, la bibliographie et les anciens avertissements Typst, ne sont pas marqués comme résolus par ce suivi.

## Prochaine action recommandée

Inspecter visuellement les nouvelles figures de rentabilité et produire puis contrôler les PDF. Investiguer séparément la non-affichage des légendes `ofce_caption()` des ggplot sous `ggplot2` 4.0.5. Faire ensuite valider le choix d'inférence pour les IC pays. La section « Tendances » ne présente plus d'incohérence connue entre le modèle, les objets retournés, le tableau, la figure et le commentaire.
