# Heatmaps of LIMS counts

[`lims_heatmap()`](https://bjklab.github.io/lims2sra/reference/lims_heatmap.md)
counts the aliquots, collection events, subjects (or other units) in
every combination of two levels of a LIMS report, and draws the counts
as a heatmap: what was collected from whom, when, and how much of it is
in the freezer. It takes the same inputs as
[`lims_aggregate()`](https://bjklab.github.io/lims2sra/reference/lims_aggregate.md)
(see
[`vignette("lims-aggregate")`](https://bjklab.github.io/lims2sra/articles/lims-aggregate.md)).
The examples use the two reports installed with lims2sra (see
[`?lims_example`](https://bjklab.github.io/lims2sra/reference/lims_example.md)).

## Rows, columns and fill

Three arguments set the heatmap: `rows` and `cols` (the levels to cross)
and `fill` (what to count in each cell). Each takes a level:

| level |  |
|----|----|
| `"aliquot"` | the aliquot barcode |
| `"collection_event"` | one subject, sample type and collection date |
| `"subject"` | ordered by first collection |
| `"sample_type"`, `"collection_date"`, `"microbial_species"`, `"study"` |  |
| `"visit"` | the subject’s 1st, 2nd, … collection date |
| `"subject_day"` | days since the subject’s first collection |

or any other column of the aliquot table, such as `"aliquot_type"` or
`"status"`.

By default, rows are subjects, columns are sample types, and each cell
counts collection events: how many times each sample type was collected
from each subject.

``` r

library(lims2sra)

gol <- lims_example("gol")
lims_heatmap(gol)
```

![Heatmap of the number of collection events of each swab type for each
of 12 GOL subjects.](lims-heatmap_files/figure-html/default-1.png)

Empty cells (nothing collected) are light grey: some GOL visits had no
stool swab. The count is written in each cell when there are at most 400
cells; set `show_counts` to choose.

## Counting other units

Change `cols` and `fill` to count aliquots at each visit, to see how
much material each visit left:

``` r

lims_heatmap(gol, cols = "visit", fill = "aliquot")
```

![Heatmap of the number of aliquots per GOL subject at each
visit.](lims-heatmap_files/figure-html/visits-1.png)

or count subjects, here per sample type and calendar month (`date_unit`
groups collection dates into weeks, months, quarters or years), to see
enrolment over time:

``` r

lims_heatmap(gol, rows = "sample_type", cols = "collection_date",
             fill = "subject", date_unit = "month")
```

![Heatmap of the number of GOL subjects sampled each month, by swab
type.](lims-heatmap_files/figure-html/months-1.png)

Any column works: the `status` column shows how many aliquots of each
type are still in circulation, and how many were disposed of:

``` r

lims_heatmap(gol, rows = "sample_type", cols = "status", fill = "aliquot")
```

![Heatmap of GOL aliquots by swab type and LIMS
status.](lims-heatmap_files/figure-html/status-1.png)

In FACEMDRO, swabs were cultured and isolates picked from the cultures.
Crossing `sample_type` (the specimen collected) with `aliquot_type`
(what each aliquot is) shows what each specimen type was processed into:

``` r

facemdro <- lims_example("facemdro")
lims_heatmap(facemdro, rows = "sample_type", cols = "aliquot_type",
             fill = "aliquot")
```

![Heatmap of FACEMDRO aliquots by the specimen type collected and the
aliquot type: swabs, cultures, isolates and
cells.](lims-heatmap_files/figure-html/processing-1.png)

Environmental swabs led to by far the most cultures. The diagonal is the
specimens themselves.

## Panels

`facet` splits the heatmap into panels. By default they are stacked and
share the columns, and each panel shows only its own rows. Both studies,
one panel each, counting the subjects sampled each month:

``` r

lims_heatmap(lims_example(), rows = "sample_type", cols = "collection_date",
             fill = "subject", date_unit = "month", facet = "study")
```

![Heatmap of subjects sampled each month by sample type, one panel per
study.](lims-heatmap_files/figure-html/facet-study-1.png)

FACEMDRO enrolled one or two subjects at a time; GOL enrolled most of
its subjects in early 2026. Or one panel per FACEMDRO subject, counting
the aliquots (specimens, cultures and isolates) of each sample type at
each visit:

``` r

lims_heatmap(facemdro, rows = "sample_type", cols = "visit",
             fill = "aliquot", facet = "subject", show_counts = FALSE)
```

![Heatmap of FACEMDRO aliquots by sample type and visit, one panel per
subject.](lims-heatmap_files/figure-html/facet-subject-1.png)

Every subject was swabbed at nearly every visit, but the environmental
swabs of some visits were cultured far more than others.

`facet_direction = "horizontal"` places the panels side by side, sharing
the rows, e.g. one panel per sample type:

``` r

lims_heatmap(gol, cols = "visit", fill = "aliquot",
             facet = "sample_type", facet_direction = "horizontal")
```

![Heatmap of GOL aliquots per subject and visit, with a panel for each
swab type side by
side.](lims-heatmap_files/figure-html/facet-type-1.png)

## Isolate species

For reports with species, `"microbial_species"` works like any other
level. Keep only the aliquots with a species (and drop the “DUPLICATE”
notes; see
[`vignette("lims-aggregate")`](https://bjklab.github.io/lims2sra/articles/lims-aggregate.md))
to see which species were isolated from each subject:

``` r

fac <- lims_aggregate(facemdro)
isolates <- fac[!is.na(fac$microbial_species) &
                  fac$microbial_species != "DUPLICATE", ]
lims_heatmap(isolates, cols = "microbial_species", fill = "aliquot")
```

![Heatmap of the number of FACEMDRO isolates of each species from each
subject.](lims-heatmap_files/figure-html/species-1.png)

## The counts

The counts behind the plot are in its `data`, one row per cell (`n` is
`NA` for empty cells):

``` r

p <- lims_heatmap(gol)
head(p$data)
#> # A tibble: 6 × 5
#>   facet row     col                 n text_colour
#>   <fct> <fct>   <fct>           <int> <chr>      
#> 1 all   GOL_027 Axilla Swab         5 black      
#> 2 all   GOL_027 Groin Swab          4 white      
#> 3 all   GOL_027 Perirectal Swab     4 white      
#> 4 all   GOL_027 Stool Swab          2 white      
#> 5 all   GOL_025 Axilla Swab         5 black      
#> 6 all   GOL_025 Groin Swab          5 black
```

For the same counts as a table, use
[`lims_aggregate()`](https://bjklab.github.io/lims2sra/reference/lims_aggregate.md),
e.g. `lims_aggregate(gol, by = c("subject", "sample_type"))`.
