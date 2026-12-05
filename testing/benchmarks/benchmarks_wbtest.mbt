///|
test "monotonic benchmark clock returns positive timestamp" {
  let t1 = now_ns()
  assert_true(t1 > 0L)
  let t2 = now_ns()
  assert_true(t2 >= t1)
}

///|
test "all headless benchmark workloads produce deterministic checksums" {
  for name in bench_workload_names() {
    let a = run_named_workload(name)
    let b = run_named_workload(name)
    assert_true(a > 0L)
    assert_eq(a, b)
  }
}

///|
test "benchmark json serializer and measure helper format expected payload" {
  let (samples, checksum) = measure_workload("layout.large_tree", 1, 3)
  assert_eq(samples.length(), 3)
  for s in samples {
    assert_true(s >= 0L)
  }
  let line = format_workload_json("layout.large_tree", 1, samples, checksum)
  assert_true(line.contains("\"workload\":\"layout.large_tree\""))
  assert_true(line.contains("\"samples_ns\":["))
  assert_true(line.contains("\"checksum\":"))
}
