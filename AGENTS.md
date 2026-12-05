# Agent Guidelines

This repository lives on the William & Mary HPC (bora / SciClone). Follow these rules when working here.

## Conda

- **Never run `conda init`.** It modifies shell startup files and breaks other environments.
- Load conda through the module system instead:

  ```bash
  module load miniforge3
  source "$(conda info --base)/etc/profile.d/conda.sh"
  ```

## Login node

- **Never run anything on the login node that takes more than 30 seconds on a single core.**
- Quick inspection (reading files, `ls`, `head`, `git`) is fine.
- Downloads, builds, environment creation, and assemblies must be submitted as SLURM jobs (`sbatch`) or left for the user to run.

## Data and large files

- **Always put data and big output files on scratch (`/sciclone/scr10/$USER/...`) or `data10`, never in the home directory.** Point scripts to that location (instructor guidance). Home has a small quota.
- Build paths from `$USER` so a grader can run the pipeline from a clean copy without editing.

## Git

- **Never commit or push.** The user reviews staged changes themselves
