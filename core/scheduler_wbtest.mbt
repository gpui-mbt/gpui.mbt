///|
test "bulk cancelling future timers compacts internal storage without advancing time" {
  let app = App::new().unwrap()
  app.start().unwrap()
  let tasks : Array[Task] = []
  let mut i = 0
  while i < 1000 {
    let task = app.schedule_after(60000UL + i.to_uint64(), _ => Ok(())).unwrap()
    tasks.push(task)
    i += 1
  }
  assert_eq(app.inner.val.timers.length(), 1000)

  // Cancel all 1000 timers without calling run_ready, schedule_after, or advance_time_by.
  for task in tasks {
    assert_true(task.cancel())
  }
  assert_eq(app.pending_work(), 0)
  assert_eq(app.inner.val.timers.length(), 0)
  assert_true(app.inner.val.next_timer_deadline is None)
  assert_eq(app.inner.val.cancelled_timers, 0)
  app.request_stop().unwrap()
}

///|
test "partial bulk timer cancellation shrinks storage while keeping live deadlines" {
  let app = App::new().unwrap()
  app.start().unwrap()
  let fired = Ref(0)
  let tasks : Array[Task] = []
  let mut i = 0
  while i < 1000 {
    let delay = if i < 900 { 1000UL } else { 500UL }
    let task = app
      .schedule_after(delay, fn(_tc) {
        fired.val += 1
        Ok(())
      })
      .unwrap()
    tasks.push(task)
    i += 1
  }
  let mut c = 0
  while c < 900 {
    assert_true(tasks[c].cancel())
    c += 1
  }
  assert_eq(app.pending_work(), 100)
  assert_true(app.inner.val.timers.length() <= 200)
  assert_true(app.inner.val.next_timer_deadline == Some(500UL))

  app.advance_time_by(500UL).unwrap()
  assert_eq(app.run_ready(500).unwrap(), 100)
  assert_eq(fired.val, 100)
  assert_eq(app.pending_work(), 0)
  assert_eq(app.inner.val.timers.length(), 0)
  app.request_stop().unwrap()
}

///|
test "bulk cancelling ready tasks and promoted timers compacts work_queue" {
  let app = App::new().unwrap()
  app.start().unwrap()
  let tasks : Array[Task] = []
  let mut i = 0
  while i < 1000 {
    tasks.push(app.dispatch(_ => Ok(())).unwrap())
    i += 1
  }
  for task in tasks {
    assert_true(task.cancel())
  }
  assert_eq(app.pending_work(), 0)
  assert_eq(app.inner.val.work_queue.length(), 0)
  assert_eq(app.inner.val.work_head, 0)
  assert_eq(app.inner.val.cancelled_work, 0)

  // Promoted timer cancelled before run_ready routes cancellation to work_queue.
  let promoted = app.schedule_after(20UL, _ => Ok(())).unwrap()
  app.advance_time_by(20UL).unwrap()
  assert_eq(app.inner.val.timers.length(), 0)
  assert_eq(app.inner.val.work_queue.length(), 1)
  assert_true(promoted.cancel())
  assert_eq(app.inner.val.work_queue.length(), 0)
  assert_eq(app.inner.val.cancelled_timers, 0)
  assert_eq(app.inner.val.cancelled_work, 0)
  assert_eq(app.pending_work(), 0)

  // Mixed work + timers clear internal storage cleanly on request_stop.
  ignore(app.dispatch(_ => Ok(())).unwrap())
  ignore(app.schedule_after(10000UL, _ => Ok(())).unwrap())
  app.request_stop().unwrap()
  assert_eq(app.pending_work(), 0)
  assert_eq(app.inner.val.timers.length(), 0)
  assert_eq(app.inner.val.work_queue.length(), 0)
}
