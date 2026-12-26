#!/bin/sh
# Looks for runs that nobody named. `pnpm spec` does not run this. Random runs with
# fixed seeds, every run of the one value beside the eight flags, and every run of
# a small model of the proposal, which needs Java 17 or later. It takes about two
# minutes.
set -eu
cd "$(dirname "$0")"
trap 'rm -rf _apalache-out' EXIT

# file, module, what can happen, samples, then the properties that must hold
runs() {
  file=$1 main=$2 step=$3 samples=$4
  shift 4
  echo "$main, $step: $*"
  quint run "$file" --main "$main" --step "$step" --invariants "$@" \
    --max-steps 40 --max-samples "$samples" --seed 1 --verbosity 1
}

quint test flagsEveryRunTest.qnt --main flagsEveryRunTest --seed 1 --backend typescript

runs oneCallRuns.qnt searchInOrder withReloads 4000 listed closed away agree pickStands here
runs oneCallRuns.qnt searchProposal withNoReload 4000 listed closed away agree pickStands here
runs oneCallRuns.qnt searchProposal withReloads 4000 listed closed away pickStands here
runs intention.qnt intention byTheRule 3000 aFriendSeesTheIntentionOnly

echo "smallProposal, onePage, every run: keeps"
timeout 300 quint verify oneCallRuns.qnt --main smallProposal --step onePage \
  --invariants keeps --backend tlc --verbosity 1
