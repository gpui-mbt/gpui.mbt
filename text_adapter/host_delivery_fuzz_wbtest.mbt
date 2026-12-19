///|
fn fuzz_next_u64(state : Ref[UInt64]) -> UInt64 {
  let mut x = state.val
  x = x ^ (x << 13)
  x = x ^ (x >> 7)
  x = x ^ (x << 17)
  state.val = x
  x
}

///|
fn check_delivery_sequence(input : Array[Int32]) -> Result[Unit, String] {
  let (session, field) = adapter_test_session("")
  let host = AdapterTestHost::new()
  let binding = start_host_text(session, host, field.caret_rect().unwrap()).unwrap()
  let mut latest = 0L
  let mut expected = ""
  let mut applied = 0
  for i in 0..<input.length() {
    let byte = input[i]
    let sequence = ((byte & 7) - 1).to_int64()
    let text = ["A", "日", "😀", "e\u0301"][(byte >> 3) & 3]
    let window = @platform.WindowId::new(if (byte & 64) == 0 { 7L } else { 8L })
    let epoch = if (byte & 128) == 0 {
      binding.epoch()
    } else {
      binding.epoch() + 1UL
    }
    let event = @text_host.TextInputEvent::new(
      window,
      sequence,
      epoch,
      @text_host.Commit(text~),
    )
    let output = apply_host_text_event(
      session, host, binding, event, adapter_test_measure, adapter_test_admit,
    )
    if window != binding.window() {
      if !(output is Err(StaleWindow)) {
        return Err("stale window not rejected at index \{i}")
      }
    } else if epoch != binding.epoch() {
      if !(output is Err(StaleEpoch)) {
        return Err("stale epoch not rejected at index \{i}")
      }
    } else if sequence <= latest {
      if !(output is Err(InvalidEvent)) {
        return Err(
          "non-monotonic sequence \{sequence} not rejected at index \{i}",
        )
      }
    } else {
      latest = sequence
      expected = expected + text
      applied += 1
      if !(output is Ok(Applied(_))) {
        return Err("fresh commit refused at index \{i}: sequence \{sequence}")
      }
    }
    let observed = session.snapshot().field().committed_document().text()
    if observed != expected || host.updates.length() != applied + 1 {
      return Err(
        "delivery mismatch at index \{i}: seq \{sequence}, expected \{expected}, observed \{observed}, updates \{host.updates.length()}",
      )
    }
  }
  Ok(())
}

///|
test "deterministic fuzz host delivery ordering" {
  let seeds : Array[Array[Int32]] = [
    [0x02],
    [0x0a],
    [0x13, 0x0a],
    [0x02, 0x45, 0x03],
    [0x07, 0x84, 0x06],
  ]
  for i in 0..<seeds.length() {
    match check_delivery_sequence(seeds[i]) {
      Ok(_) => ()
      Err(reason) => fail("seed \{i} failed: \{reason}")
    }
  }
  let rng = Ref(20261219UL)
  for iteration in 0..<3000 {
    let len = (fuzz_next_u64(rng) % 24UL).to_int() + 1
    let input = Array::makei(len, _ => (fuzz_next_u64(rng) & 0xFFUL).to_int())
    match check_delivery_sequence(input) {
      Ok(_) => ()
      Err(reason) => fail("fuzz iteration \{iteration} failed: \{reason}")
    }
  }
}
