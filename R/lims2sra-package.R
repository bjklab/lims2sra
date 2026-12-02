#' lims2sra: summarize LIMS sample reports and generate SRA submissions
#'
#' lims2sra works with LIMS sample reports, such as LabVantage
#' "IDSampleByStudy" exports, which list one row per physical aliquot. Its
#' functions are:
#' \describe{
#'   \item{[lims_aggregate()]}{combine one or more reports into one row per
#'     aliquot, and summarize them by collection event (subject, sample
#'     type and collection date), subject, sample type, collection date,
#'     microbial species or study, or any combination of these.}
#'   \item{[lims_timeline()]}{plot the cohort's sampling timeline: one row
#'     per subject, one point per collection event or aliquot.}
#'   \item{[lims_heatmap()]}{plot counts of aliquots, collection events,
#'     subjects and more across any two levels, e.g. subjects by sample
#'     type.}
#'   \item{[prepare_sra_metadata()]}{turn a report into the BioSample
#'     attributes and SRA metadata tables for an NCBI SRA submission.}
#' }
#'
#' Example reports are installed with the package; see [lims_example()].
#'
#' @keywords internal
"_PACKAGE"

#' @importFrom rlang .data %||%
NULL
