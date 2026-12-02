# Internal helpers -----------------------------------------------------------

check_string <- function(x, arg, null_ok = FALSE) {
  if (null_ok && is.null(x)) return(invisible(x))
  if (!is.character(x) || length(x) != 1 || is.na(x) || !nzchar(x)) {
    stop("`", arg, "` must be a single string", if (null_ok) " or NULL",
         ".", call. = FALSE)
  }
  invisible(x)
}

check_flag <- function(x, arg, null_ok = FALSE) {
  if (null_ok && is.null(x)) return(invisible(x))
  if (!is.logical(x) || length(x) != 1 || is.na(x)) {
    stop("`", arg, "` must be TRUE or FALSE", if (null_ok) " or NULL", ".",
         call. = FALSE)
  }
  invisible(x)
}

# Coerce dates given as Date, POSIXt or character (ISO 8601, YYYY/MM/DD or
# MM/DD/YYYY) to Date. Values that cannot be read become NA.
as_date <- function(x) {
  if (inherits(x, "Date")) return(x)
  if (inherits(x, "POSIXt")) return(as.Date(format(x, "%Y-%m-%d")))
  if (is.numeric(x)) {
    stop("Numeric collection dates are ambiguous; convert them to Date ",
         "first (for Excel serial dates, ",
         "as.Date(x, origin = \"1899-12-30\")).", call. = FALSE)
  }
  x <- trimws(as.character(x))
  out <- rep(as.Date(NA), length(x))
  for (fmt in c("%Y-%m-%d", "%Y/%m/%d", "%m/%d/%Y")) {
    todo <- is.na(out) & !is.na(x)
    if (!any(todo)) break
    ok <- grepl(switch(fmt,
      "%Y-%m-%d" = "^\\d{4}-\\d{1,2}-\\d{1,2}",
      "%Y/%m/%d" = "^\\d{4}/\\d{1,2}/\\d{1,2}",
      "%m/%d/%Y" = "^\\d{1,2}/\\d{1,2}/\\d{4}"
    ), x)
    todo <- todo & ok
    out[todo] <- as.Date(sub("[ T].*$", "", x[todo]), format = fmt)
  }
  out
}

# "External Participant ID" -> "external_participant_id"
snake_case <- function(x) {
  x <- gsub("([a-z0-9])([A-Z])", "\\1_\\2", x)
  x <- tolower(gsub("[^A-Za-z0-9]+", "_", x))
  gsub("^_+|_+$", "", x)
}

# "collection_date" -> "Collection date"
pretty_name <- function(x) {
  x <- gsub("_+", " ", x)
  paste0(toupper(substr(x, 1, 1)), substring(x, 2))
}

# Markdown italics, for ggtext labels.
md_italic <- function(x) paste0("*", x, "*")

# Singular or plural noun: plural_noun(1, "aliquots") is "aliquot".
plural_noun <- function(n, noun) {
  ifelse(n == 1, sub("s$", "", noun), noun)
}

# Values as a factor: factor levels kept, other values sorted (numbers and
# dates in order), and missing values last, as "(missing)".
order_factor <- function(x) {
  f <- if (is.factor(x)) droplevels(x) else
    factor(as.character(x), levels = as.character(sort(unique(x))))
  if (anyNA(f)) {
    levels(f) <- c(levels(f), "(missing)")
    f[is.na(f)] <- "(missing)"
  }
  f
}

# n colours from a viridis palette option, via ggplot2's own scale.
scales_viridis <- function(n, option, end = 0.9) {
  pal <- ggplot2::scale_fill_viridis_d(option = option, end = end)$palette
  pal(n)
}
