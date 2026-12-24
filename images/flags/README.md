# Drapeaux circulaires pour les axes des graphiques

Les fichiers `xx.svg` sont les icônes circulaires distribuées avec **gt 1.4.0**
(`gt:::flag_tbl`, utilisé par `gt::fmt_flag()`), copiées sans modification depuis
l'installation R du projet le 23 décembre 2026. Les noms de fichiers sont les
codes ISO 3166-1 alpha-2 en minuscules ; `gr.svg` sert notamment au code
Eurostat `EL` et `eu.svg` à l'agrégat `EU27_2020`.

- Distribution : https://github.com/rstudio/gt/tree/v1.4.0/data-raw/flags_svg
- Version de gt : 1.4.0, tag `v1.4.0` (commit `2be0fd16222a4e26e1859e4c0d5274ecce6f32cc`).
- Licence de gt : MIT, copyright 2018-2026 Posit Software, PBC ; texte complet
  dans `LICENSE.gt.md` et https://github.com/rstudio/gt/blob/v1.4.0/LICENSE.md.
- Origine graphique : cette collection reprend les icônes de
  **circle-flags 1.0.0** par HatScripts,
  https://github.com/HatScripts/circle-flags/tree/gh-pages/flags.
  Révision upstream contrôlée : `0f94d537e974943ed747e05f9f2c97b4320f85b4`
  (1er décembre 2026). Licence MIT, copyright 2026 HatScripts ; texte complet
  dans `LICENSE.circle-flags.md` et
  https://github.com/HatScripts/circle-flags/blob/gh-pages/LICENSE.md.
  Vérification du 23 décembre 2026 : les 28 fichiers correspondent octet par
  octet à gt v1.4.0 ; 26 correspondent aussi à la révision circle-flags ci-dessus.
  `es.svg` et `mt.svg` conservent la version distribuée par gt, antérieure aux
  simplifications upstream. Les deux notices MIT sont donc conservées.

Ces fichiers sont versionnés pour que les rendus HTML et Typst/PDF soient
locaux et reproductibles : `marquee` ne télécharge rien pendant le dessin.
Les 28 SVG occupent environ 14 Ko au total. Les licences ci-dessus doivent
accompagner toute redistribution des icônes.
