#!/bin/sh
# Random runs with fixed seeds, and then every run of small models, which needs
# Java as `specs/check-fully.sh` does. `pnpm spec` does not run this. It is to
# take under five minutes. `SIZES="smallAlone smallTogether tinyTogetherLine"`
# checks those instead, and takes far longer.
set -eu
cd "$(dirname "$0")"
trap 'rm -rf _apalache-out dependencies.dot' EXIT

all="quietMeansSame quietComes picturesDoNotRipple friendSeesIntentionOnly noWorkLost \
  everyMinuteCounted filedStaysFiled answersArePressed reloadShowsTheSame"

for main in together alone; do
  echo "$main, random runs: $all"
  quint run instances.qnt --main "$main" --invariants $all \
    --max-steps 60 --max-samples 1000 --seed 1 --verbosity 1
done

every_run() {
  main=$1
  shift
  echo "$main, every run: $*"
  quint verify instances.qnt --main "$main" --backend tlc --verbosity 1 "$@"
}

for main in ${SIZES:-tinyAlone tinyTogether}; do
  every_run "$main" --invariants $all
  every_run "$main" --temporal comesToRest
done
