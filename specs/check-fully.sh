#!/bin/sh
# What holds, checked by random runs with fixed seeds, and then by every run of
# the small models: `pnpm spec:full`. The second part needs Java 17 or later, and
# Quint fetches the checker (TLC) the first time. The clock and the room are
# checked for runs of any length, and the product for as much as its budget in
# `instances.qnt` allows.
set -eu
cd "$(dirname "$0")"
trap 'rm -rf _apalache-out' EXIT

# file, instance, what can happen, samples, then the properties that must hold
runs() {
  file=$1 main=$2 step=$3 samples=$4
  shift 4
  echo "$main, $step: $*"
  # Without --max-samples, a seed means one run only.
  quint run "$file" --main "$main" --step "$step" --invariants "$@" \
    --max-steps 50 --max-samples "$samples" --seed 1 --verbosity 1
}

# file, instance, what can happen, then the properties that must hold
all_runs() {
  file=$1 main=$2 step=$3
  shift 3
  echo "$main, $step: $*"
  quint verify "$file" --main "$main" --step "$step" --invariants "$@" \
    --backend tlc --verbosity 1
}

runs clockCheck.qnt clockAsBuilt step 2000 \
  callFollowsPhase kindSetOnEntry sameNextEnd stoppedIsNotPast jumpIsExactUnlessStretched \
  oneBank soloKeepsTally silenceBanksNothing
runs roomCheck.qnt roomInOrder connected 1000 connectedMeansListed halvesAgree
runs roomCheck.qnt roomInOrder step 1000 \
  hereMeansSocket alarmCoversAll closedMeansNobodyOn awayMeansOffCall noMicBeforeBreak \
  emptySessionEnds
runs instances.qnt asBuilt step 500 \
  onePomoOpen filedStaysFiled ignoringChangesNothing noAnswerGuessed
runs instances.qnt asBuilt withDropouts 500 pressesAreAnswered devicesAgree
runs instances.qnt asBuiltAlone step 500 \
  onePomoOpen filedStaysFiled ignoringChangesNothing noAnswerGuessed
runs instances.qnt withFix withFailures 500 noWorkLost pageHearsEveryChange
runs instances.qnt turnsWithFix withFailures 500 \
  noWorkLost noWorkMerged everyMinuteCounted pageHearsEveryChange
runs instances.qnt turnsWithFixUndone withFailures 500 \
  noWorkLost noWorkMerged everyMinuteCounted pageHearsEveryChange

always="onePomoOpen filedStaysFiled ignoringChangesNothing noAnswerGuessed"
promise3="noWorkLost noWorkTwice noWorkMerged everyMinuteCounted pageHearsEveryChange"
in_step="pressesAreAnswered devicesAgree"

all_runs clockCheck.qnt clockAsBuilt step \
  callFollowsPhase kindSetOnEntry sameNextEnd stoppedIsNotPast jumpIsExactUnlessStretched \
  oneBank soloKeepsTally silenceBanksNothing
all_runs roomCheck.qnt roomInOrder step \
  hereMeansSocket alarmCoversAll closedMeansNobodyOn awayMeansOffCall noMicBeforeBreak \
  emptySessionEnds
all_runs roomCheck.qnt roomInOrder connected connectedMeansListed halvesAgree

# Nobody's press crosses another change, and none is lost.
all_runs instances.qnt smallTurnsAsBuilt connected $promise3 $always $in_step
# Presses cross and are lost, as built and with the fix.
all_runs instances.qnt smallAsBuilt withFailures $always $in_step
all_runs instances.qnt smallWithFix withFailures \
  noWorkLost pageHearsEveryChange $always $in_step
all_runs instances.qnt smallWithFixUndone withFailures \
  noWorkLost pageHearsEveryChange $always $in_step
# Presses are lost, and none cross.
for main in smallTurnsWithFix smallTurnsWithFixUndone smallAloneWithFix; do
  all_runs instances.qnt $main withFailures \
    noWorkLost noWorkMerged everyMinuteCounted pageHearsEveryChange $always $in_step
done
all_runs instances.qnt smallAloneLines connected $always
