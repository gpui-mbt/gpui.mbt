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

///|
test "equal deadline timers run by deadline then registration order" {
  let app = App::new().unwrap()
  app.start().unwrap()
  let order : Array[Int32] = []
  let push = fn(id : Int32) {
    fn(_tc) {
      order.push(id)
      Ok(())
    }
  }
  // Registration order: late(10, first), early(5, second), late(10, third).
  let a = app.schedule_after(10UL, push(1)).unwrap()
  let b = app.schedule_after(5UL, push(2)).unwrap()
  let c = app.schedule_after(10UL, push(3)).unwrap()
  // Zero-delay work submitted before promotion stays ahead of promoted timers.
  let d = app
    .dispatch(fn(_tc) {
      order.push(0)
      Ok(())
    })
    .unwrap()
  app.advance_time_by(10UL).unwrap()
  assert_eq(app.run_ready(10).unwrap(), 4)
  assert_eq(order, [0, 2, 1, 3])
  assert_true(a.status() is Completed)
  assert_true(b.status() is Completed)
  assert_true(c.status() is Completed)
  assert_true(d.status() is Completed)
  app.request_stop().unwrap()
}

///|
test "cancel after promotion prevents execution and releases the queue entry" {
  let app = App::new().unwrap()
  app.start().unwrap()
  let fired = Ref(0)
  let timer = app
    .schedule_after(25UL, fn(_tc) {
      fired.val += 1
      Ok(())
    })
    .unwrap()
  app.advance_time_by(25UL).unwrap()
  // Promoted timer is now queued as ready work and still cancellable.
  assert_eq(app.pending_work(), 1)
  assert_true(timer.cancel())
  assert_false(timer.cancel())
  assert_eq(app.pending_work(), 0)
  assert_eq(app.run_ready(10).unwrap(), 0)
  assert_eq(fired.val, 0)
  assert_true(timer.status() is Cancelled)
  app.request_stop().unwrap()
}

///|
test "zero budget promotes due timers but processes no callbacks" {
  let app = App::new().unwrap()
  app.start().unwrap()
  let order : Array[Int32] = []
  let timer = app
    .schedule_after(10UL, fn(_tc) {
      order.push(1)
      Ok(())
    })
    .unwrap()
  ignore(
    app
    .dispatch(fn(_tc) {
      order.push(2)
      Ok(())
    })
    .unwrap(),
  )
  app.advance_time_by(10UL).unwrap()
  assert_eq(app.pending_work(), 2)
  assert_eq(app.run_ready(0).unwrap(), 0)
  assert_eq(order, [])
  assert_eq(app.pending_work(), 2)
  assert_eq(app.run_ready(1).unwrap(), 1)
  assert_eq(order, [2])
  assert_true(timer.status() is Queued)
  assert_eq(app.run_ready(1).unwrap(), 1)
  assert_eq(order, [2, 1])
  app.request_stop().unwrap()
}

///|
test "request_stop releases queued work, promoted tasks, and timers" {
  let app = App::new().unwrap()
  app.start().unwrap()
  let fired = Ref(0)
  let callback = fn(_tc) {
    fired.val += 1
    Ok(())
  }
  let tasks : Array[Task] = []
  let mut i = 0
  while i < 5 {
    tasks.push(app.dispatch(callback).unwrap())
    i += 1
  }
  let timer = app.schedule_after(10UL, callback).unwrap()
  let future = app.schedule_after(60000UL, callback).unwrap()
  app.advance_time_by(10UL).unwrap()
  // One promoted timer plus five dispatched tasks are queued; one future timer remains.
  assert_eq(app.pending_work(), 7)
  app.request_stop().unwrap()
  assert_eq(app.pending_work(), 0)
  assert_eq(app.inner.val.work_queue.length(), 0)
  assert_eq(app.inner.val.work_head, 0)
  assert_eq(app.inner.val.timers.length(), 0)
  assert_true(app.inner.val.next_timer_deadline is None)
  assert_eq(fired.val, 0)
  for task in tasks {
    assert_true(task.status() is Cancelled)
  }
  assert_true(timer.status() is Cancelled)
  assert_true(future.status() is Cancelled)
  assert_true(app.run_ready(10) is Err(_))
}
