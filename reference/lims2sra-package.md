# lims2sra: summarize LIMS sample reports and generate SRA submissions

lims2sra works with LIMS sample reports, such as LabVantage
"IDSampleByStudy" exports, which list one row per physical aliquot. Its
functions are:

- [`lims_aggregate()`](https://bjklab.github.io/lims2sra/reference/lims_aggregate.md):

  combine one or more reports into one row per aliquot, and summarize
  them by collection event (subject, sample type and collection date),
  subject, sample type, collection date, microbial species or study, or
  any combination of these.

- [`lims_timeline()`](https://bjklab.github.io/lims2sra/reference/lims_timeline.md):

  plot the cohort's sampling timeline: one row per subject, one point
  per collection event or aliquot.

- [`lims_heatmap()`](https://bjklab.github.io/lims2sra/reference/lims_heatmap.md):

  plot counts of aliquots, collection events, subjects and more across
  any two levels, e.g. subjects by sample type.

- [`prepare_sra_metadata()`](https://bjklab.github.io/lims2sra/reference/prepare_sra_metadata.md):

  turn a report into the BioSample attributes and SRA metadata tables
  for an NCBI SRA submission.

## Details

Example reports are installed with the package; see
[`lims_example()`](https://bjklab.github.io/lims2sra/reference/lims_example.md).

## See also

Useful links:

- <https://bjklab.github.io/lims2sra/>

- <https://github.com/bjklab/lims2sra>

- Report bugs at <https://github.com/bjklab/lims2sra/issues>

## Author

**Maintainer**: Brendan J. Kelly <brendank@upenn.edu>

Authors:

- Brendan J. Kelly <brendank@upenn.edu>
