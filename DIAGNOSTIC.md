# Diagnostic et état du document — consommation de capital fixe

**Date du diagnostic :** 30 décembre 2026

**Document principal :** `index.qmd`

**Suivi opérationnel :** `status.qmd`

**Annexe de suivi :** `annexe-etat.qmd`, qui inclut `status.qmd`

**Ancien suivi :** `status.md` est conservé inchangé comme historique.

## Objet et limites

Ce diagnostic remplace les anciens renvois à un `index.qmd` d'environ 1 200 lignes, qui ne correspond plus au livre actuel. Il s'appuie sur la lecture des sources, le contrôle automatique IFE, l'inspection des HTML déjà présents dans `_site/`, la configuration Quarto et `git status`/`git diff`.

Cette passe ne refait pas tous les calculs économiques, n'aboutit pas à un nouveau rendu complet et n'effectue ni inspection visuelle dans un navigateur ni relecture PDF page par page. Les constats sur les HTML sont datés et doivent être renouvelés après modification des sources. Les cases non cochées dans `status.qmd` restent à traiter.

Sur ce système de fichiers, `diagnostic.md` et `DIAGNOSTIC.md` désignent le même fichier ; le fichier suivi par Git est `DIAGNOSTIC.md`.

## Synthèse

**Le document n'est pas prêt pour publication.** Les travaux récents ont amélioré l'introduction, le PIM français, les formateurs et plusieurs contrôles comptables. Ils n'effacent pas les erreurs de rendu et les points de fond ci-dessous.

| Niveau | Constat principal | Preuve actuelle |
|---|---|---|
| Corrigé | L'annexe de rentabilité produit six graphiques pour les six grands pays | rendu HTML temporaire contrôlé le 30 décembre ; PDF Typst produit, relecture visuelle restant à faire |
| Bloquant | Des renvois du livre sont non résolus | `_site/ccf-decomposition.html`, `_site/ccf-donnees.html` |
| Bloquant pour publier | Le HTML complet du livre et sa relecture visuelle restent à valider ; le PDF Typst a abouti mais n'a pas été relu page par page | rendus temporaires du 30 décembre ; autres renvois et contenu du livre à contrôler |
| À corriger | La note de période est identique pour toutes les périodes | `R/setup.r:38-41` |
| À corriger | Des commentaires chiffrés et des descriptions de figures ne concordent pas avec le code | `ccf-decomposition.qmd:395`, `rentabilite-capital.qmd:294-302` |
| À corriger | Douze TODO, un résumé provisoire et une référence Insee à sourcer | emplacements listés plus bas ; `_quarto.yml:12-17` |
| À valider | Inférence du panel, légendes ggplot, couverture et valeurs extrêmes | sources et réserves détaillées plus bas |

## 1. Points bloquants confirmés

### 1.1 Annexe de rentabilité corrigée pour six pays

La version antérieure mélangeait `pays6` et `lbl(rc$pays6)`, ce dernier objet étant absent de `rc`. Elle produisait une erreur `countrycode()` puis `object 'graphiques_branches_pays' not found`, tout en annonçant 27 pays.

Le 30 décembre, le périmètre a été aligné sur `pays6` : Allemagne, France, Italie, Espagne, Pays-Bas et Belgique. Les libellés et les ancres PDF utilisent ce même vecteur, les textes annoncent six graphiques et les huit branches sont étiquetées en français. La phrase de `rentabilite-capital.qmd` qui renvoyait à l'annexe a également été alignée.

**Contrôles effectués :** le HTML temporaire contient six onglets, six panneaux et six widgets `girafe`, sans erreur `countrycode()`, sans `graphiques_branches_pays` manquant et sans référence non résolue dans cette annexe. Chaque graphique contient huit branches, trois périodes et deux composantes. Le PDF Typst complet de 94 pages a abouti avec un code de sortie 0 ; l'annexe occupe les pages 77-83 et chaque pays a sa page avec sa figure et sa légende, de la page 78 à 83.

**Reste à faire :** inspecter visuellement les onglets et infobulles dans un navigateur et relire les pages PDF. Le HTML de `_site/` n'a pas été remplacé par ces rendus temporaires. Un avertissement Typst préexistant sur une équation TeX d'un autre chapitre subsiste.

### 1.2 Renvois non résolus et renvois littéraux

Les HTML du livre contiennent des appels marqués `quarto-unresolved-ref` :

- `ccf-decomposition.qmd:82` appelle `@fig-decomp` ;
- `ccf-decomposition.qmd:406` appelle `@tbl-decomp-a64` ;
- `ccf-donnees.qmd:14,71,115` appelle `@tbl-couverture` et `@tbl-manquant`.

Les ancres cibles existent dans les HTML (`fig-decomp`, `tbl-decomp-a64`, `tbl-couverture`, `tbl-manquant`), mais les appels ne sont pas résolus. Il faut examiner la chaîne de rendu et les identifiants effectivement générés, pas seulement vérifier que les labels sont écrits dans les QMD.

En outre, les notes `gt` de `branches-capital.qmd:93,353` contiennent littéralement `@fig-effets-pays` et `@tbl-reg-k` dans le HTML. Une recherche limitée à `?@...` ne détecte pas ces défauts.

**Action :** reproduire ces cas dans un rendu complet, corriger les appels ou utiliser des liens explicites dans les notes `gt`, puis rechercher à la fois `quarto-unresolved-ref`, `?@...` et les références littérales.

### 1.3 Validation HTML/PDF à terminer

Une tentative antérieure de rendu du 30 décembre avec `--output-dir` absolu a traité les 14 fichiers alors configurés, puis a échoué au déplacement final :

```text
rename '/Users/xt/github/ccf/index.html' -> '/tmp/.../intro-final-book/index.html'
```

Le 30 décembre, un rendu HTML du livre et un PDF Typst de 94 pages ont abouti dans le dossier temporaire avec des codes de sortie 0. Cela ne constitue pas une validation complète : il faut inspecter les autres HTML, rechercher les erreurs R et relire visuellement les deux formats. Les HTML de `_site/` n'ont pas été remplacés ; les PDF de `doc/` restent des sources documentaires.

**Action :** contrôler le HTML complet et tous ses renvois, rechercher les erreurs R et relire visuellement le HTML et le PDF. Les erreurs R peuvent être incorporées au HTML sans faire échouer le code de sortie.

## 2. Corrections de fond et de forme prioritaires

### 2.1 Note de période

`R/setup.r:38-41` définit `note_periode()` avec deux branches qui renvoient exactement le même texte « Moyenne 2008-2018 ». La note est appelée sept fois :

- `ccf-comparaison.qmd:155,242` ;
- `ccf-decomposition.qmd:75,107,177,279,384`.

**Action :** renvoyer une chaîne vide ou une note propre à l'année pour 2024 et 2019, conserver la note détaillée pour 2008-2018, puis contrôler les sept légendes dans les trois onglets.

### 2.2 Comptes de contributions A64

`ccf-decomposition.qmd:395` affirme notamment que G47 est positif dans 16 pays sur 18 et « n'est jamais négatif », et regroupe plusieurs branches dans une fourchette de 14 à 15 pays négatifs. Les calculs précédents et les infobulles déjà rendues donnent au contraire :

| Branche | Constat à reconfirmer avant réécriture |
|---|---|
| G47 | 17 contributions positives, 1 négative |
| C26 | 18 contributions négatives |
| M71 | 18 contributions négatives |
| G46 | 16 contributions négatives |
| M69_M70 | 16 contributions négatives |
| J61 | 17 contributions négatives |

**Action :** recalculer ces comptes sur la version actuelle des données et du périmètre, puis réécrire le paragraphe. Ne pas simplement remplacer les anciens nombres par ceux du tableau sans nouveau contrôle.

### 2.3 Sous-structure française M-N

`ccf-decomposition.qmd:397-406` présente N77 (+0,6 point) et M72 (+0,4 point) dans la sous-structure française, tandis que le total M-N affiché est d'environ +0,6 point et la sous-structure totale d'environ +0,3 point. Les contributions négatives de compensation doivent être explicitées.

**Action :** recalculer toutes les contributions A64 dans M-N pour la France et faire une réconciliation explicite avec les totaux A10/A64. Ne pas présenter N77 et M72 comme une simple addition.

### 2.4 Figure de rentabilité simple

`rentabilite-capital.qmd:294` décrit `fig-rentabilite-simple` avec B1N/K, B2A3N/K et B2A3Nc/K. Mais `series_simples` aux lignes 296-298 ne contient que `r_b2a3n` et `r_b2a3nc`. B1N/K est dans `fig-rentabilite-vab`.

**Action :** choisir si B1N/K doit être ajouté à la figure ou retiré du texte alternatif et de la note, puis aligner les valeurs commentées et les échantillons. Les anciens suivis qui affirmaient que les trois séries étaient présentes sont obsolètes.

### 2.5 Introduction et PIM

Les corrections demandées aux lignes 3, 9-13, 15 et 26 de `index.qmd` sont appliquées. Restent à traiter lors d'une relecture séparée :

- `index.qmd:7` : affirmation trop forte sur le double compte et la réduction des différences internationales à la productivité globale des facteurs ; coquilles également présentes ;
- `index.qmd:24` : « peut être » et espaces terminaux ;
- `index.qmd:100` : R-U inclut T et U, donc toutes les activités non marchandes ne sont pas exclues ;
- `index.qmd:159-163` : ne pas déduire un taux technologique de dépréciation du seul ratio CCF/stock ; documenter la méthode des intervalles et ne pas surinterpréter les coefficients de composition ;
- `index.qmd:167-169,242` : conserver le caractère mécanique et partiel du contrefactuel, sans affirmer que la réévaluation augmente toujours ;
- `pim-france.qmd:68` : le renvoi combine effets de branche et tendances, alors que le modèle retenu est `reg_panel_hors_fr` avec effets année ; clarifier la référence méthodologique ;
- `pim-france.qmd:237` : les sensibilités à l'initialisation, à la composition et au modèle restent à réaliser.

La note de rangs de `index.qmd:28` est correcte dans le HTML contrôlé, mais ses valeurs sont dupliquées en dur alors que des objets de rang existent dans le chunk. Une prochaine passe peut les rendre dynamiques sans changer le fond.

### 2.6 Rédaction, sources et conformité

- `_quarto.yml:12-17` contient encore un résumé commençant par « Squelette ».
- `ccf-decomposition.qmd:391` contient une attribution à l'Insee avec un TODO de référence ; ajouter la source vérifiée ou reformuler.
- Douze occurrences TODO/FIXME sont recensées : `annexe-capital.qmd:166` ; `capital.qmd:65,285,461,524,620` ; `ccf-comparaison.qmd:64,161,248` ; `ccf-decomposition.qmd:391` ; `ccf-donnees.qmd:7,115`.
- `annexe-ia.qmd:78` annonce « sept conversations » alors que neuf libellés sont configurés aux lignes 14-23.
- `annexe-ia.qmd:12` contient un chemin absolu signalé par le contrôle IFE.
- `index.qmd:7,24,211` ont des espaces terminaux ; `git diff --check` échoue sur ces lignes.
- Les libellés de branches produits par `R/nace.r` restent parfois en anglais et doivent être harmonisés.
- Les années 2024, 2022 et 2023 restent dispersées (`R/setup.r:31,57`, `R/ccf.r`, `ccf-donnees.qmd`) : les justifier et documenter leur usage plutôt que les harmoniser artificiellement.

## 3. Réserves méthodologiques et points à valider

### 3.1 Inférence du panel

Les effets pays du panel utilisent une covariance HC1 groupée par pays × branche, avec 215 groupes et une loi de Student à 214 degrés de liberté (`branches-capital.qmd:249-250`, `R/capital_decomp.r`). Ce choix autorise hétéroscédasticité et autocorrélation dans chaque série, mais ignore la corrélation entre branches d'un même pays. Il influence également l'introduction via les objets d'effets pays.

**Action :** faire arbitrer ce choix par un humain et documenter la méthode retenue. Ne pas présenter les intervalles comme validés par le seul contrôle technique.

### 3.2 Rentabilité et changes

`B2A3Nc` utilise une imputation `SELF_DC × D1/SAL_DC`, pas une ventilation observée du revenu mixte ni la formule OCDE stricte. Les agrégats corrigés ont leur propre échantillon. Pour les pays hors zone euro, les valeurs en euros incorporent des taux de change historiques ; le passage au réel par IPCH ne les isole pas. Le stock net moyen n'est pas le stock productif du manuel OCDE.

Ces réserves sont partiellement documentées dans `rentabilite-capital.qmd` et doivent rester visibles dans les commentaires et légendes.

### 3.3 Couverture et valeurs extrêmes

Plusieurs formulations de couverture généralisent des mesures ponctuelles à des intervalles (« 1996-2000 », « à partir de 2001 »). Vérifier toutes les années avant de conserver ces formulations. Les valeurs bulgares d'intensité autour de 3 470 % et l'échelle tronquée à 500 % dans `capital.qmd` demandent un contrôle des unités, des codes et de la lisibilité ; ne pas supprimer silencieusement les observations.

### 3.4 Légendes et présentation

Les textes `ofce_caption()` sont présents dans le code et dans certains objets ggplot, mais les sources/notes de plusieurs ggplot ne sont pas visibles dans les HTML examinés. Ce point doit être investigué dans le navigateur et dans la chaîne `girafy()`/SVG. Les notes de tableaux `gt` ne prouvent pas que celles des ggplot s'affichent.

La palette de `fig-intro-d1-van` (`index.qmd:210,228-230`) utilise encore `cols4all::c4a("tableau.20")` ; le calcul précédent donnait un contraste de 1,72:1 pour le bleu clair simulé sur fond blanc, contre 6,81:1 et 5,42:1 pour `ofce_palette(2)`. Arbitrer et contrôler visuellement avant modification.

## 4. Travaux récents et contrôles acquis

### 4.1 Vérifiés dans cette passe

- `index.qmd` : corrections conceptuelles des lignes 3, 9-13, 15 et 26 ; note de rangs présente ; « significativement » et « très nette » conservés.
- `_site/index.html` : appel de note `#fn1`, contenu de la note, lien « Figure 1 » vers `#fig-intro-ccf`, et zéro élément `quarto-unresolved-ref` dans cette page.
- `references.bib` : quatre entrées (`eurostat2013`, `ocde2009`, `timbeau2025`, `sna2025`) ; conversion `quarto pandoc --from=biblatex --to=csljson` réussie le 30 décembre.
- `_quarto.yml` : livre configuré avec introduction, chapitres de comparaison/capital/rentabilité, PIM et trois annexes scientifiques ; formats `wp-html` et `wp-typst` ; mode brouillon visible.
- Contrôle IFE automatique : un point « à corriger » (`annexe-ia.qmd:12`, chemin absolu) et quatre points « à vérifier » (trois alertes de cache, une alerte de titre dans `ccf-decomposition.qmd`). Ces alertes doivent être relues manuellement.

### 4.2 Acquis antérieurs à ne pas sur-vendre

- Le PIM français et ses contrôles de reproduction ont été documentés dans les travaux précédents : 224 cellules branche-année, reproduction à environ $10^{-10}$ million d'euros près. Ce sont des contrôles de cohérence comptable, pas une validation prévisionnelle indépendante ; ils doivent être relancés après modification des scripts.
- Les modèles de tendance et le panel distinct ont été alignés avec `branches-capital.qmd`. Ne pas confondre les modèles de tendance sans effets année avec le panel utilisé pour les effets pays.
- Les corrections monétaires et le calcul `B2A3Nc` sont présents dans `R/rentabilite_capital.r`. Les anciens nombres de cellules et agrégats ne sont pas tous recalculés dans cette passe ; ne pas les présenter comme fraîchement validés.
- Le filtre `_extensions/ofce/wp/_extensions/nbsp/nbsp.lua` non commité remplace le `RawInline` HTML par un `Span` Pandoc avec `white-space:nowrap`. Des tests antérieurs visaient à préserver les titres et métadonnées ; un rendu complet reste nécessaire.
- Les tuiles de `ccf-decomposition.qmd` sont maintenant décrites comme contributions à l'effet intra-branche, pas comme décomposition de l'écart total. Les références UE27 et pool de pays sont également mieux distinguées.

## 5. Anciens constats à ne plus reprendre tels quels

- Les anciens renvois à `index.qmd:350-1163` sont obsolètes : les passages ont été déplacés vers `ccf-comparaison.qmd`, `ccf-decomposition.qmd`, `capital.qmd` et les annexes.
- La bibliographie n'est plus réduite à `eurostat2013`.
- L'ancien poids d'environ 91 Mo pour `_site/index.html` est obsolète : il fait environ 5 Mo dans l'artefact contrôlé. Les plus lourds sont désormais `capital.html` (~44 Mo), `ccf-decomposition.html` (~36 Mo), `ccf-comparaison.html` (~30 Mo) et `annexe-capital.html` (~25 Mo).
- Les affirmations selon lesquelles `fig-rentabilite-simple` contient trois séries ou qu'une note Quarto avec renvoi suit `fig-rentabilite-total-pays` ne correspondent plus aux sources actuelles.
- Les alertes de cache automatiques ne signifient pas que les fichiers sont absents : `.sourcoise/R/` contient de nombreux fichiers et certains sont suivis par Git. Vérifier la fraîcheur et la convention attendue avant de committer ou supprimer quoi que ce soit.
- L'alerte automatique de titre dans `ccf-decomposition.qmd` ne correspond pas à un `labs(title=)` évident ; examiner le code généré avant de modifier le graphique.

## 6. État Git au moment du diagnostic

Avant la création des fichiers de suivi, les modifications non commitées étaient :

```text
 M _extensions/ofce/wp/_extensions/nbsp/nbsp.lua
 M branches-capital.qmd
 M ccf-comparaison.qmd
 M index.qmd
 M references.bib
```

Les commits récents repérés sont `c58d669` (PIM et introduction), `32ec190` (annexes) et `77719c8` (formateurs), avec `HEAD` sur la branche `book`. Aucun commit n'a été réalisé pendant ce diagnostic.

Les fichiers `_site/*.html`, les HTML racine et plusieurs artefacts sont ignorés par `.gitignore`. Ne pas les confondre avec les sources à committer. Les copies des anciens `status.md` et `DIAGNOSTIC.md` ont été conservées hors du dépôt dans le répertoire temporaire de l'assistant.

## 7. Checklist de validation avant diffusion

- [x] Corriger l'annexe de rentabilité pour six pays et vérifier les six graphiques dans le HTML temporaire et le PDF ; inspection visuelle restant à faire.
- [ ] Éliminer les erreurs R et les références non résolues/littérales dans tout le livre.
- [ ] Corriger la note de période et réconcilier les commentaires chiffrés avec les données.
- [ ] Aligner textes, code, figures et échantillons de rentabilité.
- [ ] Terminer la relecture scientifique de l'introduction, du PIM et des réserves de méthode.
- [ ] Traiter les TODO, le résumé, les sources et les libellés.
- [ ] Faire arbitrer l'inférence et inspecter les légendes dans le navigateur.
- [x] Produire un HTML complet abouti et un PDF Typst avec des codes de sortie 0.
- [ ] Inspecter le HTML complet et relire le PDF page par page.
- [ ] Relancer le contrôle IFE et vérifier manuellement les caches `sourcoise`.
- [ ] Actualiser `status.qmd`, `DIAGNOSTIC.md` et `annexe-etat.qmd`, puis retirer l'annexe de suivi de la version publique.
