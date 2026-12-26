#!/bin/sh
# Random runs with fixed seeds, and then every run of small models, which needs
# Java as `specs/check-fully.sh` does. `pnpm spec` does not run this. It takes about
# four minutes.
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

for main in smallTogether; do
  echo "$main, every run: $all"
  quint verify instances.qnt --main "$main" --backend tlc --invariants $all --verbosity 1
done

for main in tiny tinyTogether; do
  echo "$main, every run: comesToRest"
  quint verify instances.qnt --main "$main" --backend tlc --temporal comesToRest --verbosity 1
done
