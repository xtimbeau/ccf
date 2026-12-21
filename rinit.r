## rinit.r est exécuté par init_qmd(), normalement en début de qmd.
## On peut ajouter toute fonction ou toute option que l'on souhaite propager sur l'ensemble du projet.

library(knitr)
opts_chunk$set(
  fig.pos = "htb",
  out.extra = "",
  dev = "svg",
  dev.args = list(bg = "transparent"),
  out.width = "100%",
  fig.showtext = TRUE,
  message = qmd_message,
  warning = qmd_warning,
  echo = qmd_echo,
  error = TRUE)

library(tidyverse)
library(glue)
library(ggiraph)
library(ofce)
library(gt)
library(marquee)
library(countrycode)

systemfonts::add_fonts(system.file("fonts", "OpenSans", "OpenSans-Regular.ttf", package = "ofce"))
systemfonts::add_fonts(list.files(system.file("fonts", "Arimo", package = "ofce"), full.names = TRUE))
systemfonts::add_fonts(list.files(system.file("fonts", "Merriweather", package = "ofce"), full.names = TRUE))

options(
  OutDec = ".",
  ofce.base_size = 12,
  ofce.background_color = "transparent",
  ofce.source_data.src_in = "project",
  ofce.caption.ofce = FALSE,
  ofce.marquee = "munch",
  ofce.caption.srcplus = NULL,
  ofce.caption.wrap = 0,
  sourcoise.init_fn = ofce::init_qmd,
  sourcoise.grow_cache = Inf,
  ofce.output_extension = "xlsx",
  ofce.output_prefix = "ofce-")

showtext::showtext_opts(dpi = 192)
showtext::showtext_auto()

tooltip_css <-
  "font-family:Open Sans;
  background-color:snow;
  border-radius:5px;
  border-color:gray;
  border-style:solid;
  border-width:0.5px;
  font-size:9pt;
  padding:4px;
  box-shadow: 2px 2px 2px gray;
  r:20px;"

ggplot2::set_theme(ofce::theme_ofce())

if(knitr::is_html_output())
  ggplot2::update_theme(text = element_text(size = 10)) else
    ggplot2::update_theme(text = element_text(size = 8))

if(.Platform$OS.type == "windows")
  Sys.setlocale(locale = "fr_FR.utf8") else
    Sys.setlocale(locale = "fr_FR")

conflicted::conflict_prefer_all("dplyr", quiet = TRUE)
conflicted::conflicts_prefer(lubridate::year, .quiet = TRUE)
conflicted::conflicts_prefer(lubridate::month, .quiet = TRUE)

# codes pays Eurostat (ou ISO3) -> noms français ; les agrégats Eurostat sont traités à part
lbl <- function(x, format="eurostat") {
  custom <- c("EU27_2020" = "EU27")
  if(is.null(format))
    if(is.null(dim(x)))
      fmt <- ifelse(max(stringr::str_length(x))==2, "eurostat", "iso3c")
  else
    fmt <- ifelse(max(stringr::str_length(x[,1]))==2, "eurostat", "iso3c")
  else
    fmt <- format
  if(is.null(dim(x)))
    return(countrycode(x, fmt, "country.name.fr", custom_match = custom))
  x |>
    mutate(across(1, ~countrycode(.x, fmt, "country.name.fr", custom_match = custom)))
}

# date de téléchargement d'un script de données, formatée pour les sources des graphiques
date_dl <- function(script) {
  d <- sourcoise::sourcoise_meta(script)$data_date |> lubridate::ymd_hms()
  stringr::str_glue("{lubridate::day(d)}/{lubridate::month(d)}/{lubridate::year(d)}")
}

# Allègement des widgets ggiraph. showtext dessine le texte en contours de glyphes : ce sont des chemins SVG
# (attribut d) à 6 décimales, qui représentent l'essentiel du poids de la page (plus de 90 % pour un
# graphique avec beaucoup d'étiquettes). On arrondit ces coordonnées (2 décimales par défaut, bien en dessous
# du pixel) et on retire les points consécutifs identiques. Désactivable avec options(ofce.svg_digits = NULL).
svg_arrondi <- function(svg, digits = getOption("ofce.svg_digits", 2)) {
  if(is.null(digits) || !is.character(svg) || length(svg) != 1)
    return(svg)
  # stringi : regmatches() est très lent sur un texte de plusieurs Mo
  chemins <- stringi::stri_extract_all_regex(svg, "d='[^']*'")[[1]]
  if(anyNA(chemins) || length(chemins) == 0)
    return(svg)
  nombres <- gregexpr("-?[0-9]+\\.[0-9]+", chemins)
  regmatches(chemins, nombres) <- lapply(
    regmatches(chemins, nombres),
    \(v) sub("\\.?0+$", "", sprintf(paste0("%.", digits, "f"), as.numeric(v))))
  # un point répété (L x y L x y) est inutile
  chemins <- gsub("(L [-0-9.]+ [-0-9.]+ )\\1+", "\\1", chemins, perl = TRUE)
  # recollage : le texte entre les chemins, puis les chemins arrondis
  entre <- stringi::stri_split_regex(svg, "d='[^']*'")[[1]]
  paste0(c(rbind(entre, c(chemins, ""))), collapse = "")
}

knit_print.girafe <- function(x, ...) {
  if(knitr::is_html_output())
    x$x$html <- svg_arrondi(x$x$html)
  NextMethod()
}
registerS3method("knit_print", "girafe", knit_print.girafe, envir = asNamespace("knitr"))
