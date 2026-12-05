#!/bin/bash
set -euo pipefail

THREADS=${SLURM_CPUS_PER_TASK:-4}
DATA=${A7_DATA:-/sciclone/scr10/$USER/assignment_7}
CLEAN=$DATA/clean
REF=$DATA/dog_reference
SUMMARY=./output/dog_read_summary.tsv

mkdir -p ./output

# build the bbmap index once (saved in $REF/ref/) and reuse it for every sample
if [ ! -d "$REF/ref" ]; then
bbmap.sh -Xmx48g ref="$REF/dog_reference_genome.fna" path="$REF" threads=$THREADS
fi

echo -e "Sample_ID\tTotal_QC_Reads\tDog_Mapped_Reads" > $SUMMARY

for FWD in "$CLEAN"/*_1.fastq.gz
do
REV=${FWD/_1.fastq.gz/_2.fastq.gz}
ACC=$(basename "$FWD" _1.fastq.gz)
BAM=$DATA/${ACC}.bam

echo "mapping ${ACC}"
bbmap.sh -Xmx48g path="$REF" in="$FWD" in2="$REV" out="$BAM" minid=0.95 threads=$THREADS

# -F 4 drops unmapped reads, keeping only reads that hit the dog genome
samtools view -h -F 4 "$BAM" > ./output/${ACC}_dog-matches.sam

TOTAL=$(samtools view -c "$BAM")
DOG=$(samtools view -c ./output/${ACC}_dog-matches.sam)
echo -e "${ACC}\t${TOTAL}\t${DOG}" >> $SUMMARY

# the full alignment is huge and almost all non-dog reads, so only the dog matches are kept
rm "$BAM"
done
