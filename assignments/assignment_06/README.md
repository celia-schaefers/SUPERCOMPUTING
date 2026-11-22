# Assignment 6: Software and Environments

> Assembling *E. coli* phage genomes from Oxford Nanopore reads with **Flye v2.9.6**, installed three different ways: **conda**, **local build**, and **HPC module**.

---

## Directory Structure

```
assignment_06/
├── assemblies/                          # created by the pipeline
│   ├── assembly_conda/
│   │   ├── conda_assembly.fasta
│   │   └── conda_flye.log
│   ├── assembly_local/
│   │   ├── local_assembly.fasta
│   │   └── local_flye.log
│   └── assembly_module/
│       ├── module_assembly.fasta
│       └── module_flye.log
├── data/                                # created by the pipeline (not on GitHub)
│   └── SRR33939694.fastq.gz
├── scripts/
│   ├── 01_download_data.sh
│   ├── 02_flye_2.9.6_conda_install.sh
│   ├── 02_flye_2.9.6_manual_build.sh
│   ├── 03_run_flye_conda.sh
│   ├── 03_run_flye_local.sh
│   └── 03_run_flye_module.sh
├── flye-env.yml                         # exported conda environment
├── pipeline.sh
└── README.md
```

| File | Purpose |
|---|---|
| `scripts/01_download_data.sh` | Downloads the ONT FASTQ dataset to `./data/` |
| `scripts/02_flye_2.9.6_manual_build.sh` | Clones and builds Flye v2.9.6 locally under `~/programs/Flye` |
| `scripts/02_flye_2.9.6_conda_install.sh` | Creates the `flye-env` conda environment and exports `flye-env.yml` |
| `scripts/03_run_flye_conda.sh` | Runs Flye from the conda environment |
| `scripts/03_run_flye_local.sh` | Runs Flye from the local build |
| `scripts/03_run_flye_module.sh` | Runs Flye from the HPC module |
| `pipeline.sh` | Runs every script in order, then prints the last 10 lines of each log |
| `flye-env.yml` | Exported conda environment documenting all dependencies and versions |

---

## How to Run

```bash

cd SUPERCOMPUTING/assignments/assignment_06

bash pipeline.sh

```

**What it does:**

1. Downloads the raw reads to `./data/`
2. Builds Flye v2.9.6 in `~/programs/Flye`
3. Creates the `flye-env` conda environment and writes `flye-env.yml`
4. Runs Flye three times (conda, module, local), keeping only the assembly and log for each
5. Prints the last 10 lines of each Flye log to the screen

When tested, each method took about 4 minutes, with conda finishing first, then module, then local. 

---

## Task 1: Directory Setup

Used mkdir and touch to follow the given directory structure for everything not created by a script (scripts, README)

---

## Task 2: Download Raw ONT Data

- **Dataset:** SRR33939694 ([SRX29141853](https://www.ncbi.nlm.nih.gov/sra/SRX29141853[accn]))
- **Script:** `scripts/01_download_data.sh`
- **URL:** `https://zenodo.org/records/15730819/files/SRR33939694.fastq.gz?download=1`

 The dataset is a small set of Oxford Nanopore (ONT) reads from *E. coli* phage. `01_download_data.sh` creates `./data/` and uses `wget` to save the file as `./data/SRR33939694.fastq.gz` The script must be run from `assignment_06/`.

---

## Task 3: Flye Local Build

- **Script:** `scripts/02_flye_2.9.6_manual_build.sh`
- **Build location:** `~/programs/Flye/bin`

The script creates `~/programs/`, clones only the `2.9.6` release of the [Flye repository](https://github.com/mikolmogorov/Flye) (skipping if `~/programs/Flye` already exists), and runs `make` to compile it in place. `03_run_flye_local.sh` makes the build usable by adding it to `$PATH`:

```bash
export PATH="$HOME/programs/Flye/bin:$PATH"
```

- **Pros:** full control over the exact version and source; no dependence on conda or on what the HPC admins provide.
- **Cons:** needs a compiler (`gcc`, `make`), dependencies and updates have to be managed by hand, `$PATH` has to be set every session or in every script.

---

## Task 4: Flye Conda Install

- **Script:** `scripts/02_flye_2.9.6_conda_install.sh`
- **Environment:** `flye-env`
- **Version installed (`flye -v`):** `2.9.6-b1802`

The script:

1. Loads conda through the module system: `module load miniforge3`, then `source "$(conda info --base)/etc/profile.d/conda.sh"`
2. Creates the environment with mamba from the `conda-forge` and `bioconda` channels: `mamba create -y -n flye-env flye=2.9.6`
3. Activates it with `conda activate flye-env` and checks the version with `flye -v`
4. Exports every dependency and version to `./flye-env.yml` with `conda env export --no-builds`
5. Deactivates the environment

---

## Task 5: Designing the Flye Command

```bash
flye --nano-hq ./data/SRR33939694.fastq.gz \
     --meta \
     --threads 6 \
     --out-dir <output_dir>
```

- `--nano-hq` since the reads are high-quality ONT data from current basecalling software ([SRX29141853](https://www.ncbi.nlm.nih.gov/sra/SRX29141853[accn])), so they need Flye's high-quality nanopore mode
- `--meta` since the data may contain more than one phage at different coverage levels
- `--threads 6` which is the maximum allowed on the login node
- `--out-dir` so there is a separate output directory for each method and the runs don't overwrite each other

- Expected coliphage genome size: roughly 40–170 kb. Because `--meta` is used, `--genome-size` isn't required.

---

## Task 6: Running Flye Three Ways

| Method | Script | Output |
|---|---|---|
| Conda | `03_run_flye_conda.sh` | `assemblies/assembly_conda/` |
| Module | `03_run_flye_module.sh` | `assemblies/assembly_module/` |
| Local | `03_run_flye_local.sh` | `assemblies/assembly_local/` |

All three scripts run the same Flye command, only the environment and the output names differ:

- **Conda:** loads `miniforge3`, sources `conda.sh`, and runs `conda activate flye-env`
- **Module:** runs `module load Flye/gcc-11.4.1/2.9.6`
- **Local:** adds `~/programs/Flye/bin` to `$PATH`

After Flye finishes, each script renames `assembly.fasta` and `flye.log` with a method prefix, then uses `find ... -delete` to remove every other file and folder Flye created. Each output directory ends up with exactly two files. The conda script deactivates `flye-env` as its last step.

---

## Task 7: Comparing the Log Files

```bash
for log in $(find ./assemblies -name '*_flye.log' | sort); do
  echo "=============== $log ==============="
  tail -n 10 "$log"
done
```

| Assembly | Timestamp | Total length | Fragments | Fragments N50 | Largest frg | Scaffolds | Mean coverage | Final assembly |
|---|---|---|---|---|---|---|---|---|
| assembly_conda | 2026-10-19 20:10:35 | 91713 | 2 | 47428 | 47428 | 0 | 422 | `assemblies/assembly_conda/conda_assembly.fasta` |
| assembly_local | 2026-10-19 20:20:23 | 91713 | 2 | 47428 | 47428 | 0 | 422 | `assemblies/assembly_local/local_assembly.fasta` |
| assembly_module | 2026-10-19 20:15:29 | 91713 | 2 | 47428 | 47428 | 0 | 422 | `assemblies/assembly_module/module_assembly.fasta` |

**Observations:**

- All three methods produced identical assemblies: the three FASTA files have the same MD5 checksum, and every statistic at the end of the logs matches.
- The assembly has two contigs (47,428 bp and 44,285 bp). Both are within the expected coliphage size range, so the sample probably contains two different phages.
- Mean coverage is very high (422×), though the reads are short.
- conda took about 3 min 43 s, the module and the local build took about 4 min 53 s each.
- conda ran Flye under its Python 3.13.16, the module and the local build used the system Python 3.9.25.
- All three ran the same Flye version, `2.9.6-b1802`.

---

## Task 8: The Pipeline Script

The pipeline runs each script from bash one after another.

`pipeline.sh` starts with `set -euo pipefail`, so it stops at the first failed step

Then it:

1. Downloads the data
2. Builds Flye locally
3. Creates the conda environment
4. Runs Flye with conda, then the module, then the local build
5. Uses `find` to locate each `*_flye.log` and prints its last 10 lines

---

## Task 9: Clean Re-run

Deleted everything and reran from pipeline script.

---

## Task 10: Documentation

This README.

---

## Task 11: Pushing to GitHub

The raw data is excluded by the repository `.gitignore` (`*.fastq.gz` and `assignments/assignment_06/data/`). Everything else is pushed.

---

## Reflection

### Challenges

I ran into some naming differences that had to be fixed. Having so many files did mean alternating between them in terminal was a little tedious. 

### New Things I Learned

Practiced creating full pipeline with organized structure and tested using an ai agent to help with code and orchestration.

### Thoughts on the Three Methods

Conda did finish the fastest, though I feel like it cannot always be trusted. I would say we have the most control over the locally managed version of the software, but it also is work to set up and maintain. I think which I use will depend on what tool and how I am using it, conda for common tools and local for things that are less common and I want full control over versioning and such.

---

## AI Usage

Used Claude Opus 5.5 to review and edit scripts, create README structure, and test agent submission to SLURM.
