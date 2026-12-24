# Diagnostic et suivi des corrections — consommation de capital fixe

**Date du diagnostic :** 18 décembre 2026\
**Document principal :** `index.qmd`\
**Scripts de données :** `R/ccf.r`, `R/nace.r`, `R/capital.r`

Les cases non cochées correspondent aux corrections encore à faire. Les numéros de ligne renvoient à l'état actuel des fichiers et pourront bouger après édition. Les constats chiffrés reprennent les calculs déjà effectués sur les données chargées ; ils doivent être revérifiés si le périmètre ou les données changent.

## Synthèse

Le dernier rendu HTML et PDF aboutit. Les cinq ancres du chapitre sur le capital sont présentes et aucun renvoi croisé non résolu n'a été détecté. La convention « stock net de capital de fin d'année » est maintenant appliquée partout et l'identité annuelle entre les trois ratios est vérifiée à la précision machine.

Les priorités sont maintenant :

1.  corriger une note de période erronée et plusieurs affirmations chiffrées dans le commentaire ;
2.  clarifier les références, périmètres et années utilisés dans les comparaisons ;
3.  terminer les commentaires, la bibliographie et les mentions provisoires ;
4.  traiter les avertissements techniques puis refaire un rendu complet.

## 1. Corrections prioritaires avant publication

### 1.1 Note « Moyenne 2008-2018 » affichée dans tous les onglets

- [ ] **Corriger `note_periode()` dans `index.qmd:40-43`.**

Les deux branches du `if_else()` renvoient actuellement le même texte. La note décrivant la moyenne 2008-2018 apparaît donc aussi dans les légendes 2024 et 2019. Elle est utilisée dans sept légendes, notamment aux lignes 350, 437, 517, 628, 698, 798 et 883.

**Correction proposée :** renvoyer `""` lorsque `p != "2008-2018"`, comme le fait déjà `note_periode_k()` aux lignes 62-65. Vérifier ensuite les sept légendes dans les trois onglets.

### 1.2 Affirmations sur le signe des contributions par branche

- [ ] **Réécrire le paragraphe de `index.qmd:894` à partir des comptes par branche.**

Pour 2024, parmi les 18 pays autres que la France, les calculs donnent :

| Branche | Constat calculé | Problème dans le texte actuel |
|------------------------|-----------------------:|------------------------|
| G47 — commerce de détail | 17 contributions positives, 1 négative | Le texte dit « 16 pays sur 18 » et « jamais négatif » |
| C26 — électronique | 18 contributions négatives | Le texte regroupe cette branche dans une fourchette de 14 à 15 |
| M71 — ingénierie | 18 contributions négatives | Même problème |
| G46 — commerce de gros | 16 contributions négatives | La fourchette de 14 à 15 est incorrecte |
| M69_M70 — activités juridiques et comptables | 16 contributions négatives | La fourchette de 14 à 15 est incorrecte |
| J61 — télécommunications | 17 contributions négatives | À rendre cohérent avec `index.qmd:890`, qui indique déjà 17 sur 18 |

**Correction proposée :** donner les comptes exacts branche par branche, ou supprimer les comptes du commentaire général. Ne pas conserver « jamais négatif » pour G47.

### 1.3 Commentaire de la sous-structure française dans M-N

- [ ] **Recalculer puis réécrire le passage de `index.qmd:900`.**

Le commentaire additionne visuellement N77 et M72 sans rendre compte des contributions négatives de compensation. Les ordres de grandeur déjà calculés pour la France en 2024 sont :

- sous-structure totale : environ **+0,58 point** ;
- contribution de l'ensemble M-N : environ **+0,74 point** ;
- N77 seul : environ **+0,56 point** ;
- M72 : environ **+0,4 point** selon le commentaire actuel.

Ces termes ne peuvent pas être présentés comme une simple addition sans expliquer les autres contributions négatives.

**Correction proposée :** recalculer toutes les contributions A64 dans M-N pour la France, identifier les compensations, puis réécrire le paragraphe avec des termes qui se réconcilient explicitement avec le total.

### 1.4 Mentions provisoires et bibliographie incomplète

- [ ] Supprimer ou traiter les neuf `TODO` repérés dans `index.qmd:93`, `99`, `202`, `259`, `356`, `443`, `890`, `1113` et `1163`.
- [ ] Remplacer le résumé provisoire commençant par « Squelette » dans l'en-tête YAML de `index.qmd`.
- [ ] Ajouter la référence Insee aux *Comptes de la Nation en 2023* et son appel de citation à `index.qmd:890`, ou reformuler sans attribution tant que la source n'est pas vérifiée.
- [ ] Compléter `references.bib`, qui ne contient actuellement que `eurostat2013`.
- [ ] Relire les commentaires encore à rédiger sur les évolutions longues, la branche L, la dispersion A64 et la décomposition en logs du chapitre capital.

## 2. Cohérence méthodologique et lisibilité des comparaisons

### 2.1 Périmètre variable dans les séries agrégées

- [x] **Risque documenté dans le code et périmètre des six pays validé pour `ccf_m` (`R/ccf.r`, utilisé par `fig-total` dans `index.qmd:211-256`).**

Les agrégats `m`, `mhi`, `mhfi` et `mhifi` somment les branches A10 publiées à chaque date, sans imposer un périmètre constant. Le risque général de rupture lorsqu'une branche apparaît ou disparaît demeure donc pour d'autres pays ou d'autres périodes ; un commentaire d'avertissement a été ajouté dans `R/ccf.r`.

**Validation du 18 décembre 2026 :** pour les six pays de `fig-total` — Allemagne (`DE`), France (`FR`), Italie (`IT`), Espagne (`ES`), Pays-Bas (`NL`) et Belgique (`BE`) — les listes exactes de branches sont constantes sur toute la période 1995-2025, sans année manquante : 9 lignes pour `m`, 8 pour `mhi` et `mhfi`, 7 pour `mhifi`. `ens` utilise directement le `TOTAL` publié par Eurostat. Le recalcul des agrégats à partir des lignes sources reproduit exactement `ccf_m` pour les six pays et toutes les années.

**Point encore ouvert pour le périmètre général :** si le graphique est étendu à d'autres pays ou périodes, refaire le contrôle de constance ou privilégier un périmètre constant par pays ; documenter alors la couverture dans `ofce_caption()`. Ce contrôle porte sur les agrégats A10 effectivement additionnés, pas sur la constance du détail A64 sous-jacent.

### 2.2 Références différentes dans les décompositions A10 et A64

- [ ] **Clarifier ou harmoniser les références de `tbl-decomp` et `tbl-decomp-a64` (`index.qmd:458-632`).**

La décomposition A10 utilise l'UE27 officielle, tandis que l'A64 utilise la somme de 19 pays disposant des 57 branches retenues sur les trois périodes. Pour la France en 2024, l'écart est d'environ **+1,67 point contre l'UE27 en A10**, contre **+1,82 point contre la référence des 19 pays en A64**.

Le texte de `index.qmd:524` explique le choix de la référence A64, mais il faut éviter que le lecteur compare directement des écarts calculés sur des bases différentes.

**Correction proposée :** soit harmoniser pays, branches et référence, soit intituler très explicitement chaque tableau et préciser quels chiffres sont ou ne sont pas directement comparables. Conserver `fig-decomp` sur une base strictement commune si l'objectif est d'isoler la sous-structure.

### 2.3 Interprétation des tuiles par rapport à la France

- [ ] **Préciser la portée de `fig-intra-tuiles` (`index.qmd:808-885`).**

Chaque case calcule `w_pays × (rho_pays - rho_FR)`. La somme des cases donne donc un effet intra-branche avec les poids du pays, pas l'écart total de CCF/VAB avec la France : il manque notamment le terme de structure associé aux différences de poids.

**Correction proposée :** préciser dans le texte et la légende que les tuiles ne somment pas à l'écart total, et ajouter un graphique de structure ou une décomposition complète si une lecture additive est souhaitée. Vérifier que le titre et le commentaire ne laissent pas entendre le contraire.

### 2.4 Bases de pays A64 différentes selon les chapitres

- [ ] **Distinguer explicitement les deux bases A64 dans le texte et les légendes.**

La décomposition de CCF repose sur 19 pays (`pays64`, `index.qmd:540-547`). Les taux rapportés aux stocks reposent sur huit pays (`pays_a64`, `index.qmd:1122`) : Autriche, Bulgarie, Tchéquie, Grèce, Finlande, Lettonie, Suède et Slovaquie. La Suède appartient à la base des stocks mais pas à celle de la décomposition CCF ; la France ne publie les stocks qu'au niveau de la section K.

**Correction proposée :** donner la liste ou une note de périmètre dans chaque chapitre concerné et expliquer les exclusions. Ne pas utiliser « A64 » seul comme si les deux échantillons étaient identiques.

### 2.5 Trois années de référence coexistent

- [ ] **Justifier et centraliser les années de référence.**

Trois années sont actuellement utilisées : 2024 pour la CCF (`an_ref`, `index.qmd:33`), 2022 pour les stocks (`an_k`, `index.qmd:59` et `R/capital.r:67-78`), et 2023 en dur pour la couverture et `tbl-manquant` (`R/ccf.r:106-158`, `index.qmd:153-186`).

Ces différences peuvent être justifiées par les disponibilités Eurostat, mais elles doivent être explicites et ne pas apparaître comme des incohérences.

**Correction proposée :** définir une année de couverture nommée, l'utiliser partout au lieu du `2023` en dur, et expliquer dans le texte pourquoi elle diffère de 2024 et 2022 si c'est bien le cas.

### 2.6 Valeurs extrêmes d'intensité capitalistique

- [ ] **Vérifier les valeurs extrêmes de `fig-intensite`, notamment la construction bulgare autour de 3 487 % de la VAB.**

Contrôler d'abord les unités, les codes de branche et les observations sources. Ces valeurs peuvent comprimer l'échelle commune et dominer la lecture.

**Correction proposée :** corriger une erreur de données s'il y en a une ; sinon, choisir une représentation qui reste lisible tout en signalant explicitement les valeurs hors échelle. Ne pas supprimer silencieusement les observations.

## 3. Points techniques et de conformité

### 3.1 Libellés de branches

- [ ] Harmoniser les libellés de branches, encore en anglais dans plusieurs graphiques, notamment ceux qui utilisent `l64` dans `fig-taux-a64` (`index.qmd:1124-1157`).
- [ ] Conserver les codes A10/A64 lorsque cela aide le renvoi aux tableaux Eurostat, avec des libellés français compréhensibles.

### 3.2 Erreurs Typst des tabsets avec apostrophes dans les titres

- [ ] **Corriger les titres de `fig-total`, `fig-intra-branches` et `fig-intra-tuiles` pour le PDF.**

Le contrôle des caches `execute-results/typ.json` a révélé des erreurs `tabsetize()`/`parse()` : les apostrophes droites dans `fig.cap` terminent prématurément la chaîne R générée. Ces trois erreurs préexistent à l'ajout des séries temporelles et peuvent laisser des graphiques absents du PDF sans faire échouer le rendu. Le nouveau titre de `fig-intra-ts-branches` a reçu une apostrophe typographique pour éviter le même problème. Après le prochain rendu, vérifier que ces trois anciennes erreurs sont corrigées et que les figures sont bien présentes dans le PDF.

### 3.3 Avertissements sur les agrégats européens

- [ ] Reproduire et corriger les avertissements de `get_flags()` et `lbl()` pour `EU27_2020`.
- [ ] Vérifier le rendu des infobulles et des légendes de l'UE27 après correction, sans casser les facteurs de pays utilisés pour les tris.

### 3.4 Blocks Pandoc non fermés

- [ ] Localiser et fermer les blocs `div` signalés par Pandoc.

Le dernier journal contient trois avertissements `Div ... unclosed` pour le HTML et trois pour le Typst. Le rendu aboutit et Pandoc ferme implicitement les blocs, mais la structure du document reste à corriger, notamment autour des tabsets et des divisions `:::`.

### 3.5 Poids du HTML et résultat du contrôle automatique

- [ ] Réduire si possible le poids du [HTML](_site/index.html), environ 91 Mo, principalement à cause des nombreux widgets interactifs.

Le contrôle automatique IFE signale trois fichiers d'environ 91 Mo : `_freeze/index/execute-results/html.json`, `_site/index.html` et `.quarto/_freeze/index/execute-results/html.json`. **Ce ne sont pas des blocages Git dans l'état actuel**, car `.gitignore:7-9` et `.gitignore:16` les excluent ; `git check-ignore` le confirme. Le poids du HTML reste néanmoins un problème de performance et de diffusion.

### 3.6 Cache `sourcoise`

- [ ] Vérifier manuellement les trois alertes de cache émises pour `R/nace.r`, `R/ccf.r` et `R/capital.r`.

Des fichiers de cache existent bien dans `.sourcoise/R/` et apparaissent comme non suivis dans `git status`. Le script automatique ne les reconnaît pas à l'emplacement attendu. Avant commit, vérifier la convention de nommage/emplacement et ajouter les fichiers de cache requis selon le fonctionnement du projet, sans committer les anciens caches obsolètes.

## 4. Corrections déjà effectuées

- [x] **Stock net de fin d'année partout dans le chapitre capital.** `calcule_taux()` dans `R/capital.r:34-47` utilise `k_net` pour `taux_ccf = ccf / k_net` et `k_vab = k_net / vab`. Les anciens calculs avec stock moyen, stock retardé et `k_net_moy` ont été supprimés.
- [x] **Formule et texte alignés sur le code** dans `index.qmd:909-915` : les deux ratios utilisent le même $K_t^{net}$ de fin d'année.
- [x] **Précaution sur les moyennes 2008-2018 ajoutée** : les ratios annuels sont moyennés séparément, donc le produit des deux moyennes ne redonne pas nécessairement la moyenne de CCF/VAB.
- [x] **Légendes mises à jour** pour `fig-taux`, `fig-intensite` et `fig-taux-a64`.
- [x] **Identité annuelle vérifiée** sur 47 157 observations : erreur absolue maximale de `taux_ccf × k_vab - ccf_vab` égale à environ `3,55e-15`.
- [x] **Effet sur la couverture vérifié** : 1 623 taux deviennent disponibles parce que le stock de l'année précédente n'est plus requis ; aucune intensité précédemment disponible ne disparaît. Le taux Luxembourg C19 2011 devient indéfini, à juste titre, car le stock net de fin d'année et la CCF/VAB sont nuls dans cette observation.
- [x] **Structure en trois onglets appliquée au chapitre capital** : 2022, 2019 et moyenne 2008-2018 pour `tbl-couv-k`, `fig-couv-k`, `fig-taux`, `fig-intensite` et `fig-taux-a64`.
- [x] **Dernier rendu complet effectué** : HTML et PDF produits, Typst terminé, cinq ancres du capital présentes et aucun renvoi `?@...` détecté dans le HTML.

## 5. Points vérifiés sans anomalie à ce stade

- [x] L'algèbre des décompositions A10 et A64 est exacte, y compris `structure A64 = structure A10 + sous-structure`.
- [x] Les principaux chiffres FR–DE 2024 ont été confirmés : K64 +0,5 point, K65 +0,3, N77 −1,0, structure C29 −1,6, structure M72 +0,8, total intra-branche +2,8 et structure −0,4.
- [x] Les contributions K64 et K65 sont négatives dans les 18 autres pays en 2024 ; leurs contributions médianes combinées sont de −0,3, −0,7 et −1,5 point selon les trois périodes.
- [x] Les totaux commentés pour la Belgique, la Grèce, la Bulgarie, les Pays-Bas, la Slovaquie et l'Allemagne ont été confirmés.
- [x] Les classements et l'historique du ratio français de K65 ont été confirmés.
- [x] La France publie seulement la section K pour les stocks, pas K64/K65, et est exclu de `fig-taux-a64`.
- [x] **Séries temporelles de l'effet intra-branche français ajoutées** dans `index.qmd`, section `sec-intra-ts` : effet total en A10 (1995-2025) et A64 (1995-2024), références Allemagne et pool de 18 pays hors France, puis contributions A64 empilées pour sept branches principales et « Autres ». Les pays et branches sont figés ; les ratios à VAB nulle sont exclus des références. Les totaux de l'empilé et de la série A64 sont réconciliés à la précision machine. Les périmètres A10 et A64 ne sont pas strictement identiques : T et U restent dans `R-U` en A10, et l'intra A10 inclut la sous-structure.

Ces validations ne couvrent pas les paragraphes signalés en sections 1 et 2, qui restent à corriger.

## 6. Ordre de travail proposé

1.  **Exactitude :** corriger `note_periode()`, les signes par branche et le paragraphe M-N.
2.  **Méthode :** trancher les questions de référence, de périmètre constant, de base de pays et d'années de référence.
3.  **Rédaction :** traiter les TODO, le résumé, les libellés français et la référence Insee.
4.  **Technique :** corriger les `div`, les avertissements Eurostat et vérifier les caches.
5.  **Validation :** relancer `quarto render index.qmd`, inspecter le journal, le HTML et le PDF page par page, puis refaire le contrôle IFE.

## 7. Checklist du prochain rendu

- [ ] Aucune erreur R dans le journal et compilation Typst terminée.
- [ ] Aucun avertissement `Div ... unclosed`.
- [ ] Aucun `?@fig-...`, `?@tbl-...`, `?@sec-...` ou `?@eq-...` dans `_site/index.html`.
- [ ] Ancres `tbl-couv-k`, `fig-couv-k`, `fig-taux`, `fig-intensite` et `fig-taux-a64` présentes.
- [ ] Note de période correcte dans chacun des trois onglets.
- [ ] Chiffres du texte réconciliés avec les tableaux et graphiques après les éventuels changements de périmètre.
- [ ] PDF relu page par page, y compris les tableaux larges et les légendes.
- [ ] Contrôle automatique IFE relu en distinguant alertes réelles et fichiers déjà ignorés par Git.
