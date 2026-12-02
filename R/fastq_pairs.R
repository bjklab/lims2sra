# Internal: find paired-end FASTQ files --------------------------------------

# Find each ID's R1 and R2 files in `fastq_dir`. Shared by
# prepare_sra_metadata() and hrrt_local().
#
# Files (not in subdirectories) are recognized by their R1/R2 designator,
# e.g. S_250917_01842_S294_R1_001.fastq.gz (Illumina/bcl2fastq naming). A
# file belongs to an ID when the text before "_R1"/"_R2" (its stem) is the
# ID, alone or followed by "_" and anything else ("_S294", "_S572_L001"); the
# "_" keeps ID S-1 from claiming the files of S-10. Each stem goes to its
# longest matching ID, so S_1_2_S5 belongs to S_1_2 even if there is also an
# S_1. R1 and R2 are taken from the same stem, preferring a complete pair and
# then the shortest stem (an exact match to the ID comes first).
#
# Returns a list:
#   r1, r2:     file names (not paths) for each ID, NA where not found;
#   multi:      IDs that match more than one complete pair of files;
#   id_found:   for each ID, whether any file stem matched it;
#   stem_found: for each file stem, whether it matched an ID.
match_fastq_pairs <- function(ids, fastq_dir) {
  pattern <- "_R[12](_001)?\\.f(ast)?q(\\.gz)?$"
  fq_files <- list.files(fastq_dir, pattern = pattern)
  fq_read <- sub("^.*_R([12])(_001)?\\.f(ast)?q(\\.gz)?$", "\\1", fq_files)
  fq_stem <- sub(pattern, "", fq_files)
  fq_samples <- unique(fq_stem)

  stem_sample <- vapply(fq_samples, function(stem) {
    hits <- ids[stem == ids | startsWith(stem, paste0(ids, "_"))]
    if (length(hits)) hits[which.max(nchar(hits))] else NA_character_
  }, character(1), USE.NAMES = FALSE)

  stem_reads <- function(read) {
    idx <- fq_read == read
    fq_files[idx][match(fq_samples, fq_stem[idx])]
  }
  stem_r1 <- stem_reads("1")
  stem_r2 <- stem_reads("2")

  stem_complete <- !is.na(stem_r1) & !is.na(stem_r2)
  stem_order <- order(!stem_complete, nchar(fq_samples))
  chosen <- stem_order[match(ids, stem_sample[stem_order])]

  paired <- stem_sample[stem_complete & !is.na(stem_sample)]
  list(
    r1 = stem_r1[chosen],
    r2 = stem_r2[chosen],
    multi = unique(paired[duplicated(paired)]),
    id_found = ids %in% stem_sample,
    stem_found = !is.na(stem_sample)
  )
}

# "3 of 4 (75.0%)"
count_pct <- function(found) {
  sprintf("%d of %d (%.1f%%)", sum(found), length(found),
          if (length(found)) 100 * mean(found) else 0)
}

# The first `n` values, comma-separated, with "..." if there are more.
head_list <- function(x, n = 10) {
  paste0(paste(utils::head(x, n), collapse = ", "),
         if (length(x) > n) ", ..." else "")
}
