# Assignment 7: SLURM Job Submission & Public Data

> Searching public Illumina shotgun metagenomes from U.S. streams for dog DNA contamination: download with `sra-toolkit` and `ncbi-datasets`, QC with `fastp`, map to the dog genome with `bbmap`, and extract hits with `samtools`, all submitted as a single SLURM job.

---

## Directory Structure

**Small files (in this repo):**

```
assignment_07/
├── assignment_7_pipeline.slurm       # SLURM job script: runs everything below in order
├── data/
│   └── SraRunTable.csv               # SRA Run Selector metadata for the 11 samples
├── output/
│   ├── assignment_7.out              # SLURM stdout (final run)
│   ├── assignment_7.err              # SLURM stderr (final run)
│   ├── assignment_7_failed_566953.*  # stdout/stderr from the failed run (disk quota error)
│   ├── SRRxxxxxxxx_fastp.html        # fastp QC report, one per sample
│   ├── SRRxxxxxxxx_dog-matches.sam   # reads that mapped to the dog genome (on the HPC only; *.sam is git-ignored)
│   └── dog_read_summary.tsv          # results table (QC reads vs dog-mapped reads)
├── scripts/
│   ├── 00_setup_env.sh               # creates the a7-dogdna conda environment
│   ├── 01_download_data.sh           # downloads reads (fasterq-dump) and dog genome (datasets)
│   ├── 02_clean_reads.sh             # fastp QC
│   ├── 03_map_reads.sh               # bbmap mapping + samtools extraction + summary table
│   └── reset.sh                      # deletes all generated files for a clean re-run
└── README.md
```

**Large files (on scratch, not in this repo):**

All data and large intermediate files are written to scratch space instead of the home directory:

```
/sciclone/scr10/$USER/assignment_7/
├── raw/                              # SRRxxxxxxxx_1.fastq.gz, SRRxxxxxxxx_2.fastq.gz
├── clean/                            # fastp-trimmed reads, same names
├── dog_reference/
│   ├── dog_reference_genome.fna      # Canis lupus familiaris RefSeq reference genome
│   └── ref/                          # bbmap index (built once, reused for every sample)
└── tmp/                              # fasterq-dump temporary files
```

The location is set once in `assignment_7_pipeline.slurm` as `A7_DATA` and built from `$USER`, so the pipeline runs for any user without edits. It can be overridden, for example `A7_DATA=/sciclone/data10/$USER/a7 sbatch assignment_7_pipeline.slurm`.

---

## How to Run

```bash
cd SUPERCOMPUTING/assignments/assignment_07
sbatch assignment_7_pipeline.slurm
```

The job must be submitted from inside `assignment_07/`, because the log paths and scripts are relative to it. To use different samples, replace `data/SraRunTable.csv` with another SRA Run Selector metadata file in the same format. Only the first column (`Run`) is used.

**What it does:**

1. Creates the `a7-dogdna` conda environment if it doesn't exist (sra-tools, ncbi-datasets-cli, fastp, bbmap, samtools, pigz)
2. Downloads every run in `SraRunTable.csv` and the dog reference genome to scratch
3. Cleans the reads with fastp
4. Maps the clean reads to the dog genome, keeps the reads that mapped, and writes the summary table

**Starting over:** `bash scripts/reset.sh` deletes the scratch data and generated outputs but keeps the metadata file and SLURM logs.

> **Note:** Only paired-end runs are processed. Single-end runs would download but be skipped by the cleaning and mapping loops.

---

## Task 1: Directory Setup

Created `data/`, `output/` and `scripts/` to match the instruction layout. The one difference is that `raw/`, `clean/` and `dog_reference/` live on scratch (see [Directory Structure](#directory-structure)), because the data is about 31 GB and the home directory quota is too small.

---

## Task 2: Download Sequence Data

### Sample selection

Filter string: 

```
"PRJNA406976"[BioProject] AND "aquatic metagenome"[Organism] AND "wgs"[Strategy]
AND "random"[Selection] AND "metagenomic"[Source] AND "illumina"[Platform]
```

From those results, 11 runs were selected and sent to the Run Selector, and the metadata was downloaded and uploaded to `data/SraRunTable.csv`. All 11 share these properties:

| Property | Value |
|---|---|
| BioProject / SRA study | PRJNA406976 / SRP568843 |
| Submitter | National Microbiome Data Collaborative (NMDC) |
| Organism | aquatic metagenome (freshwater river biome) |
| Assay / selection / source | WGS / RANDOM / METAGENOMIC (shotgun, not amplicon) |
| Platform | Illumina NextSeq 550, paired-end |

| Run | Collected | Sample type | Location |
|---|---|---|---|
| SRR32618710 | 2017-08-01 | epilithon | Oregon, McRae Creek |
| SRR32618735 | 2016-07-19 | epilithon | Virginia, Posey Creek |
| SRR32618739 | 2018-07-18 | epipsammon | Utah, Red Butte Creek |
| SRR32618790 | 2015-02-19 | epilithon | Puerto Rico, Rio Cupeyes |
| SRR32618817 | 2020-07-28 | epilithon | Colorado, West St Louis Creek |
| SRR32618819 | 2019-07-09 | epipsammon | California, Upper Big Creek |
| SRR32618825 | 2019-08-05 | epilithon | Wyoming, Blacktail Deer Creek |
| SRR32618837 | 2019-07-23 | epilithon | Kansas, Kings Creek |
| SRR32618842 | 2020-08-13 | epilithon | Kansas, McDiffett Creek |
| SRR32618859 | 2019-07-15 | epilithon | Massachusetts, Lower Hop Brook |
| SRR32618875 | 2017-07-05 | epipsammon | Texas, Pringle Creek |

*Epilithon* is the biofilm on rocks; *epipsammon* is the biofilm on sand.

### Download script

`scripts/01_download_data.sh`:

- Reads the `Run` column of the metadata file (skipping the header and stripping quotes and Windows line endings) and runs `fasterq-dump` for each accession, then compresses the reads with `pigz`
- Downloads **only the reference genome** for *Canis lupus familiaris* with NCBI `datasets`:
  ```bash
  datasets download genome taxon "Canis lupus familiaris" --reference --assembly-source RefSeq --include genome
  ```
- Unzips the download, renames the `.fna` to `dog_reference_genome.fna`, and deletes the zip and temporary files

---

## Task 3: Clean Up Raw Reads

`scripts/02_clean_reads.sh`:

Loops over the forward reads (`*_1.fastq.gz`) and builds the reverse-read and output filenames inside the loop. Clean reads go to `clean/` on scratch, and one HTML report per sample goes to `output/`.

| fastp parameter | Setting | Meaning |
|---|---|---|
| `--detect_adapter_for_pe` | on | Detect and trim adapters using the read-pair overlap |
| `--cut_front` / `--cut_tail` | on | Sliding-window trimming from both ends |
| `--cut_mean_quality` | 20 | Trim while the window's mean quality is below Q20 |
| `--length_required` | 50 | Drop reads shorter than 50 bp after trimming |
| `--n_base_limit` | 5 | Drop reads with more than 5 N bases |
| everything else | fastp defaults | |

---

## Task 4: Map Clean Reads to Dog Genome

`scripts/03_map_reads.sh`:

Builds the bbmap index for the dog genome once, then maps each sample in a loop:

```bash
bbmap.sh -Xmx48g path=<dog_reference> in=<R1> in2=<R2> out=<sample>.bam minid=0.95 threads=16
```

- `minid=0.95` sets the required 95% minimum alignment identity
- `-Xmx48g` gives Java 48 GB, enough to hold the index for the 2.4 GB dog genome

**Resources requested:**

| Resource | Request | Why |
|---|---|---|
| CPUs | 16 | bbmap, fastp, fasterq-dump and pigz all use `$SLURM_CPUS_PER_TASK` |
| Memory | 80 GB | Full runs peaked at 68–73 GB (`sacct` MaxRSS), so 64 GB wasn't enough |
| Time | 8 hours | Full runs took 2 h 38 min and 2 h 56 min, so this leaves room for slow downloads |

---

## Task 5: Extract Reads That Matched the Dog Genome

Still in `03_map_reads.sh`, for each sample:

```bash
samtools view -h -F 4 <sample>.bam > output/<sample>_dog-matches.sam
```

`-F 4` excludes unmapped reads, so only reads that matched the dog genome are kept. The script then counts all reads and dog-matched reads with `samtools view -c`, and adds a row to `output/dog_read_summary.tsv`.

The full alignment is large and almost entirely non-dog reads, so it is written to scratch and deleted once the dog matches are extracted.

---

## Task 6: Submit the Job to SLURM

`assignment_7_pipeline.slurm`:

Sets the scratch location, creates the conda environment, activates it, and runs the three scripts in order. stdout and stderr go to `output/assignment_7.out` and `output/assignment_7.err`, and email alerts are sent when the job ends or fails.

Before running the full set, I tested the pipeline with a single sample to find errors. Once that small test ran all the way through, I ran the full set of 11 samples.

---

## Task 7: Inspect stdout and stderr

The final run (job 695912) completed in 2 h 56 min with exit code 0, peaking at about 68 GB of memory:

- `assignment_7.out` shows the scratch location, the conda environment check, and one `downloading` / `cleaning` / `mapping` line per sample, in order.
- `assignment_7.err` is long (about 12,500 lines) but contains no errors. fasterq-dump, fastp and bbmap write their progress and statistics to stderr, so it holds the read counts, fastp QC summaries and bbmap mapping statistics for each sample. Lines like `Error Rate:` are bbmap's alignment statistics.

An earlier attempt (job 566953) failed while building the bbmap index. The `.err` file showed:

```
java.io.IOException: Disk quota exceeded
```

The index was being written inside the home directory, which has a small quota. Moving all data to scratch space (`/sciclone/scr10`) fixed it.

---

## Task 8: Results

Every sample had reads that mapped to the dog genome, from 416 to 5,658 reads, which is 0.003–0.039% of the QC reads (see [Interpretation](#interpretation) for how many of these are likely real dog DNA). These numbers are from `output/dog_read_summary.tsv` (final run, job 695912), and they match an earlier full run (job 573614) exactly.

| Sample ID | Total QC Reads | Dog-Mapped Reads | % Dog |
|---|---:|---:|---:|
| SRR32618710 | 9,137,512 | 611 | 0.007% |
| SRR32618735 | 9,219,644 | 688 | 0.007% |
| SRR32618739 | 13,793,512 | 416 | 0.003% |
| SRR32618790 | 7,734,236 | 545 | 0.007% |
| SRR32618817 | 11,135,000 | 624 | 0.006% |
| SRR32618819 | 12,013,282 | 1,220 | 0.010% |
| SRR32618825 | 14,570,312 | 5,658 | 0.039% |
| SRR32618837 | 12,192,870 | 2,202 | 0.018% |
| SRR32618842 | 11,526,146 | 1,779 | 0.015% |
| SRR32618859 | 14,471,888 | 2,033 | 0.014% |
| SRR32618875 | 11,687,878 | 1,934 | 0.017% |

"Total QC Reads" counts individual reads (both mates of each pair) after fastp.

### Interpretation

All 11 samples had reads that mapped to the dog genome at ≥95% identity, but most of these hits are probably not real dog DNA. Looking more closely at the `*_dog-matches.sam` files shows three kinds of hits:

**1. Low-complexity artifacts (poly-G reads).** In 4 of the 11 samples, more than 80% of the hits are reads made almost entirely of one base. That is a known artifact of the NextSeq 550, where "no signal" is read as G. fastp only turns on poly-G trimming by itself when it recognizes NextSeq read names, and `fasterq-dump` replaces those names. So these reads got through QC.

**2. Conserved genes (likely ribosomal RNA).** Another large group of hits stacks up at one spot on chromosome 17 (`NC_049238.1`, ~65.08 Mb). That region looks like ribosomal RNA gene sequence, which is highly conserved across eukaryotes.

**3. Scattered, high-quality hits (plausibly real dog DNA).** Every sample also has a smaller set of reads (about 20–300) that are spread across the dog genome. I counted these separately with `awk` on the `*_dog-matches.sam` files; this count is not part of the pipeline. A read was counted if it had:

- mapping quality ≥20,
- no single base making up more than 60% of the read, and
- no more than 4 dog-mapped reads in the same 10 kb window of the genome.

| Sample | Dog-mapped reads | Mostly-one-base reads | Scattered high-quality hits |
|---|---:|---:|---:|
| SRR32618710 (OR) | 611 | 158 | 73 |
| SRR32618735 (VA) | 688 | 67 | 104 |
| SRR32618739 (UT) | 416 | 356 | 21 |
| SRR32618790 (PR) | 545 | 41 | 87 |
| SRR32618817 (CO) | 624 | 365 | 63 |
| SRR32618819 (CA) | 1,220 | 1,098 | 50 |
| SRR32618825 (WY) | 5,658 | 2,700 | 300 |
| SRR32618837 (KS) | 2,202 | 1,868 | 113 |
| SRR32618842 (KS) | 1,779 | 458 | 262 |
| SRR32618859 (MA) | 2,033 | 1,007 | 180 |
| SRR32618875 (TX) | 1,934 | 1,688 | 74 |

Even after filtering, SRR32618825 (Blacktail Deer Creek, Wyoming) has the most likely dog DNA.

**Takeaway:** Counting mapped reads overstates contamination. A ≥95% identity cutoff is not enough on its own. Removing low-complexity reads (fastp `--trim_poly_g` / `--low_complexity_filter`) and filtering by mapping quality would give a much better estimate.

---

## Reflection

### Challenges

The largest challenge was managing data storage. My Supercomputing class repository is in my HPC home directory, which has a disk limit I ran into, raising a disk quota exceeded error. Data had to be moved to scratch. At first I linked it back into `data/` with symlinks, but those pointed to my own scratch directory and wouldn't work for anyone else, so I replaced them with a scratch path built from `$USER` in the scripts. The memory and runtimes were also an issue. The initial memory limit of 64 GB wasn't enough and had to be raised. Long runtime made debugging slow. I also had to go back and make sure the pipeline was portable since the data living in scratch complicated things.

### New Things I Learned

Working through the challenges above taught me about navigating data storage limits, reproducibility, and building paths that work for any user instead of hard-coding my own (including why symlinks to my scratch space don't). I learned to make a reset script for cleaning up before reruns, and new flags for the tools I used. This project also reinforced the idea that mapped reads aren't proof of real organism DNA. Sequencing artifacts and conserved genes can produce false hits, and low read quality can make conclusions about identity suspect.

---

## AI Usage

Used Claude Opus 5.5 to draft scripts, create README structure, fill in factual README information, and orchestrate job submission to slurm.
