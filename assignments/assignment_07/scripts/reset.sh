#!/bin/bash
set -euo pipefail

# Deletes everything the pipeline generates so it can be re-run from scratch.
# Keeps data/SraRunTable.csv and the SLURM logs.

DATA=${A7_DATA:-/sciclone/scr10/$USER/assignment_7}

rm -rf "$DATA"/raw "$DATA"/clean "$DATA"/dog_reference "$DATA"/tmp "$DATA"/*.bam
rm -f ./output/*.sam ./output/*.bam ./output/*_fastp.html ./output/dog_read_summary.tsv

ls -la "$DATA" ./output 2>/dev/null || true
