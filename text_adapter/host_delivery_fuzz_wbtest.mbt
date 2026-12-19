///|
fn delivery_sequence_property(input : Bytes) -> @fuzz.FuzzVerdict {
  let (session, field) = adapter_test_session("")
  let host = AdapterTestHost::new()
  let binding = start_host_text(session, host, field.caret_rect().unwrap()).unwrap()
  let mut latest = 0L
  let mut expected = ""
  let mut applied = 0
  for i in 0..<input.length() {
    let byte = input[i].to_int()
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
    if window == binding.window() &&
      epoch == binding.epoch() &&
      sequence > latest {
      latest = sequence
      expected = expected + text
      applied += 1
      if !(output is Ok(Applied(_))) {
        return Fail("fresh commit refused at index \{i}: sequence \{sequence}")
      }
    }
    let observed = session.snapshot().field().committed_document().text()
    if observed != expected || host.updates.length() != applied + 1 {
      return Fail(
        "delivery mismatch at index \{i}: seq \{sequence}, expected \{expected}, observed \{observed}, updates \{host.updates.length()}",
      )
    }
  }
  Pass
}

///|
test "moon-fuzz host delivery ordering" {
  let report = @fuzz.fuzz(
    delivery_sequence_property,
    seeds=[b"\x02", b"\x0a", b"\x13\x0a", b"\x02\x45\x03", b"\x07\x84\x06"],
    config=@fuzz.FuzzConfig::new(
      seed=20261219UL,
      max_iterations=3000,
      max_input_len=24,
      shrink_budget=128,
    ),
  )
  match report.finding {
    Some(finding) =>
      fail(
        "moon-fuzz offending input = \{@fuzz.bytes_to_hex(finding.original_input)}, minimal = \{@fuzz.bytes_to_hex(finding.minimized_input)}, iteration=\{finding.iteration}, steps=\{finding.shrink_steps}: \{finding.reason}",
      )
    None => {
      println(
        "moon-fuzz seed=20261219 iterations=\{report.iterations} passes=\{report.passes} rejects=\{report.rejects}",
      )
      assert_eq(report.iterations, 3000)
      assert_true(report.passes >= 3000)
    }
  }
}
