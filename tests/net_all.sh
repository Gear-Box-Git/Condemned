#!/usr/bin/env bash
# The networked matches CI plays, a few at a time. usage: tests/net_all.sh
cd "$(dirname "$0")/.." || exit 1
python3 tests/net_meet.py 18080 18478 &
meet=$!
trap 'kill $meet' EXIT
failed=0
finish() {
	for job in "$@"; do wait "$job" || failed=1; done
}
HOST_ARGS=car=van GUEST_ARGS=car=hatch tests/net_play.sh lan points=2 hurry=28 --net-lag=30 --net-jitter=8 &
a=$!
ONLINE=1 HOST_ARGS=car=rod GUEST_ARGS=car=van tests/net_play.sh internet place=whiteout points=2 hurry=28 --net-lag=60 --net-jitter=25 --net-loss=4 \
	--net-meet=http://127.0.0.1:18080 --net-stun=127.0.0.1:18478 &
b=$!
finish $a $b
GUEST_ARGS=quit=4 tests/net_play.sh guest_leaves points=1 hurry=32 &
a=$!
HOST_ARGS=quit=4 tests/net_play.sh host_leaves points=1 &
b=$!
finish $a $b
exit $failed
