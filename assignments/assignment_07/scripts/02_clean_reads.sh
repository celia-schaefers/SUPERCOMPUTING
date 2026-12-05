#!/bin/bash
set -euo pipefail

THREADS=${SLURM_CPUS_PER_TASK:-4}
DATA=${A7_DATA:-/sciclone/scr10/$USER/assignment_7}
RAW=$DATA/raw
CLEAN=$DATA/clean

mkdir -p "$CLEAN" ./output

# loop through forward reads only; reverse and output names are built from it
for FWD_IN in "$RAW"/*_1.fastq.gz
do
REV_IN=${FWD_IN/_1.fastq.gz/_2.fastq.gz}
ACC=$(basename "$FWD_IN" _1.fastq.gz)
FWD_OUT=$CLEAN/${ACC}_1.fastq.gz
REV_OUT=$CLEAN/${ACC}_2.fastq.gz

echo "cleaning ${ACC}"
fastp --in1 "$FWD_IN" --in2 "$REV_IN" --out1 "$FWD_OUT" --out2 "$REV_OUT" \
      --json /dev/null --html ./output/${ACC}_fastp.html --thread "$THREADS" \
      --detect_adapter_for_pe --cut_front --cut_tail --cut_mean_quality 20 --length_required 50 --n_base_limit 5
done
