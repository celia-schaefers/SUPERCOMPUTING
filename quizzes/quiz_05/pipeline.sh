#!/bin/bash

set -ueo pipefail

# makes data dir with raw and clean subdirs, gets a tool and moves and extracts it into data/raw/
./scripts/01_prep_data.sh

# saves stats about each fastq to output/fastq_stats.txt
./scripts/02_get_stats.sh

# removes tarball
./scripts/03_cleanup.sh

