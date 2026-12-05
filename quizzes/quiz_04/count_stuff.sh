#!/bin/bash
set -ueo pipefail 

DIR=$1

NUM=$(ls -l $DIR | wc -l)

echo $NUM
