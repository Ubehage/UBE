; Native thread mechanics. Generated source entry thunks own typed capture cleanup.
%ube.worker = type { ptr, i64, ptr, i64, i64, i64, ptr, ptr, %ube.thread, i64, i64, i64, %ube.rootframe }
@ube.thread.next = internal global i64 1
declare dllimport ptr @CreateThread(ptr, i64, ptr, ptr, i32, ptr)
define ptr @ube.target.thread.start(ptr %procedure, ptr %argument) {
entry:
  %handle = call ptr @CreateThread(ptr null, i64 8388608, ptr %procedure, ptr %argument, i32 65536, ptr null)
  ret ptr %handle
}
define i32 @ube.target.thread.wait(ptr %handle, i32 %milliseconds) {
entry:
  %result = call i32 @WaitForSingleObject(ptr %handle, i32 %milliseconds)
  ret i32 %result
}
define i1 @ube.target.thread.close(ptr %handle) {
entry:
  %status = call i32 @CloseHandle(ptr %handle)
  %ok = icmp ne i32 %status, 0
  ret i1 %ok
}
define internal { i1, i64 } @ube.thread.failure(ptr %ctx, i64 %number) {
entry:
  store i64 %number, ptr %ctx, align 8
  ret { i1, i64 } zeroinitializer
}
define internal { i1, i64 } @ube.thread.value(i64 %value) {
entry:
  %pair = insertvalue { i1, i64 } { i1 true, i64 0 }, i64 %value, 1
  ret { i1, i64 } %pair
}
define internal void @ube.thread.registry.lock(ptr %program) {
entry:
  %lock = getelementptr %ube.program, ptr %program, i32 0, i32 11
  br label %acquire
acquire:
  %attempt = cmpxchg ptr %lock, i64 0, i64 1 acquire monotonic
  %ok = extractvalue { i64, i1 } %attempt, 1
  br i1 %ok, label %done, label %yield
yield:
  call void @Sleep(i32 0)
  br label %acquire
done:
  ret void
}
define internal void @ube.thread.registry.unlock(ptr %program) {
entry:
  %lock = getelementptr %ube.program, ptr %program, i32 0, i32 11
  store atomic i64 0, ptr %lock release, align 8
  ret void
}
define internal i64 @ube.thread.issue() {
entry:
  br label %retry
retry:
  %old = load atomic i64, ptr @ube.thread.next seq_cst, align 8
  %exhausted = icmp eq i64 %old, 0
  br i1 %exhausted, label %failed, label %issue
issue:
  %last = icmp eq i64 %old, 9223372036854775807
  %increment = add i64 %old, 1
  %next = select i1 %last, i64 0, i64 %increment
  %pair = cmpxchg ptr @ube.thread.next, i64 %old, i64 %next seq_cst seq_cst
  %ok = extractvalue { i64, i1 } %pair, 1
  br i1 %ok, label %done, label %retry
done:
  ret i64 %old
failed:
  ret i64 0
}
define internal ptr @ube.thread.record.new(ptr %ctx) {
entry:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 25, i64 1)
  %ok = icmp ne ptr %block, null
  br i1 %ok, label %done, label %failed
done:
  %data = getelementptr %ube.block, ptr %block, i64 1
  ret ptr %data
failed:
  ret ptr null
}
define internal void @ube.thread.record.drop(ptr %ctx, ptr %record) {
entry:
  %block = getelementptr %ube.block, ptr %record, i64 -1
  call void @ube.block.drop(ptr %ctx, ptr %block)
  ret void
}
define internal void @ube.thread.record.link(ptr %program, ptr %record) {
entry:
  %head = getelementptr %ube.program, ptr %program, i32 0, i32 10
  %old = load atomic ptr, ptr %head acquire, align 8
  store ptr %old, ptr %record, align 8
  store atomic ptr %record, ptr %head release, align 8
  ret void
}
define internal ptr @ube.thread.record.find(ptr %ctx, i64 %id) {
entry:
  %valid = icmp sgt i64 %id, 0
  br i1 %valid, label %head, label %failed
head:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %address = getelementptr %ube.program, ptr %program, i32 0, i32 10
  %first = load atomic ptr, ptr %address acquire, align 8
  br label %scan
scan:
  %record = phi ptr [ %first, %head ], [ %next, %advance ]
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %inspect, label %failed
inspect:
  %id.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 1
  %candidate = load i64, ptr %id.ptr, align 8
  %same = icmp eq i64 %candidate, %id
  br i1 %same, label %done, label %advance
advance:
  %next = load ptr, ptr %record, align 8
  br label %scan
done:
  ret ptr %record
failed:
  ret ptr null
}

define internal ptr @ube.thread.current.record(ptr %ctx) {
entry:
  %control = getelementptr %ube.thread, ptr %ctx, i32 0, i32 3
  %existing = load ptr, ptr %control, align 8
  %ready = icmp ne ptr %existing, null
  br i1 %ready, label %known, label %allocate
known:
  ret ptr %existing
allocate:
  %record = call ptr @ube.thread.record.new(ptr %ctx)
  %allocated = icmp ne ptr %record, null
  br i1 %allocated, label %identity, label %failed
identity:
  %id = call i64 @ube.thread.issue()
  %issued = icmp ne i64 %id, 0
  br i1 %issued, label %publish, label %discard
publish:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %id.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 1
  %state = getelementptr %ube.worker, ptr %record, i32 0, i32 3
  store i64 %id, ptr %id.ptr, align 8
  store atomic i64 1, ptr %state release, align 8
  call void @ube.thread.registry.lock(ptr %program)
  call void @ube.thread.record.link(ptr %program, ptr %record)
  call void @ube.thread.registry.unlock(ptr %program)
  store ptr %record, ptr %control, align 8
  ret ptr %record
discard:
  call void @ube.thread.record.drop(ptr %ctx, ptr %record)
  br label %failed
failed:
  ret ptr null
}
define { i1, i64 } @ube.thread.current(ptr %ctx) {
entry:
  %record = call ptr @ube.thread.current.record(ptr %ctx)
  %ok = icmp ne ptr %record, null
  br i1 %ok, label %done, label %failed
done:
  %id.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 1
  %id = load i64, ptr %id.ptr, align 8
  %result = call { i1, i64 } @ube.thread.value(i64 %id)
  ret { i1, i64 } %result
failed:
  %failure = call { i1, i64 } @ube.thread.failure(ptr %ctx, i64 7)
  ret { i1, i64 } %failure
}
define i1 @ube.thread.stop.requested(ptr %ctx) {
entry:
  %control = getelementptr %ube.thread, ptr %ctx, i32 0, i32 3
  %record = load ptr, ptr %control, align 8
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %inspect, label %none
inspect:
  %flag = getelementptr %ube.worker, ptr %record, i32 0, i32 5
  %stop = load atomic i64, ptr %flag seq_cst, align 8
  %requested = icmp ne i64 %stop, 0
  ret i1 %requested
none:
  ret i1 false
}

define internal i32 @ube.thread.entry(ptr %record) {
entry:
  %state = getelementptr %ube.worker, ptr %record, i32 0, i32 3
  br label %gate
gate:
  %value = load atomic i64, ptr %state acquire, align 8
  %started = icmp ne i64 %value, 0
  br i1 %started, label %run, label %yield
yield:
  call void @Sleep(i32 0)
  br label %gate
run:
  %ctx = getelementptr %ube.worker, ptr %record, i32 0, i32 8
  %entry.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 7
  %capture.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 6
  %procedure = load ptr, ptr %entry.ptr, align 8
  %capture = load ptr, ptr %capture.ptr, align 8
  %payload = getelementptr %ube.block, ptr %capture, i64 1
  call void @ube.managed.enter(ptr %ctx)
  %success = call i1 %procedure(ptr %ctx, ptr %payload)
  %error = load i64, ptr %ctx, align 8
  %saved = select i1 %success, i64 0, i64 %error
  %error.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 4
  store i64 %saved, ptr %error.ptr, align 8
  %capture.root = getelementptr %ube.worker, ptr %record, i32 0, i32 12
  call void @ube.managed.root.restore(ptr %ctx, ptr %capture.root)
  call void @ube.block.drop(ptr %ctx, ptr %capture)
  store ptr null, ptr %capture.ptr, align 8
  call void @ube.managed.discard(ptr %ctx)
  call void @ube.managed.thread.unregister(ptr %ctx)
  store i64 0, ptr %ctx, align 8
  %program = call ptr @ube.thread.program(ptr %ctx)
  %active = getelementptr %ube.program, ptr %program, i32 0, i32 7
  %completion = select i1 %success, i64 2, i64 3
  store atomic i64 %completion, ptr %state release, align 8
  %previous = atomicrmw sub ptr %active, i64 1 acq_rel
  ret i32 0
}
define { i1, i64 } @ube.thread.start(ptr %ctx, ptr %procedure, ptr %capture) {
entry:
  %null.procedure = icmp eq ptr %procedure, null
  %null.capture = icmp eq ptr %capture, null
  %invalid = or i1 %null.procedure, %null.capture
  br i1 %invalid, label %bad, label %current
current:
  %parent = call ptr @ube.thread.current.record(ptr %ctx)
  %parent.ok = icmp ne ptr %parent, null
  br i1 %parent.ok, label %allocate, label %memory
allocate:
  %record = call ptr @ube.thread.record.new(ptr %ctx)
  %allocated = icmp ne ptr %record, null
  br i1 %allocated, label %reserve, label %memory
reserve:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %active.ptr = getelementptr %ube.program, ptr %program, i32 0, i32 7
  %closed.ptr = getelementptr %ube.program, ptr %program, i32 0, i32 8
  call void @ube.thread.registry.lock(ptr %program)
  %active = load atomic i64, ptr %active.ptr acquire, align 8
  %closed = load atomic i64, ptr %closed.ptr acquire, align 8
  %full = icmp uge i64 %active, 64
  %closing = icmp ne i64 %closed, 0
  %refused = or i1 %full, %closing
  br i1 %refused, label %unlock.discard, label %identity
identity:
  %id = call i64 @ube.thread.issue()
  %issued = icmp ne i64 %id, 0
  br i1 %issued, label %admitted, label %unlock.discard
admitted:
  %prior = atomicrmw add ptr %active.ptr, i64 1 acq_rel
  call void @ube.thread.registry.unlock(ptr %program)
  %id.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 1
  %capture.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 6
  %entry.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 7
  %thread = getelementptr %ube.worker, ptr %record, i32 0, i32 8
  store i64 %id, ptr %id.ptr, align 8
  store ptr %capture, ptr %capture.ptr, align 8
  store ptr %procedure, ptr %entry.ptr, align 8
  call void @ube.thread.init(ptr %thread, ptr %program, ptr %record)
  %capture.root = getelementptr %ube.worker, ptr %record, i32 0, i32 12
  call void @ube.managed.owner.root(ptr %thread, ptr %capture.root, ptr %capture)
  call void @ube.managed.safe(ptr %ctx)
  %handle = call ptr @ube.target.thread.start(ptr @ube.thread.entry, ptr %record)
  call void @ube.managed.enter(ptr %ctx)
  %created = icmp ne ptr %handle, null
  br i1 %created, label %publish, label %unreserve
publish:
  %handle.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 2
  %state.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 3
  store ptr %handle, ptr %handle.ptr, align 8
  call void @ube.thread.registry.lock(ptr %program)
  call void @ube.thread.record.link(ptr %program, ptr %record)
  call void @ube.thread.registry.unlock(ptr %program)
  store atomic i64 1, ptr %state.ptr release, align 8
  %result = call { i1, i64 } @ube.thread.value(i64 %id)
  ret { i1, i64 } %result
unreserve:
  call void @ube.managed.root.restore(ptr %thread, ptr %capture.root)
  call void @ube.managed.thread.unregister(ptr %thread)
  %previous = atomicrmw sub ptr %active.ptr, i64 1 acq_rel
  call void @ube.thread.record.drop(ptr %ctx, ptr %record)
  %failure = call { i1, i64 } @ube.thread.failure(ptr %ctx, i64 57)
  ret { i1, i64 } %failure
unlock.discard:
  call void @ube.thread.registry.unlock(ptr %program)
  call void @ube.thread.record.drop(ptr %ctx, ptr %record)
  br label %memory
memory:
  %oom = call { i1, i64 } @ube.thread.failure(ptr %ctx, i64 7)
  ret { i1, i64 } %oom
bad:
  %bad.result = call { i1, i64 } @ube.thread.failure(ptr %ctx, i64 5)
  ret { i1, i64 } %bad.result
}

; A native handle is closed only after every admitted waiter has stopped using it.
define internal i1 @ube.thread.wait.release(ptr %ctx, ptr %record, i1 %joined) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %waiters = getelementptr %ube.worker, ptr %record, i32 0, i32 9
  %closing = getelementptr %ube.worker, ptr %record, i32 0, i32 10
  %finished = getelementptr %ube.worker, ptr %record, i32 0, i32 11
  %handle.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 2
  call void @ube.thread.registry.lock(ptr %program)
  %count = load i64, ptr %waiters, align 8
  %less = sub i64 %count, 1
  store i64 %less, ptr %waiters, align 8
  %old.done = load i64, ptr %finished, align 8
  %done = select i1 %joined, i64 1, i64 %old.done
  store i64 %done, ptr %finished, align 8
  %busy = load i64, ptr %closing, align 8
  %handle = load ptr, ptr %handle.ptr, align 8
  %last = icmp eq i64 %less, 0
  %native.done = icmp eq i64 %done, 1
  %idle = icmp eq i64 %busy, 0
  %exists = icmp ne ptr %handle, null
  %safe = and i1 %last, %native.done
  %owned = and i1 %idle, %exists
  %release = and i1 %safe, %owned
  br i1 %release, label %claim, label %keep
claim:
  store i64 1, ptr %closing, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  call void @ube.managed.safe(ptr %ctx)
  %ok = call i1 @ube.target.thread.close(ptr %handle)
  call void @ube.managed.enter(ptr %ctx)
  call void @ube.thread.registry.lock(ptr %program)
  %retained = select i1 %ok, ptr null, ptr %handle
  store ptr %retained, ptr %handle.ptr, align 8
  store i64 0, ptr %closing, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  ret i1 %ok
keep:
  call void @ube.thread.registry.unlock(ptr %program)
  ret i1 true
}
; Reads the release-published outcome independently of the persistent Err number.
define internal { i1, i64 } @ube.thread.completion(ptr %ctx, ptr %record) {
entry:
  %state = getelementptr %ube.worker, ptr %record, i32 0, i32 3
  %value = load atomic i64, ptr %state acquire, align 8
  %failed = icmp eq i64 %value, 3
  br i1 %failed, label %failure, label %success
failure:
  %error.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 4
  %error = load i64, ptr %error.ptr, align 8
  %bad = call { i1, i64 } @ube.thread.failure(ptr %ctx, i64 %error)
  ret { i1, i64 } %bad
success:
  ret { i1, i64 } { i1 true, i64 1 }
}

define internal { i1, i64 } @ube.thread.wait.core(ptr %ctx, i64 %id, i64 %timeout, i1 %observe.stop) {
entry:
  %invalid.timeout = icmp slt i64 %timeout, -1
  br i1 %invalid.timeout, label %invalid, label %lookup
lookup:
  %record = call ptr @ube.thread.record.find(ptr %ctx, i64 %id)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %self, label %invalid
self:
  %control = getelementptr %ube.thread, ptr %ctx, i32 0, i32 3
  %current = load ptr, ptr %control, align 8
  %same = icmp eq ptr %current, %record
  br i1 %same, label %invalid, label %acquire
acquire:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %handle.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 2
  %waiters = getelementptr %ube.worker, ptr %record, i32 0, i32 9
  %finished = getelementptr %ube.worker, ptr %record, i32 0, i32 11
  %closing.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 10
  %state.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 3
  call void @ube.thread.registry.lock(ptr %program)
  %done = load i64, ptr %finished, align 8
  %handle = load ptr, ptr %handle.ptr, align 8
  %closing = load i64, ptr %closing.ptr, align 8
  %already = icmp eq i64 %done, 1
  %native = icmp ne ptr %handle, null
  %idle = icmp eq i64 %closing, 0
  %borrow = and i1 %native, %idle
  br i1 %borrow, label %retain, label %unlocked
retain:
  %count = load i64, ptr %waiters, align 8
  %more = add i64 %count, 1
  store i64 %more, ptr %waiters, align 8
  br label %unlocked
unlocked:
  call void @ube.thread.registry.unlock(ptr %program)
  br i1 %already, label %already.complete, label %clock
already.complete:
  br i1 %borrow, label %release.joined, label %completed
clock:
  %started = call i64 @GetTickCount64()
  %forever = icmp eq i64 %timeout, -1
  br label %poll
poll:
  br i1 %borrow, label %native.poll, label %root.poll
native.poll:
  call void @ube.managed.safe(ptr %ctx)
  %status = call i32 @ube.target.thread.wait(ptr %handle, i32 0)
  call void @ube.managed.enter(ptr %ctx)
  %joined = icmp eq i32 %status, 0
  br i1 %joined, label %release.joined, label %native.status
native.status:
  %waiting = icmp eq i32 %status, 258
  br i1 %waiting, label %pending, label %release.failed
root.poll:
  %state = load atomic i64, ptr %state.ptr acquire, align 8
  %complete = icmp uge i64 %state, 2
  br i1 %complete, label %completed, label %pending
pending:
  %requested = call i1 @ube.thread.stop.requested(ptr %ctx)
  %stop = and i1 %requested, %observe.stop
  %now = call i64 @GetTickCount64()
  %elapsed = sub i64 %now, %started
  %deadline = icmp uge i64 %elapsed, %timeout
  %bounded = xor i1 %forever, true
  %expired = and i1 %bounded, %deadline
  %interrupted = or i1 %stop, %expired
  br i1 %interrupted, label %interrupted.wait, label %pause
pause:
  call void @ube.managed.safe(ptr %ctx)
  call void @Sleep(i32 1)
  call void @ube.managed.enter(ptr %ctx)
  br label %poll
interrupted.wait:
  br i1 %borrow, label %release.timeout, label %zero
release.timeout:
  %timeout.closed = call i1 @ube.thread.wait.release(ptr %ctx, ptr %record, i1 false)
  br i1 %timeout.closed, label %zero, label %native.failed
release.failed:
  %failed.closed = call i1 @ube.thread.wait.release(ptr %ctx, ptr %record, i1 false)
  br label %native.failed
release.joined:
  %closed = call i1 @ube.thread.wait.release(ptr %ctx, ptr %record, i1 true)
  br i1 %closed, label %completed, label %joined.cleanup.failed
joined.cleanup.failed:
  %joined.state = load atomic i64, ptr %state.ptr acquire, align 8
  %worker.failed = icmp eq i64 %joined.state, 3
  br i1 %worker.failed, label %completed, label %native.failed
completed:
  %result = call { i1, i64 } @ube.thread.completion(ptr %ctx, ptr %record)
  ret { i1, i64 } %result
zero:
  ret { i1, i64 } { i1 true, i64 0 }
invalid:
  %bad = call { i1, i64 } @ube.thread.failure(ptr %ctx, i64 5)
  ret { i1, i64 } %bad
native.failed:
  %os = call { i1, i64 } @ube.thread.failure(ptr %ctx, i64 57)
  ret { i1, i64 } %os
}

define { i1, i64 } @ube.thread.wait(ptr %ctx, i64 %id, i64 %timeout) {
entry:
  %result = call { i1, i64 } @ube.thread.wait.core(ptr %ctx, i64 %id, i64 %timeout, i1 true)
  ret { i1, i64 } %result
}
define { i1, i64 } @ube.thread.alive(ptr %ctx, i64 %id) {
entry:
  %record = call ptr @ube.thread.record.find(ptr %ctx, i64 %id)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %inspect, label %invalid
inspect:
  %state = getelementptr %ube.worker, ptr %record, i32 0, i32 3
  %value = load atomic i64, ptr %state acquire, align 8
  %running = icmp ult i64 %value, 2
  %answer = select i1 %running, i64 -1, i64 0
  %result = call { i1, i64 } @ube.thread.value(i64 %answer)
  ret { i1, i64 } %result
invalid:
  %bad = call { i1, i64 } @ube.thread.failure(ptr %ctx, i64 5)
  ret { i1, i64 } %bad
}
define { i1, i64 } @ube.thread.request.stop(ptr %ctx, i64 %id) {
entry:
  %record = call ptr @ube.thread.record.find(ptr %ctx, i64 %id)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %inspect, label %invalid
inspect:
  %state = getelementptr %ube.worker, ptr %record, i32 0, i32 3
  %value = load atomic i64, ptr %state acquire, align 8
  %running = icmp ult i64 %value, 2
  br i1 %running, label %request, label %done
request:
  %flag = getelementptr %ube.worker, ptr %record, i32 0, i32 5
  store atomic i64 1, ptr %flag seq_cst, align 8
  ret { i1, i64 } { i1 true, i64 1 }
done:
  ret { i1, i64 } { i1 true, i64 0 }
invalid:
  %bad = call { i1, i64 } @ube.thread.failure(ptr %ctx, i64 5)
  ret { i1, i64 } %bad
}

; The generated process entry publishes Main's fresh outcome before waiting for workers.
define void @ube.thread.root.complete(ptr %ctx, i1 %success) {
entry:
  %control = getelementptr %ube.thread, ptr %ctx, i32 0, i32 3
  %record = load ptr, ptr %control, align 8
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %publish, label %done
publish:
  %error.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 4
  %state.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 3
  %number = load i64, ptr %ctx, align 8
  %saved = select i1 %success, i64 0, i64 %number
  %state = select i1 %success, i64 2, i64 3
  store i64 %saved, ptr %error.ptr, align 8
  store atomic i64 %state, ptr %state.ptr release, align 8
  ret void
done:
  ret void
}
; Main's return closes no live worker prematurely, including workers with ignored IDs.
define i1 @ube.thread.drain(ptr %ctx) {
entry:
  %saved.error = load i64, ptr %ctx, align 8
  %program = call ptr @ube.thread.program(ptr %ctx)
  %head = getelementptr %ube.program, ptr %program, i32 0, i32 10
  %active.ptr = getelementptr %ube.program, ptr %program, i32 0, i32 7
  %closed.ptr = getelementptr %ube.program, ptr %program, i32 0, i32 8
  %control = getelementptr %ube.thread, ptr %ctx, i32 0, i32 3
  %self = load ptr, ptr %control, align 8
  br label %round
round:
  %first = load atomic ptr, ptr %head acquire, align 8
  br label %scan
scan:
  %record = phi ptr [ %first, %round ], [ %next, %advance ]
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %inspect, label %quiescent
inspect:
  %same = icmp eq ptr %record, %self
  br i1 %same, label %advance, label %join
join:
  %id.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 1
  %id = load i64, ptr %id.ptr, align 8
  %result = call { i1, i64 } @ube.thread.wait.core(ptr %ctx, i64 %id, i64 -1, i1 false)
  %handle.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 2
  call void @ube.thread.registry.lock(ptr %program)
  %handle = load ptr, ptr %handle.ptr, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  %released = icmp eq ptr %handle, null
  br i1 %released, label %advance, label %retained
advance:
  %next = load ptr, ptr %record, align 8
  br label %scan
quiescent:
  call void @ube.thread.registry.lock(ptr %program)
  %active = load atomic i64, ptr %active.ptr acquire, align 8
  %empty = icmp eq i64 %active, 0
  br i1 %empty, label %close, label %again
close:
  store atomic i64 1, ptr %closed.ptr release, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  store i64 %saved.error, ptr %ctx, align 8
  ret i1 true
again:
  call void @ube.thread.registry.unlock(ptr %program)
  call void @ube.managed.safe(ptr %ctx)
  call void @Sleep(i32 1)
  call void @ube.managed.enter(ptr %ctx)
  br label %round
retained:
  %remaining = load atomic i64, ptr %active.ptr acquire, align 8
  %workers.live = icmp ne i64 %remaining, 0
  br i1 %workers.live, label %retry.observation, label %failed
retry.observation:
  call void @ube.managed.safe(ptr %ctx)
  call void @Sleep(i32 1)
  call void @ube.managed.enter(ptr %ctx)
  br label %round
failed:
  store i64 %saved.error, ptr %ctx, align 8
  ret i1 false
}
; Disposes completion records only after no worker or waiter can access them.
define i1 @ube.thread.program.dispose(ptr %ctx) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %active.ptr = getelementptr %ube.program, ptr %program, i32 0, i32 7
  %closed.ptr = getelementptr %ube.program, ptr %program, i32 0, i32 8
  %head = getelementptr %ube.program, ptr %program, i32 0, i32 10
  call void @ube.thread.registry.lock(ptr %program)
  %active = load atomic i64, ptr %active.ptr acquire, align 8
  %empty = icmp eq i64 %active, 0
  br i1 %empty, label %inspect.head, label %busy
inspect.head:
  %first = load atomic ptr, ptr %head acquire, align 8
  br label %inspect
inspect:
  %record = phi ptr [ %first, %inspect.head ], [ %next, %advance ]
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %ownership, label %close.admission
ownership:
  %waiters.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 9
  %closing.ptr = getelementptr %ube.worker, ptr %record, i32 0, i32 10
  %waiters = load i64, ptr %waiters.ptr, align 8
  %closing = load i64, ptr %closing.ptr, align 8
  %waiting = icmp ne i64 %waiters, 0
  %releasing = icmp ne i64 %closing, 0
  %owned = or i1 %waiting, %releasing
  br i1 %owned, label %busy, label %advance
advance:
  %next = load ptr, ptr %record, align 8
  br label %inspect
close.admission:
  store atomic i64 1, ptr %closed.ptr release, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  br label %release
release:
  %candidate = phi ptr [ %first, %close.admission ], [ %following, %released ]
  %present = icmp ne ptr %candidate, null
  br i1 %present, label %handle, label %discard.head
handle:
  %handle.ptr = getelementptr %ube.worker, ptr %candidate, i32 0, i32 2
  %native = load ptr, ptr %handle.ptr, align 8
  %has.handle = icmp ne ptr %native, null
  br i1 %has.handle, label %close.handle, label %released
close.handle:
  call void @ube.managed.safe(ptr %ctx)
  %closed = call i1 @ube.target.thread.close(ptr %native)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %closed, label %clear, label %failed
clear:
  store ptr null, ptr %handle.ptr, align 8
  br label %released
released:
  %following = load ptr, ptr %candidate, align 8
  br label %release
discard.head:
  store atomic ptr null, ptr %head release, align 8
  %control = getelementptr %ube.thread, ptr %ctx, i32 0, i32 3
  store ptr null, ptr %control, align 8
  br label %discard
discard:
  %item = phi ptr [ %first, %discard.head ], [ %after, %drop ]
  %remains = icmp ne ptr %item, null
  br i1 %remains, label %drop, label %done
drop:
  %after = load ptr, ptr %item, align 8
  call void @ube.thread.record.drop(ptr %ctx, ptr %item)
  br label %discard
done:
  ret i1 true
busy:
  call void @ube.thread.registry.unlock(ptr %program)
  ret i1 false
failed:
  ret i1 false
}
