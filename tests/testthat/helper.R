# A small report in the LabVantage layout: two subjects, one with two
# collection events of stool on the same day split into aliquots and DNA,
# and one with a throat swab and two isolates of different species.
fixture_report <- function() {
  data.frame(
    `External Participant ID` = c("A", "A", "A", "A", "B", "B", "B"),
    Participant = paste0("P-", c(1, 1, 1, 1, 2, 2, 2)),
    Study = "ID_TEST",
    Sample = paste0("S", 1:7),
    `Sample Type` = c("Stool", "Stool", "DNA", "Stool", "Throat Swab",
                      "Bacterial Cell Iso", "Bacterial Cell Iso"),
    `Original Sample Type` = c("Stool", "Stool", "Stool", "Stool",
                               "Throat Swab", "Throat Swab", "Throat Swab"),
    `Microbial Species` = c(NA, NA, NA, NA, NA, "Escherichia coli",
                            "Staphylococcus aureus"),
    `Collection Date` = as.POSIXct(c("2025-01-01", "2025-01-01",
                                     "2025-01-01", "2025-01-08",
                                     "2025-02-01", "2025-02-01",
                                     "2025-02-01"), tz = "UTC"),
    Location = paste0("/Box/", 1:7),
    check.names = FALSE
  )
}
