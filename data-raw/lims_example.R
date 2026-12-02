# Make the example LIMS reports installed in inst/extdata/.
#
# Subsets of two LabVantage "IDSampleByStudy" exports (2 December 2026):
#
#   IDSampleByStudy_GOL_Microbiome_subset.xlsx
#     ID_GOL_Microbiome: axilla, groin, perirectal and stool swabs. The 12
#     subjects with the most collection dates.
#   IDSampleByStudy_FACEMDRO_subset.xlsx
#     ID_FACEMDRO: patients with a history of MDRO infection and their
#     rooms: specimens (stool, rectal, perirectal, throat and saliva swabs,
#     environmental swabs), bacterial cultures grown from them, and
#     isolates. Five subjects: four patients with isolate species recorded
#     in the LIMS, and one environment-only subject.
#
# All aliquots of the chosen subjects are kept, so every derivative's
# parent is in the subset. To keep the examples small and free of
# laboratory-internal details, the internal "Participant" ID, "Custodian"
# and freezer "Location" columns are dropped, and collection date-times are
# reduced to dates.
#
# The full exports are not distributed. Run from the package root with
# their paths:
#   Rscript data-raw/lims_example.R GOL_export.xlsx FACEMDRO_export.xlsx

args <- commandArgs(TRUE)
stopifnot(length(args) == 2)
read <- function(f) readxl::read_excel(f, guess_max = 1e6)
gol <- read(args[1])
fac <- read(args[2])
stopifnot(all(gol$Study == "ID_GOL_Microbiome"),
          all(fac$Study == "ID_FACEMDRO"))

slim <- function(x) {
  x$`Collection Date` <- as.Date(format(x$`Collection Date`, "%Y-%m-%d"))
  x <- x[setdiff(names(x), c("Participant", "Custodian", "Location"))]
  x[order(x$`External Participant ID`, x$`Collection Date`, x$Sample), ]
}

# GOL: the 12 subjects with the most collection dates
n_dates <- tapply(as.Date(gol$`Collection Date`), gol$`External Participant ID`,
                  function(d) length(unique(d)))
keep <- names(n_dates)[order(-n_dates, names(n_dates))][1:12]
gol_sub <- slim(gol[gol$`External Participant ID` %in% keep, ])

# FACEMDRO: patients with species recorded, and an environment-only subject
fac_keep <- c("P002", "P017", "P019", "P021", "E001")
fac_sub <- slim(fac[fac$`External Participant ID` %in% fac_keep, ])

dir.create("inst/extdata", showWarnings = FALSE, recursive = TRUE)
writexl::write_xlsx(gol_sub,
                    "inst/extdata/IDSampleByStudy_GOL_Microbiome_subset.xlsx")
writexl::write_xlsx(fac_sub,
                    "inst/extdata/IDSampleByStudy_FACEMDRO_subset.xlsx")
cat("GOL:", nrow(gol_sub), "aliquots,", length(keep), "subjects\n")
cat("FACEMDRO:", nrow(fac_sub), "aliquots,", length(fac_keep), "subjects\n")
