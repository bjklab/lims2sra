# Paths to the example LIMS reports installed with lims2sra

lims2sra ships subsets of two LabVantage "IDSampleByStudy" exports, from
two studies of the Kelly lab:

- `"gol"`:

  `ID_GOL_Microbiome`: axilla, groin, perirectal and stool swabs from
  the 12 subjects with the most collection dates (436 aliquots, 2 to 9
  collection dates each). A study of primary specimens only.

- `"facemdro"`:

  `ID_FACEMDRO`: patients with a history of multidrug-resistant organism
  (MDRO) infection and their hospital rooms. Stool, rectal, perirectal,
  throat and saliva swabs and environmental swabs; the bacterial
  cultures grown from them; and bacterial isolates, some with their
  species in "Microbial Species". Five subjects (1,699 aliquots): four
  patients and one environment-only subject. Derivatives record their
  source in "Original Sample Type" and "Immediate Parent".

All aliquots of the chosen subjects are kept. The internal "Participant"
ID, "Custodian" and freezer "Location" columns were removed, and
collection date-times reduced to dates. The script that made the subsets
is in the package's GitHub repository, under `data-raw/`.

## Usage

``` r
lims_example(which = c("all", "gol", "facemdro"))
```

## Arguments

- which:

  `"all"` (the default) for both reports, or `"gol"` or `"facemdro"` for
  one.

## Value

The file path(s), named by report.

## Examples

``` r
lims_example()
#>                                                                                           gol 
#> "/home/runner/work/_temp/Library/lims2sra/extdata/IDSampleByStudy_GOL_Microbiome_subset.xlsx" 
#>                                                                                      facemdro 
#>       "/home/runner/work/_temp/Library/lims2sra/extdata/IDSampleByStudy_FACEMDRO_subset.xlsx" 
lims_example("facemdro")
#>                                                                                facemdro 
#> "/home/runner/work/_temp/Library/lims2sra/extdata/IDSampleByStudy_FACEMDRO_subset.xlsx" 
```
