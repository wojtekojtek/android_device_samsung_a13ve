#!/system/bin/sh
PATH=/system/bin:/system/xbin
export PATH

LOG=/data/local/tmp/ril_dds.log
exec >>"$LOG" 2>&1
echo "--- $(date) ril_dds start ---"

# a13ve is dual-SIM, idle forever on anything else so init does not keep restarting this service.
if [ "$(getprop ro.multisim.simslotcount)" != "2" ]; then
    echo "$(date) not a 2-SIM device, idling"
    while :; do sleep 3600; done
fi

# normally init starts us on sys.boot_completed; stay safe if started early
while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 2
done

SIG='SET_PREFERRED_DATA_MODEM error 38'
TICK_UP=300 # wake interval while data is healthy
TICK_DOWN=10 # wake interval while data is down
GRACE=40 # one fallback restart if data is still down and quiet
RETRY_MIN=60
RETRY_MAX=1800
STABLE_RESET=600
SETTLE=20 # let ril-daemon come back before watching again

mobile_enabled() { [ "$(settings get global mobile_data)" = "1" ]; }
sim_loaded() { getprop gsm.sim.state | grep -q LOADED; }
airplane_on() { [ "$(settings get global airplane_mode_on)" = "1" ]; }
data_up() { ip -br addr 2>/dev/null | grep -qE '^rmnet[0-9]+[[:space:]]+UP[[:space:]]+[0-9a-fA-F:.]+'; }
in_call() { dumpsys telephony.registry 2>/dev/null | grep -qE 'mCallState=[1-9]|mRingingCallState=[1-9]|mForegroundCallState=[1-9]'; }

stamp() { date '+%m-%d %H:%M:%S.000'; }
now_s() { date +%s; }

restarts=0
backoff=0
next_restart=0
fallback_done=0
up_since=0
incident_start=$(now_s)
armed=0

rearm() {
    restarts=0
    backoff=0
    next_restart=0
    fallback_done=0
    incident_start=$(now_s)
}

restart_rild() {
    now=$(now_s)
    echo "$(date) $1; restarting ril-daemon (attempt $((restarts + 1)))"
    setprop sys.ril.dds.restart 1
    restarts=$((restarts + 1))
    fallback_done=1
    if [ "$restarts" -eq 1 ]; then
        backoff=$RETRY_MIN
    else
        backoff=$((backoff * 2))
        [ "$backoff" -gt "$RETRY_MAX" ] && backoff=$RETRY_MAX
    fi
    next_restart=$((now + backoff))
    sleep "$SETTLE"
}

# The DDS error may have been logged between boot and the moment this service
# started (boot_completed). Replay the radio buffer once so it is not missed
since=$(stamp)
if ! data_up && [ -n "$(logcat -b radio -d -e "$SIG" -m 1 2>/dev/null)" ]; then
    echo "$(date) DDS INTERNAL_ERR already present in the radio log"
    restart_rild "DDS INTERNAL_ERR with no mobile data"
fi

while :; do
    if ! mobile_enabled || ! sim_loaded || airplane_on; then
        if [ "$armed" = "1" ]; then
            echo "$(date) mobile data off or SIM not ready, pausing"
            armed=0
        fi
        sleep 60
        continue
    fi

    if [ "$armed" = "0" ]; then
        echo "$(date) mobile data enabled, watching radio log"
        armed=1
        rearm
        continue
    fi

    if data_up; then
        now=$(now_s)
        [ "$up_since" = "0" ] && up_since=$now
        if [ $((now - up_since)) -ge "$STABLE_RESET" ] && [ "$restarts" -ne 0 ]; then
            echo "$(date) data stable for ${STABLE_RESET}s, resetting backoff"
            restarts=0
            backoff=0
            next_restart=0
        fi
        tick=$TICK_UP
    else
        up_since=0
        tick=$TICK_DOWN
    fi

    # block until the DDS error is logged or tick expires
    hit=$(timeout "$tick" logcat -b radio -T "$since" -e "$SIG" -m 1 2>/dev/null)
    now=$(now_s)
    since=$(stamp)

    if [ -n "$hit" ]; then
        echo "$(date) DDS INTERNAL_ERR logged"
        if data_up; then
            echo "$(date) mobile data still up, ignoring"
            continue
        fi
        if in_call; then
            echo "$(date) call in progress, deferring restart"
            while in_call; do sleep 10; done
            if data_up; then
                echo "$(date) mobile data recovered after the call"
                continue
            fi
            now=$(now_s)
            since=$(stamp)
        fi
        if [ "$now" -lt "$next_restart" ]; then
            echo "$(date) backoff active ($((next_restart - now))s left), not restarting"
            continue
        fi
        restart_rild "DDS INTERNAL_ERR with no mobile data"
        continue
    fi

    # timer expired with no error - fall back once if data never came up
    if [ "$fallback_done" = "0" ] && [ $((now - incident_start)) -ge "$GRACE" ]; then
        data_up && continue
        if in_call; then
            sleep 10
            continue
        fi
        if [ "$now" -ge "$next_restart" ]; then
            restart_rild "no mobile data after ${GRACE}s and no DDS error"
        fi
    fi
done
