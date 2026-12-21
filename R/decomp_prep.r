# Préparation de la décomposition structure / intra-branche (A10 et A64), partagée par les chapitres
# qui l'utilisent. Chargé avec source() depuis _setup_decomp.qmd ; suppose que _setup.qmd a été exécuté
# (ccf_src, nace, pays, periodes, coupe, lbl).

# VAB totale du pays, par période
vab_tot_p <- map(periodes, \(p) ccf_src$ccf_a10 |>
                   filter(nace_r2 == "TOTAL") |>
                   coupe(p) |>
                   select(geo, vab_tot = vab)) |>
  set_names(periodes)

# L68 (immobilier), O84-Q88 (non marchand), T et U exclus
hors64 <- nace$a64[nace$section %in% c("L", "T", "U") | !nace$m]
in64 <- setdiff(nace$a64, hors64)

a64_p <- map(periodes, \(p) ccf_src$ccf_a64 |>
               filter(nace_r2 %in% in64) |>
               coupe(p) |>
               drop_na(vab, ccf_vab)) |>
  set_names(periodes)

# pays retenus : les 57 branches sont publiées pour les trois périodes, de façon à comparer les mêmes pays
pays64 <- map(a64_p, \(d) d |>
                filter(geo %in% pays) |>
                summarise(n = n_distinct(nace_r2), .by = geo) |>
                filter(n == length(in64)) |>
                pull(geo)) |>
  reduce(intersect)
exclus64 <- str_c(lbl(setdiff(pays, pays64)), collapse = ", ")

# A10 sur la même base que l'A64 : mêmes pays, mêmes branches (hors L, O-Q, T et U), même référence
# (somme des pays retenus), en agrégeant les branches A64 en A10. Identité hiérarchique :
# structure A64 = structure A10 + sous-structure ; intra A10 = intra A64 + sous-structure.
a10_de_a64 <- nace |> select(nace_r2 = a64, a10)

decompose <- function(p) {
  d64 <- a64_p[[p]] |> filter(geo %in% pays64)

  # référence : somme des pays retenus
  ref64 <- d64 |>
    summarise(vab_r = sum(vab), rho_r = sum(ccf) / sum(vab), .by = nace_r2)

  decomp64 <- d64 |>
    inner_join(ref64, by = "nace_r2") |>
    group_by(geo) |>
    mutate(w = vab / sum(vab), w_r = vab_r / sum(vab_r), rho = ccf_vab) |>
    summarise(
      vab_com = sum(vab),
      ratio = sum(w * rho),
      ratio_r = sum(w_r * rho_r),
      structure = sum((w - w_r) * rho_r),
      intra = sum(w * (rho - rho_r)),
      .groups = "drop") |>
    left_join(vab_tot_p[[p]], by = "geo") |>
    mutate(
      couv = vab_com / vab_tot,
      ecart = structure + intra) |>
    arrange(desc(ecart))

  d10c <- d64 |>
    left_join(a10_de_a64, by = "nace_r2") |>
    summarise(vab = sum(vab), ccf = sum(ccf), .by = c(geo, a10)) |>
    mutate(rho = ccf / vab)

  ref10c <- d10c |>
    summarise(vab_r = sum(vab), rho_r = sum(ccf) / sum(vab), .by = a10)

  decomp10c <- d10c |>
    inner_join(ref10c, by = "a10") |>
    group_by(geo) |>
    mutate(w = vab / sum(vab), w_r = vab_r / sum(vab_r)) |>
    summarise(
      structure = sum((w - w_r) * rho_r),
      intra = sum(w * (rho - rho_r)),
      .groups = "drop") |>
    left_join(decomp64 |> select(geo, couv), by = "geo") |>
    mutate(ecart = structure + intra) |>
    arrange(desc(ecart))

  # sous-structure : part de la structure A64 qui tient à la spécialisation à l'intérieur des branches A10
  decomp64 <- decomp64 |>
    left_join(decomp10c |> select(geo, struct10 = structure), by = "geo") |>
    mutate(sous = structure - struct10)

  list(d64 = d64, ref64 = ref64, decomp64 = decomp64, decomp10c = decomp10c)
}

# décompositions pour chaque période, réutilisées par les graphiques suivants
D <- map(periodes, decompose) |> set_names(periodes)
