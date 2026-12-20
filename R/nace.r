library(tidyverse)
library(eurostat)

# Nomenclature des branches : A64 (niveau fin) et A10 (niveau agrégé).
# Les codes A64 sont ceux de nama_10_a64 (Eurostat) ; la section NACE (lettre) donne l'A10.
a64_codes <- c(
  "A01", "A02", "A03", "B",
  "C10-C12", "C13-C15", "C16", "C17", "C18", "C19", "C20", "C21", "C22", "C23", "C24", "C25",
  "C26", "C27", "C28", "C29", "C30", "C31_C32", "C33",
  "D35", "E36", "E37-E39", "F",
  "G45", "G46", "G47", "H49", "H50", "H51", "H52", "H53", "I",
  "J58", "J59_J60", "J61", "J62_J63", "K64", "K65", "K66", "L68",
  "M69_M70", "M71", "M72", "M73", "M74_M75", "N77", "N78", "N79", "N80-N82",
  "O84", "P85", "Q86", "Q87_Q88", "R90-R92", "R93", "S94", "S95", "S96", "T", "U")

sections <- tribble(
  ~section, ~a10, ~m,     ~hi,     ~hifi,  ~hfi,
  "A", "A",   TRUE,       TRUE,      TRUE,  TRUE,
  "B", "B-E", TRUE,       TRUE,      TRUE,  TRUE,
  "C", "B-E", TRUE,       TRUE,      TRUE,  TRUE,
  "D", "B-E", TRUE,       TRUE,      TRUE,  TRUE,
  "E", "B-E", TRUE,       TRUE,      TRUE,  TRUE,
  "F", "F",   TRUE,       TRUE,      TRUE,  TRUE,
  "G", "G-I", TRUE,       TRUE,      TRUE,  TRUE,
  "H", "G-I", TRUE,       TRUE,      TRUE,  TRUE,
  "I", "G-I", TRUE,       TRUE,      TRUE,  TRUE,
  "J", "J",   TRUE,       TRUE,      TRUE,  TRUE,
  "K", "K",   TRUE,       TRUE,      FALSE, FALSE,
  "L", "L",   TRUE,       FALSE,     FALSE, TRUE,
  "M", "M_N", TRUE,       TRUE,      TRUE,  TRUE,
  "N", "M_N", TRUE,       TRUE,      TRUE,  TRUE,
  "O", "O-Q", FALSE,      TRUE,      TRUE,  TRUE,
  "P", "O-Q", FALSE,      TRUE,      TRUE,  TRUE,
  "Q", "O-Q", FALSE,      TRUE,      TRUE,  TRUE,
  "R", "R-U", TRUE,       TRUE,      TRUE,  TRUE,
  "S", "R-U", TRUE,       TRUE,      TRUE,  TRUE,
  "T", "R-U", TRUE,       TRUE,      TRUE,  TRUE,
  "U", "R-U", TRUE,       TRUE,      TRUE,  TRUE ) |>
  mutate(l20 = label_eurostat(section, dic="nace_r2"),
         l10 = label_eurostat(a10, dic="nace_r2"))


nace <- tibble(a64 = a64_codes) |>
  mutate(
    section = str_sub(a64, 1, 1),
    # code utilisé par Eurostat dans les tables de stocks quand la branche A64 est une section entière
    a64_stock = case_when(
      a64 == "D35" ~ "D",
      a64 == "L68" ~ "L",
      a64 == "O84" ~ "O",
      a64 == "P85" ~ "P",
      .default = a64)) |>
  left_join(sections, by = "section") |>
  mutate(
    l64 = label_eurostat(a64, dic = "nace_r2"),
    l10 = label_eurostat(a10, dic = "nace_r2"))

# Niveau intermédiaire A21 : les sections NACE (lettres A à U)
a21 <- LETTERS[1:21]

nace10 <- nace |>
  distinct(a10) |>
  mutate(l10 = label_eurostat(a10, dic = "nace_r2"))

# Pays : UE27 classés par population (demo_pjan), plus agrégats de référence
pop <- "demo_pjan" |>
  get_eurostat(filters = list(sex = "T", age = "TOTAL")) |>
  select(geo, time, pop = values)

pays <- pop |>
  filter(year(time) == 2024, geo %in% eurostat::eu_countries$code) |>
  arrange(desc(pop)) |>
  pull(geo)

pays_ref <- c("EU27_2020", "EA20")

pays6 <- intersect(pays, eurostat::ea_countries$code)[1:6]
pays8 <- intersect(pays, eurostat::ea_countries$code)[1:8]

return(list(nace = nace, nace10 = nace10, a21 = a21, pays = pays, pays_ref = pays_ref, pays6 = pays6))
