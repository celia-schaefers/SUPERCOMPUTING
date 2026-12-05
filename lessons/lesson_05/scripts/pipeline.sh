#!/bin/bash

set -ueo pipefail

./scripts/download_seqkit.sh

./scripts/chop_files.sh

./scripts/get_stats.sh


