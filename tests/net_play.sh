#!/usr/bin/env bash
# Copies of the game play each other over real sockets, and must all see the same match.
# usage: tests/net_play.sh LABEL [name=value ...] [--net-lag=MS --net-jitter=MS --net-loss=PERCENT]
#   GUESTS=1   how many join     SECONDS_MAX=60  how long they may take
#   HOST_ARGS, GUEST_ARGS        more arguments for one side only, such as quit=5
#   ONLINE=1   meet by room code instead of on the network. Needs --net-meet and --net-stun.
#   OUT=DIR    where logs go, /tmp/slabfall-net by default
set -u
label=$1
shift
root=$(cd "$(dirname "$0")/.." && pwd)
dir=${OUT:-/tmp/slabfall-net}/$label
most=${SECONDS_MAX:-60}
mkdir -p "$dir"
rm -f "$dir"/*.json "$dir"/*.log "$dir"/code
online=()
[ -n "${ONLINE:-}" ] && online=("online=$dir/code")

play() {
	local role=$1 name=$2
	shift 2
	timeout $((most + 5)) "${GODOT:-godot}" --headless --path "$root" tests/net_play.tscn -- \
		"$role" "$dir/$name.json" game="$label" limit="$most" "${online[@]}" "$@" >"$dir/$name.log" 2>&1
}

# shellcheck disable=SC2086
play host host name="$label" guests="${GUESTS:-1}" "$@" ${HOST_ARGS:-} &
for i in $(seq "${GUESTS:-1}"); do
	# shellcheck disable=SC2086
	play guest "guest$i" name="Guest $i" "$@" ${GUEST_ARGS:-} &
done
wait
python3 "$root/tests/net_play_check.py" "$dir"
