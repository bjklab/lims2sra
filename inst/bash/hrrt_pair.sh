#!/usr/bin/env bash
# Scrub human reads from one pair of FASTQ files with NCBI's Human Read
# Removal Tool (HRRT, https://github.com/ncbi/sra-human-scrubber). Run by
# lims2sra::hrrt_local() inside the HRRT conda environment, where HRRT's
# fastq_to_fasta.py, aligns_to and cut_spots_fastq.py are on the PATH.
#
# This is HRRT's scrub.sh with its -s option (interleaved paired-end reads,
# both reads of a spot masked or removed together), done here directly
# because the bioconda build of scrub.sh 2.2.1 does not pass -s on to
# fastq_to_fasta.py: there, spots are numbered per read when they are
# identified but per pair when they are masked, so the wrong reads would be
# masked.
#
# Arguments: R1, R2 (FASTQ, gzipped or not), output R1, output R2 (written
# gzipped), summary file, database, threads, mode ("mask" or "remove"),
# file to save the human spots in (gzipped, interleaved; "" for none), and
# the directory for temporary files.
set -euo pipefail

r1=$1; r2=$2; out1=$3; out2=$4; summary=$5; db=$6; threads=$7; mode=$8
removed=$9; tmp_root=${10}

work=$(mktemp -d "${tmp_root%/}/hrrt.XXXXXX")
trap 'rm -rf "$work"' EXIT

read_fastq() {
  case "$1" in
    *.gz) gzip -cd -- "$1" ;;
    *) cat -- "$1" ;;
  esac
}

# 1. Interleave the pair: each spot is its R1 record then its R2 record.
paste <(read_fastq "$r1" | paste - - - -) <(read_fastq "$r2" | paste - - - -) |
  awk -F '\t' -v n_file="$work/n_spots" '
    $1 == "" || $5 == "" {
      print "R1 and R2 have different numbers of reads." > "/dev/stderr"
      bad = 1
      exit 3
    }
    { printf "%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n", $1, $2, $3, $4, $5, $6, $7, $8 }
    END { if (!bad) print NR > n_file }
  ' > "$work/interleaved.fastq"

# 2. Identify the spots with human k-mers (one spot number per line).
fastq_to_fasta.py -I < "$work/interleaved.fastq" > "$work/reads.fasta"
aligns_to -db "$db" -num_threads "$threads" "$work/reads.fasta" \
  > "$work/human_spots"
rm -f "$work/reads.fasta"

# 3. Mask (replace with N) or remove both reads of each human spot.
args=()
if [ "$mode" = "mask" ]; then args+=(-n); fi
if [ -n "$removed" ]; then args+=(-r "$work/removed.fastq"); fi
cut_spots_fastq.py "$work/interleaved.fastq" ${args[@]+"${args[@]}"} -I \
  < "$work/human_spots" > "$work/clean.fastq"
rm -f "$work/interleaved.fastq"

# 4. Split the cleaned spots back into R1 and R2.
paste - - - - - - - - < "$work/clean.fastq" | cut -f 1-4 | tr '\t' '\n' |
  gzip -c > "$out1"
paste - - - - - - - - < "$work/clean.fastq" | cut -f 5-8 | tr '\t' '\n' |
  gzip -c > "$out2"

if [ -n "$removed" ]; then
  touch "$work/removed.fastq"
  gzip -c "$work/removed.fastq" > "$removed"
fi

n_human=$(sort -u "$work/human_spots" | grep -c . || true)
printf 'spots\thuman_spots\n%s\t%s\n' "$(cat "$work/n_spots")" "$n_human" \
  > "$summary"
