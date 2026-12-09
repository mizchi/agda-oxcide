#!/bin/sh
set -eu

performance=$1

# Both implementations see identical inputs and must return the reference sum.
bench=$("$performance" bench --iterations 1024 --warmup 0 --runs 2)
printf '%s\n' "$bench" | awk -F, '
  NR == 1 { if ($0 != "workload,sample,iterations,wall_ns,cpu_ns,allocated_bytes,bytes_per_op,checksum") exit 1; next }
  $3 != 1024 || $4 <= 0 || $5 < 0 || $6 < 0 { exit 1 }
  /^scan_.*_early,/ && $8 != 2560 { exit 1 }
  /^scan_.*_late,/ && $8 != 1046016 { exit 1 }
  /^scan_.*_miss,/ && $8 != 1048576 { exit 1 }
  /^scan_/ && $6 > 512 { exit 1 }
  $1 == "source_equal" && ($8 != 512 || $6 > 512) { exit 1 }
  $1 == "source_copy" && ($8 != 512 || $7 <= 8) { exit 1 }
  /^check_/ && $8 != 2560 { exit 1 }
  /^check_(cached|noop_update),/ && $6 > 512 { exit 1 }
  /^check_(fresh|changed),/ && $7 <= 8 { exit 1 }
  { counts[$1]++ }
  END { if (length(counts) != 12) exit 1; for (name in counts) if (counts[name] != 2) exit 1 }
'

partial=$("$performance" bench scan_scalar_early --iterations 5 --warmup 0 --runs 1)
printf '%s\n' "$partial" | grep -Eq '^scan_scalar_early,1,5,.*,[0-9]+\.[0-9]+,11$'

profile=$("$performance" profile source_copy --iterations 64 --sampling-rate 1)
printf '%s\n' "$profile" | grep -Eq '^profile: workload=source_copy iterations=64 sampling_rate=1 checksum=32 word_samples=[1-9][0-9]*$'
printf '%s\n' "$profile" | grep -Eq 'source\.ml|copy_slice'

expect_usage_error() {
  if "$performance" "$@" >/dev/null 2>&1; then
    echo "performance command unexpectedly accepted invalid arguments" >&2
    exit 1
  else
    test "$?" -eq 2
  fi
}

expect_usage_error bench missing_workload
expect_usage_error bench --iterations 0
expect_usage_error profile
expect_usage_error profile source_copy --sampling-rate nan
echo "performance: checksums, allocation counters, sampled stacks, and CLI validation passed"
