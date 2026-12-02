# Scrub human reads from local paired-end FASTQ files

`hrrt_local()` masks (or removes) human reads in each specimen's paired
FASTQ files with NCBI's [Human Read Removal
Tool](https://github.com/ncbi/sra-human-scrubber) (HRRT), the tool SRA
itself uses to screen human reads in submissions. Scrub metagenomic
reads from human specimens before uploading them to SRA. It needs the
conda environment made by
[`setup_conda_hrrt()`](https://bjklab.github.io/lims2sra/reference/setup_conda_hrrt.md),
and so, like HRRT, runs only on Linux on x86-64 processors.

## Usage

``` r
hrrt_local(
  specimens,
  local_files,
  outdir = file.path("data", "scrubbed"),
  remove = FALSE,
  save_removed = FALSE,
  database = NULL,
  threads = 6,
  tmp_dir = tempdir(),
  quiet = FALSE,
  overwrite = FALSE,
  hrrt_env = "hrrt_env"
)
```

## Arguments

- specimens:

  A data frame with a `specimen_id` column, such as the output of
  [`lims_aggregate()`](https://bjklab.github.io/lims2sra/reference/lims_aggregate.md)
  (filtered to the sequenced aliquots). The IDs are used in the output
  file names, so they must be unique and must not contain `/` or `\`.
  Other columns are ignored.

- local_files:

  Directory holding the specimens' paired FASTQ files.

- outdir:

  Directory for the scrubbed files. Created if needed. Must not be
  `local_files`. Defaults to `data/scrubbed`.

- remove:

  If `FALSE` (the default), mask human spots by replacing their bases
  with `N`. If `TRUE`, remove them, so the scrubbed files have fewer
  reads than the originals.

- save_removed:

  If `TRUE`, also write the human spots, unmasked and interleaved, to
  `<outdir>/<specimen_id>_human.fastq.gz`, e.g. to check what was
  flagged. These are human reads: store them accordingly.

- database:

  Path to an HRRT database (`human_filter.db`). If `NULL` (the default),
  the database downloaded into `hrrt_env` by
  [`setup_conda_hrrt()`](https://bjklab.github.io/lims2sra/reference/setup_conda_hrrt.md).

- threads:

  Number of threads for HRRT's `aligns_to`.

- tmp_dir:

  Directory for the temporary files (see "Disk space").

- quiet:

  If `TRUE`, hide HRRT's console output. Defaults to `FALSE`.

- overwrite:

  If `TRUE`, scrub specimens whose outputs already exist. If `FALSE`
  (the default), skip them.

- hrrt_env:

  Conda environment with HRRT (see
  [`setup_conda_hrrt()`](https://bjklab.github.io/lims2sra/reference/setup_conda_hrrt.md)).

## Value

A tibble, invisibly, with one row per specimen:

- `specimen_id`:

  The specimen.

- `r1`, `r2`:

  The scrubbed files (`NA` if it failed).

- `spots`:

  The number of spots (read pairs).

- `human_spots`:

  The number of spots masked or removed.

- `pct_human`:

  `human_spots` as a percentage of `spots`.

- `status`:

  `"scrubbed"`, `"skipped"` (already done) or `"failed"`.

- `message`:

  Why it failed.

The database used is given in a message.

## Details

For each specimen, `hrrt_local()`:

1.  finds its R1 and R2 files in `local_files`, as
    [`prepare_sra_metadata()`](https://bjklab.github.io/lims2sra/reference/prepare_sra_metadata.md)
    does (see "Finding read files");

2.  interleaves them, so each spot (read pair) is its R1 read followed
    by its R2 read;

3.  identifies the spots with human k-mers (HRRT's `aligns_to`);

4.  masks both reads of each human spot, replacing their bases with `N`
    (HRRT's default), or with `remove = TRUE` removes the spot;

5.  splits the spots back into `<outdir>/<specimen_id>_R1.fastq.gz` and
    `<specimen_id>_R2.fastq.gz`, and writes the counts to
    `<specimen_id>_hrrt.tsv`.

Steps 2 to 4 are HRRT's `scrub.sh -s`, run directly (see
`system.file("bash", "hrrt_pair.sh", package = "lims2sra")`), because
the bioconda build of `scrub.sh` 2.2.1 numbers the spots inconsistently
with `-s` and would mask the wrong reads.

Masking keeps every read, in the same order, so R1 and R2 stay paired
and the read counts match the original files; SRA accepts masked reads.
The scrubbed files are named as
[`prepare_sra_metadata()`](https://bjklab.github.io/lims2sra/reference/prepare_sra_metadata.md)
expects, so pass `outdir` to its `fastq_dir`. The original files are
never changed.

## Finding read files

Files in `local_files` (not its subdirectories) are recognized by their
R1/R2 designator, `_R1` or `_R2`, optionally followed by `_001`, then
`.fastq` or `.fq`, optionally gzipped (e.g.
`S-240926-01587_S294_R1_001.fastq.gz` or `S-01_R2.fq`). A file belongs
to a specimen when the text before `_R1`/`_R2` is the specimen ID, alone
or followed by `_` and anything else (`_S294`, `_S572_L001`). The `_`
keeps specimen `S-1` from claiming the files of `S-10`, and a file goes
to the longest specimen ID it matches. Matching is case-sensitive and
character-exact, so `-` and `_` are not interchangeable. A message
reports how many specimens had files found. Specimens without both an R1
and an R2 file are recorded as `"failed"`, with a warning; the others
are still scrubbed.

## Reruns and failures

A specimen whose outputs all exist is skipped (its counts are read back
from `<specimen_id>_hrrt.tsv`) unless `overwrite = TRUE`. Outputs left
unfinished by an interrupted, killed or crashed R session are made
again: before a specimen is scrubbed, a hidden marker file is written
beside each output and removed when it is finished. A specimen that
fails is reported with a warning and its outputs are removed; run the
same call again to retry only the failed specimens.

## Disk space

Each pair is uncompressed into `tmp_dir` while it is scrubbed, and needs
about three times the size of its uncompressed reads there at the peak.
The default, R's [`tempdir()`](https://rdrr.io/r/base/tempfile.html),
may be on a small disk: point `tmp_dir` at scratch space for large
metagenomes. HRRT also loads its database (about 1 GB) into memory.

## See also

[`setup_conda_hrrt()`](https://bjklab.github.io/lims2sra/reference/setup_conda_hrrt.md),
[`document_conda_hrrt()`](https://bjklab.github.io/lims2sra/reference/document_conda_hrrt.md),
and
[`prepare_sra_metadata()`](https://bjklab.github.io/lims2sra/reference/prepare_sra_metadata.md)
for the SRA metadata of the scrubbed files.

## Examples

``` r
if (FALSE) { # \dontrun{
specimens <- tibble::tibble(specimen_id = c("S-01", "S-02"))

# data/scrubbed/S-01_R1.fastq.gz, S-01_R2.fastq.gz, S-01_hrrt.tsv, ...
scrubbed <- hrrt_local(specimens, "fastq", threads = 16,
                       tmp_dir = "/scratch/hrrt")

# then the SRA metadata for the scrubbed files
prepare_sra_metadata("IDSampleByStudy.xlsx", fastq_dir = "data/scrubbed",
                     geo_loc_name = "USA: Pennsylvania, Philadelphia",
                     lat_lon = "39.95 N 75.19 W")
} # }
```
