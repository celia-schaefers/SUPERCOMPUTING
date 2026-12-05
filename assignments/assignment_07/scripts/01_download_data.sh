#!/bin/bash
set -euo pipefail

METADATA=${1:-./data/SraRunTable.csv}
THREADS=${SLURM_CPUS_PER_TASK:-4}
DATA=${A7_DATA:-/sciclone/scr10/$USER/assignment_7}
RAW=$DATA/raw
REF=$DATA/dog_reference

mkdir -p "$RAW" "$REF" "$DATA/tmp"

# first column is "Run"; skip the header and strip quotes/Windows line endings
for ACC in $(tail -n +2 "$METADATA" | cut -d, -f1 | tr -d '"\r')
do
echo "downloading ${ACC}"
fasterq-dump "$ACC" --threads "$THREADS" --outdir "$RAW" --temp "$DATA/tmp"
pigz -f -p "$THREADS" "$RAW"/${ACC}*.fastq
done

# reference genome only (RefSeq), unzipped and renamed
cd "$REF"
datasets download genome taxon "Canis lupus familiaris" --reference --assembly-source RefSeq --include genome --filename dog_genome.zip
unzip -o dog_genome.zip -d tmp
mv tmp/ncbi_dataset/data/*/*.fna dog_reference_genome.fna
rm -rf tmp dog_genome.zip
