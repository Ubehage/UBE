%ube.managed.layout = type { i64, i64, ptr, i64, ptr, i64, ptr }
%ube.managed.array = type { i64, ptr }
%ube.managed.record = type { ptr, i64, i64, ptr, ptr, i64, i64, ptr, i64, ptr, ptr, i64, ptr }
%ube.managed.state = type { ptr, ptr, ptr, i64, i64, i64, i64, i64, i64, i64, ptr, %ube.rootframe, i64, ptr, ptr, ptr, i64, i64, i64 }
@ube.managed.next = internal global i64 1

define internal ptr @ube.managed.state(ptr %ctx) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %slot = getelementptr %ube.program, ptr %program, i32 0, i32 14
  %state = load atomic ptr, ptr %slot acquire, align 8
  ret ptr %state
}

define internal i64 @ube.managed.issue() {
entry:
  br label %attempt
attempt:
  %old = load atomic i64, ptr @ube.managed.next seq_cst, align 8
  %valid = icmp ult i64 %old, 9223372036854775807
  br i1 %valid, label %issue, label %exhausted
issue:
  %next = add i64 %old, 1
  %pair = cmpxchg ptr @ube.managed.next, i64 %old, i64 %next seq_cst seq_cst
  %won = extractvalue {i64,i1} %pair, 1
  br i1 %won, label %done, label %attempt
done:
  ret i64 %old
exhausted:
  ret i64 0
}

; Identity lookup visits allocation metadata, never graph edges.
define internal ptr @ube.managed.find(ptr %state, i64 %identity) {
entry:
  %valid = icmp sgt i64 %identity, 0
  %present = icmp ne ptr %state, null
  %ready = and i1 %valid, %present
  br i1 %ready, label %head, label %absent
head:
  %first = load atomic ptr, ptr %state acquire, align 8
  br label %scan
scan:
  %record = phi ptr [ %first, %head ], [ %next, %advance ]
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %inspect, label %absent
inspect:
  %id.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 1
  %id = load i64, ptr %id.ptr, align 8
  %same = icmp eq i64 %id, %identity
  br i1 %same, label %found, label %advance
advance:
  %next = load ptr, ptr %record, align 8
  br label %scan
found:
  ret ptr %record
absent:
  ret ptr null
}

; A frame only links exact metadata; it neither allocates nor walks managed edges.
define void @ube.managed.root.push(ptr %ctx, ptr %frame, ptr %base, ptr %layout, i64 %count) {
entry:
  %head = getelementptr %ube.thread, ptr %ctx, i32 0, i32 4
  %old = load ptr, ptr %head, align 8
  %base.ptr = getelementptr %ube.rootframe, ptr %frame, i32 0, i32 1
  %layout.ptr = getelementptr %ube.rootframe, ptr %frame, i32 0, i32 2
  %count.ptr = getelementptr %ube.rootframe, ptr %frame, i32 0, i32 3
  store ptr %old, ptr %frame, align 8
  store ptr %base, ptr %base.ptr, align 8
  store ptr %layout, ptr %layout.ptr, align 8
  store i64 %count, ptr %count.ptr, align 8
  store atomic ptr %frame, ptr %head release, align 8
  ret void
}

; Construction candidates are unpublished; dropping their root cannot run user code.
define void @ube.managed.root.pop(ptr %ctx, ptr %frame) {
entry:
  %head = getelementptr %ube.thread, ptr %ctx, i32 0, i32 4
  %candidates = getelementptr %ube.thread, ptr %ctx, i32 0, i32 5
  br label %scan
scan:
  %link = phi ptr [ %candidates, %entry ], [ %link, %abandon ], [ %next.ptr, %keep ]
  %candidate = load ptr, ptr %link, align 8
  %done = icmp eq ptr %candidate, null
  br i1 %done, label %unlink, label %inspect
inspect:
  %next.ptr = getelementptr %ube.managed.record, ptr %candidate, i32 0, i32 4
  %owner.ptr = getelementptr %ube.managed.record, ptr %candidate, i32 0, i32 3
  %owner = load ptr, ptr %owner.ptr, align 8
  %mine = icmp eq ptr %owner, %frame
  br i1 %mine, label %abandon, label %keep
abandon:
  %next = load ptr, ptr %next.ptr, align 8
  store ptr %next, ptr %link, align 8
  store ptr null, ptr %owner.ptr, align 8
  store ptr null, ptr %next.ptr, align 8
  br label %scan
keep:
  br label %scan
unlink:
  %previous = load ptr, ptr %frame, align 8
  store atomic ptr %previous, ptr %head release, align 8
  ret void
}
define void @ube.managed.root.restore(ptr %ctx, ptr %sentinel) {
entry:
  %head = getelementptr %ube.thread, ptr %ctx, i32 0, i32 4
  br label %scan
scan:
  %frame = load ptr, ptr %head, align 8
  %present = icmp ne ptr %frame, null
  br i1 %present, label %pop, label %done
pop:
  %last = icmp eq ptr %frame, %sentinel
  call void @ube.managed.root.pop(ptr %ctx, ptr %frame)
  br i1 %last, label %done, label %scan
done:
  ret void
}
; Snapshot queries are legal only for the elected coordinator.
define internal ptr @ube.managed.owned(ptr %ctx) {
entry:
  %state = call ptr @ube.managed.state(ptr %ctx)
  %exists = icmp ne ptr %state, null
  br i1 %exists, label %inspect, label %bad
inspect:
  %owner.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 2
  %owner = load atomic ptr, ptr %owner.ptr acquire, align 8
  %mine = icmp eq ptr %owner, %ctx
  br i1 %mine, label %done, label %bad
done:
  ret ptr %state
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  ret ptr null
}
define i1 @ube.managed.snapshot.counts(ptr %ctx, ptr %allocations, ptr %roots) {
entry:
  %state = call ptr @ube.managed.owned(ptr %ctx)
  %ok = icmp ne ptr %state, null
  br i1 %ok, label %read, label %bad
read:
  %allocation.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 8
  %root.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 9
  %allocation.count = load i64, ptr %allocation.ptr, align 8
  %root.count = load i64, ptr %root.ptr, align 8
  %valid = icmp sge i64 %root.count, 0
  br i1 %valid, label %publish, label %snapshot.error
publish:
  store i64 %allocation.count, ptr %allocations, align 8
  store i64 %root.count, ptr %roots, align 8
  ret i1 true
snapshot.error:
  %error.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 6
  %error = load i64, ptr %error.ptr, align 8
  store atomic i64 %error, ptr %ctx monotonic, align 8
  br label %bad
bad:
  ret i1 false
}
define i1 @ube.managed.allocation.at(ptr %ctx, i64 %index, ptr %output) {
entry:
  %state = call ptr @ube.managed.owned(ptr %ctx)
  %ok = icmp ne ptr %state, null
  br i1 %ok, label %check, label %failed
check:
  %count.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 8
  %count = load i64, ptr %count.ptr, align 8
  %valid = icmp ult i64 %index, %count
  br i1 %valid, label %read, label %bad
read:
  %snapshot.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 10
  %snapshot.data = load ptr, ptr %snapshot.ptr, align 8
  %slot = getelementptr i64, ptr %snapshot.data, i64 %index
  %identity = load i64, ptr %slot, align 8
  store i64 %identity, ptr %output, align 8
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
define i1 @ube.managed.mark(ptr %ctx, i64 %identity, ptr %fresh) {
entry:
  %state = call ptr @ube.managed.owned(ptr %ctx)
  %ok = icmp ne ptr %state, null
  br i1 %ok, label %phase, label %failed
phase:
  %phase.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 4
  %phase.value = load i64, ptr %phase.ptr, align 8
  %marking = icmp eq i64 %phase.value, 1
  br i1 %marking, label %empty, label %bad
empty:
  %zero = icmp eq i64 %identity, 0
  br i1 %zero, label %unchanged, label %find
find:
  %record = call ptr @ube.managed.find(ptr %state, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %inspect, label %bad
inspect:
  %mark.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 2
  %mark = load i64, ptr %mark.ptr, align 8
  %first = icmp eq i64 %mark, 0
  br i1 %first, label %publish, label %unchanged
publish:
  store i64 1, ptr %mark.ptr, align 8
  store i64 -1, ptr %fresh, align 8
  ret i1 true
unchanged:
  store i64 0, ptr %fresh, align 8
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
define i1 @ube.managed.marked(ptr %ctx, i64 %identity, ptr %output) {
entry:
  %state = call ptr @ube.managed.owned(ptr %ctx)
  %ok = icmp ne ptr %state, null
  br i1 %ok, label %empty, label %failed
empty:
  %zero = icmp eq i64 %identity, 0
  br i1 %zero, label %unmarked, label %find
find:
  %record = call ptr @ube.managed.find(ptr %state, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %read, label %bad
read:
  %mark.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 2
  %mark = load i64, ptr %mark.ptr, align 8
  %yes = icmp ne i64 %mark, 0
  %value = select i1 %yes, i64 -1, i64 0
  store i64 %value, ptr %output, align 8
  ret i1 true
unmarked:
  store i64 0, ptr %output, align 8
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
define i1 @ube.managed.seal(ptr %ctx) {
entry:
  %state = call ptr @ube.managed.owned(ptr %ctx)
  %ok = icmp ne ptr %state, null
  br i1 %ok, label %phase, label %failed
phase:
  %phase.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 4
  %old = load i64, ptr %phase.ptr, align 8
  %marking = icmp eq i64 %old, 1
  br i1 %marking, label %commit, label %bad
commit:
  store i64 2, ptr %phase.ptr, align 8
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
; Root transfer primitives are noninterruptible and never poll or allocate.
define i64 @ube.managed.load(ptr %ctx, ptr %source, ptr %root) {
entry:
  %identity = load atomic i64, ptr %source acquire, align 8
  store atomic i64 %identity, ptr %root release, align 8
  ret i64 %identity
}
define void @ube.managed.store(ptr %ctx, ptr %destination, i64 %identity) {
entry:
  store atomic i64 %identity, ptr %destination release, align 8
  ret void
}
define void @ube.managed.return(ptr %ctx, i64 %identity) {
entry:
  %handoff = getelementptr %ube.thread, ptr %ctx, i32 0, i32 8
  store atomic i64 %identity, ptr %handoff release, align 8
  ret void
}
define i64 @ube.managed.take(ptr %ctx, ptr %root) {
entry:
  %handoff = getelementptr %ube.thread, ptr %ctx, i32 0, i32 8
  %identity = load atomic i64, ptr %handoff acquire, align 8
  store atomic i64 %identity, ptr %root release, align 8
  store atomic i64 0, ptr %handoff release, align 8
  ret i64 %identity
}
define void @ube.managed.discard(ptr %ctx) {
entry:
  %handoff = getelementptr %ube.thread, ptr %ctx, i32 0, i32 8
  store atomic i64 0, ptr %handoff release, align 8
  ret void
}
define void @ube.managed.thread.register(ptr %ctx, i64 %initial) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %roots = getelementptr %ube.thread, ptr %ctx, i32 0, i32 4
  %candidates = getelementptr %ube.thread, ptr %ctx, i32 0, i32 5
  %next = getelementptr %ube.thread, ptr %ctx, i32 0, i32 6
  %status = getelementptr %ube.thread, ptr %ctx, i32 0, i32 7
  %handoff = getelementptr %ube.thread, ptr %ctx, i32 0, i32 8
  store ptr null, ptr %roots, align 8
  store ptr null, ptr %candidates, align 8
  store atomic i64 %initial, ptr %status release, align 8
  store atomic i64 0, ptr %handoff release, align 8
  call void @ube.thread.registry.lock(ptr %program)
  %head = getelementptr %ube.program, ptr %program, i32 0, i32 15
  %old = load ptr, ptr %head, align 8
  store ptr %old, ptr %next, align 8
  store ptr %ctx, ptr %head, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  ret void
}
define void @ube.managed.thread.unregister(ptr %ctx) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.thread.registry.lock(ptr %program)
  %head = getelementptr %ube.program, ptr %program, i32 0, i32 15
  br label %scan
scan:
  %link = phi ptr [ %head, %entry ], [ %next, %advance ]
  %thread = load ptr, ptr %link, align 8
  %exists = icmp ne ptr %thread, null
  br i1 %exists, label %inspect, label %done
inspect:
  %next = getelementptr %ube.thread, ptr %thread, i32 0, i32 6
  %same = icmp eq ptr %thread, %ctx
  br i1 %same, label %unlink, label %advance
advance:
  br label %scan
unlink:
  %following = load ptr, ptr %next, align 8
  store ptr %following, ptr %link, align 8
  store ptr null, ptr %next, align 8
  %status = getelementptr %ube.thread, ptr %ctx, i32 0, i32 7
  store atomic i64 4, ptr %status release, align 8
  br label %done
done:
  call void @ube.thread.registry.unlock(ptr %program)
  ret void
}
; Calling threads publish every exact root before invoking this gate.
define void @ube.managed.enter(ptr %ctx) {
entry:
  %status = getelementptr %ube.thread, ptr %ctx, i32 0, i32 7
  %state = call ptr @ube.managed.state(ptr %ctx)
  %present = icmp ne ptr %state, null
  br i1 %present, label %admit, label %plain
plain:
  store atomic i64 0, ptr %status seq_cst, align 8
  ret void
admit:
  store atomic i64 0, ptr %status seq_cst, align 8
  %request.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 3
  %request = load atomic i64, ptr %request.ptr seq_cst, align 8
  %requested = icmp ne i64 %request, 0
  br i1 %requested, label %inspect.owner, label %done
inspect.owner:
  %owner.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 2
  %owner = load atomic ptr, ptr %owner.ptr acquire, align 8
  %mine = icmp eq ptr %owner, %ctx
  br i1 %mine, label %done, label %park
park:
  store atomic i64 1, ptr %status seq_cst, align 8
  br label %wait
wait:
  %active = load atomic i64, ptr %request.ptr seq_cst, align 8
  %finished = icmp eq i64 %active, 0
  br i1 %finished, label %admit, label %yield
yield:
  call void @Sleep(i32 0)
  br label %wait
done:
  ret void
}
define void @ube.managed.safe(ptr %ctx) {
entry:
  %status = getelementptr %ube.thread, ptr %ctx, i32 0, i32 7
  store atomic i64 2, ptr %status seq_cst, align 8
  ret void
}
; Installation occurs before project/module initialization and worker publication.
define i1 @ube.managed.install(ptr %ctx, ptr %callback) {
entry:
  %valid = icmp ne ptr %callback, null
  br i1 %valid, label %existing, label %bad
existing:
  %previous = call ptr @ube.managed.state(ptr %ctx)
  %installed = icmp ne ptr %previous, null
  br i1 %installed, label %compare, label %allocate
compare:
  %old.callback.ptr = getelementptr %ube.managed.state, ptr %previous, i32 0, i32 1
  %old.callback = load ptr, ptr %old.callback.ptr, align 8
  %same = icmp eq ptr %old.callback, %callback
  br i1 %same, label %done, label %bad
allocate:
  %end = getelementptr %ube.managed.state, ptr null, i64 1
  %bytes = ptrtoint ptr %end to i64
  %rounded = add i64 %bytes, 7
  %cells = lshr i64 %rounded, 3
  %block = call ptr @ube.memory.new(ptr %ctx, i64 %cells, i64 1)
  %allocated = icmp ne ptr %block, null
  br i1 %allocated, label %publish, label %memory
publish:
  %state = getelementptr %ube.block, ptr %block, i64 1
  %callback.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 1
  store ptr %callback, ptr %callback.ptr, align 8
  %pressure.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 18
  store i64 256, ptr %pressure.ptr, align 8
  %program = call ptr @ube.thread.program(ptr %ctx)
  %slot = getelementptr %ube.program, ptr %program, i32 0, i32 14
  store atomic ptr %state, ptr %slot release, align 8
  br label %done
done:
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  ret i1 false
memory:
  store atomic i64 7, ptr %ctx monotonic, align 8
  ret i1 false
}
; The program owns this frame's storage until orderly managed shutdown.
define void @ube.managed.globals(ptr %ctx, ptr %layout) {
entry:
  %state = call ptr @ube.managed.state(ptr %ctx)
  %exists = icmp ne ptr %state, null
  br i1 %exists, label %frame, label %done
frame:
  %root = getelementptr %ube.managed.state, ptr %state, i32 0, i32 11
  %base.ptr = getelementptr %ube.rootframe, ptr %root, i32 0, i32 1
  %old = load ptr, ptr %base.ptr, align 8
  %registered = icmp ne ptr %old, null
  br i1 %registered, label %done, label %register
register:
  %base = call ptr @ube.storage.address(ptr %ctx, i64 0)
  %present = icmp ne ptr %layout, null
  %count = zext i1 %present to i64
  call void @ube.managed.root.push(ptr %ctx, ptr %root, ptr %base, ptr %layout, i64 %count)
  br label %done
done:
  ret void
}
define internal ptr @ube.text.find(ptr %ctx, i64 %identity) {
entry:
  %state = call ptr @ube.managed.state(ptr %ctx)
  %record = call ptr @ube.managed.find(ptr %state, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %kind, label %bad
kind:
  %kind.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 11
  %value = load i64, ptr %kind.ptr, align 8
  %text = icmp eq i64 %value, 1
  br i1 %text, label %done, label %bad
done:
  ret ptr %record
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  ret ptr null
}
define internal ptr @ube.managed.candidate(ptr %ctx, i64 %identity) {
entry:
  %state = call ptr @ube.managed.state(ptr %ctx)
  %record = call ptr @ube.managed.find(ptr %state, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %owner, label %bad
owner:
  %thread.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 10
  %thread = load ptr, ptr %thread.ptr, align 8
  %mine = icmp eq ptr %thread, %ctx
  %frame.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 3
  %frame = load ptr, ptr %frame.ptr, align 8
  %private = icmp ne ptr %frame, null
  %owned = and i1 %mine, %private
  br i1 %owned, label %done, label %bad
done:
  ret ptr %record
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret ptr null
}
define internal ptr @ube.text.candidate(ptr %ctx, i64 %identity) {
entry:
  %record = call ptr @ube.text.find(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %candidate, label %failed
candidate:
  %owned = call ptr @ube.managed.candidate(ptr %ctx, i64 %identity)
  ret ptr %owned
failed:
  ret ptr null
}
define internal void @ube.managed.unlink(ptr %ctx, ptr %record) {
entry:
  %head = getelementptr %ube.thread, ptr %ctx, i32 0, i32 5
  br label %scan
scan:
  %link = phi ptr [ %head, %entry ], [ %next.ptr, %advance ]
  %item = load ptr, ptr %link, align 8
  %present = icmp ne ptr %item, null
  br i1 %present, label %inspect, label %done
inspect:
  %next.ptr = getelementptr %ube.managed.record, ptr %item, i32 0, i32 4
  %same = icmp eq ptr %item, %record
  br i1 %same, label %unlink, label %advance
advance:
  br label %scan
unlink:
  %next = load ptr, ptr %next.ptr, align 8
  store ptr %next, ptr %link, align 8
  store ptr null, ptr %next.ptr, align 8
  %owner.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 3
  %thread.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 10
  store ptr null, ptr %owner.ptr, align 8
  store ptr null, ptr %thread.ptr, align 8
  br label %done
done:
  ret void
}
define {i1,i64} @ube.text.length(ptr %ctx, ptr %slot, i1 %scalars) {
entry:
  %identity = load atomic i64, ptr %slot acquire, align 8
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %zero, label %find
find:
  %record = call ptr @ube.text.find(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %read, label %failed
read:
  %bytes.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 5
  %scalars.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 6
  %length.ptr = select i1 %scalars, ptr %scalars.ptr, ptr %bytes.ptr
  %length = load i64, ptr %length.ptr, align 8
  %result = insertvalue {i1,i64} {i1 true,i64 0}, i64 %length, 1
  ret {i1,i64} %result
zero:
  ret {i1,i64} {i1 true,i64 0}
failed:
  ret {i1,i64} zeroinitializer
}
define i1 @ube.text.read(ptr %ctx, ptr %slot, i64 %index, ptr %output) {
entry:
  %identity = load atomic i64, ptr %slot acquire, align 8
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %bounds, label %find
find:
  %record = call ptr @ube.text.find(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %check, label %failed
check:
  %length.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 5
  %length = load i64, ptr %length.ptr, align 8
  %valid = icmp ult i64 %index, %length
  br i1 %valid, label %read, label %bounds
read:
  %payload.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %payload = load ptr, ptr %payload.ptr, align 8
  %byte.ptr = getelementptr i8, ptr %payload, i64 %index
  %byte = load i8, ptr %byte.ptr, align 1
  %value = zext i8 %byte to i64
  store i64 %value, ptr %output, align 8
  ret i1 true
bounds:
  store atomic i64 9, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
; Allocation pressure uses the existing precise collector, never a new heap or worker.
define internal void @ube.managed.pressure(ptr %ctx, ptr %state) {
entry:
  %owner.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 2
  %owner = load atomic ptr, ptr %owner.ptr acquire, align 8
  %recursive = icmp eq ptr %owner, %ctx
  br i1 %recursive, label %done, label %enter
enter:
  call void @ube.managed.enter(ptr %ctx)
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  %request.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 3
  %request = load atomic i64, ptr %request.ptr seq_cst, align 8
  %requested = icmp ne i64 %request, 0
  br i1 %requested, label %unlock, label %pressure
pressure:
  %live.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 17
  %limit.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 18
  %live = load i64, ptr %live.ptr, align 8
  %limit = load i64, ptr %limit.ptr, align 8
  %due = icmp uge i64 %live, %limit
  br i1 %due, label %reserve, label %unlock
reserve:
  %half = lshr i64 %live, 1
  %small = icmp ult i64 %half, 256
  %budget = select i1 %small, i64 256, i64 %half
  %next = add i64 %live, %budget
  store i64 %next, ptr %limit.ptr, align 8
  call void @ube.program.storage.unlock(ptr %program)
  %result = call {i1,i64} @ube.managed.collect(ptr %ctx, i64 0)
  call void @ube.managed.enter(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  %survivors = load i64, ptr %live.ptr, align 8
  %survivor.half = lshr i64 %survivors, 1
  %survivor.small = icmp ult i64 %survivor.half, 256
  %survivor.budget = select i1 %survivor.small, i64 256, i64 %survivor.half
  %rearmed = add i64 %survivors, %survivor.budget
  store i64 %rearmed, ptr %limit.ptr, align 8
  br label %unlock
unlock:
  call void @ube.program.storage.unlock(ptr %program)
  br label %done
done:
  ret void
}
; Reserves collection metadata before publishing a managed record; collection never grows it.
define internal i1 @ube.managed.register(ptr %ctx, ptr %state, ptr %record) {
entry:
  %retry.used = alloca i1, align 1
  store i1 false, ptr %retry.used, align 1
  %program = call ptr @ube.thread.program(ptr %ctx)
  %request.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 3
  %phase.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 4
  %lease.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 14
  %buffer.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 15
  %capacity.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 16
  %live.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 17
  br label %lock
lock:
  call void @ube.managed.enter(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  %request = load atomic i64, ptr %request.ptr seq_cst, align 8
  %phase = load i64, ptr %phase.ptr, align 8
  %lease = load ptr, ptr %lease.ptr, align 8
  %requested = icmp ne i64 %request, 0
  %phased = icmp ne i64 %phase, 0
  %leased = icmp ne ptr %lease, null
  %active.phase = or i1 %requested, %phased
  %active = or i1 %active.phase, %leased
  br i1 %active, label %park, label %count
park:
  call void @ube.program.storage.unlock(ptr %program)
  %owner.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 2
  %owner = load atomic ptr, ptr %owner.ptr acquire, align 8
  %mine = icmp eq ptr %owner, %ctx
  br i1 %mine, label %failed, label %lock
count:
  %live = load i64, ptr %live.ptr, align 8
  %count.fits = icmp ult i64 %live, 2147483647
  br i1 %count.fits, label %capacity, label %unlock.failed
capacity:
  %needed = add i64 %live, 1
  %old.capacity = load i64, ptr %capacity.ptr, align 8
  %fits = icmp ule i64 %needed, %old.capacity
  br i1 %fits, label %publish, label %grow
grow:
  %doubled = shl i64 %old.capacity, 1
  %empty = icmp eq i64 %old.capacity, 0
  %initial = select i1 %empty, i64 16, i64 %doubled
  %too.large = icmp ugt i64 %initial, 2147483647
  %new.capacity = select i1 %too.large, i64 2147483647, i64 %initial
  %cells = shl i64 %new.capacity, 1
  %buffer = call ptr @ube.memory.new.locked(ptr %ctx, i64 %cells, i64 1)
  %allocated = icmp ne ptr %buffer, null
  br i1 %allocated, label %replace, label %retry
replace:
  %snapshot = getelementptr %ube.block, ptr %buffer, i64 1
  %queue = getelementptr i64, ptr %snapshot, i64 %new.capacity
  %snapshot.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 10
  %queue.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 13
  %old.buffer = load ptr, ptr %buffer.ptr, align 8
  store ptr %snapshot, ptr %snapshot.ptr, align 8
  store ptr %queue, ptr %queue.ptr, align 8
  store ptr %buffer, ptr %buffer.ptr, align 8
  store i64 %new.capacity, ptr %capacity.ptr, align 8
  call void @ube.block.drop(ptr %ctx, ptr %old.buffer)
  br label %publish
publish:
  %old.head = load atomic ptr, ptr %state acquire, align 8
  store ptr %old.head, ptr %record, align 8
  store atomic ptr %record, ptr %state release, align 8
  store i64 %needed, ptr %live.ptr, align 8
  call void @ube.program.storage.unlock(ptr %program)
  ret i1 true
retry:
  call void @ube.program.storage.unlock(ptr %program)
  %retried = load i1, ptr %retry.used, align 1
  br i1 %retried, label %failed, label %collect
collect:
  store i1 true, ptr %retry.used, align 1
  %collected = call {i1,i64} @ube.managed.collect(ptr %ctx, i64 0)
  br label %lock
unlock.failed:
  call void @ube.program.storage.unlock(ptr %program)
  br label %failed
failed:
  ret i1 false
}
define i1 @ube.text.create(ptr %ctx, i64 %bytes, i64 %scalars, ptr %output) {
entry:
  %negative = icmp slt i64 %bytes, 0
  %negative.scalars = icmp slt i64 %scalars, 0
  %excess.scalars = icmp ugt i64 %scalars, %bytes
  %zero.bytes = icmp eq i64 %bytes, 0
  %zero.scalars = icmp eq i64 %scalars, 0
  %one.zero = xor i1 %zero.bytes, %zero.scalars
  %a = or i1 %negative, %negative.scalars
  %b = or i1 %excess.scalars, %one.zero
  %invalid = or i1 %a, %b
  br i1 %invalid, label %bad, label %empty
empty:
  br i1 %zero.bytes, label %zero, label %owner
zero:
  store i64 0, ptr %output, align 8
  ret i1 true
owner:
  %created = call i1 @ube.managed.create(ptr %ctx, i64 %bytes, i64 %scalars, i64 1, ptr %output)
  ret i1 %created
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  ret i1 false
}
define internal i1 @ube.managed.create(ptr %ctx, i64 %bytes, i64 %scalars, i64 %kind, ptr %output) {
entry:
  %positive = icmp sgt i64 %bytes, 0
  %kind.valid = icmp sgt i64 %kind, 0
  %valid = and i1 %positive, %kind.valid
  br i1 %valid, label %owner, label %bad
owner:
  %state = call ptr @ube.managed.state(ptr %ctx)
  %ready = icmp ne ptr %state, null
  %frame.ptr = getelementptr %ube.thread, ptr %ctx, i32 0, i32 4
  %frame = load ptr, ptr %frame.ptr, align 8
  %framed = icmp ne ptr %frame, null
  %owned = and i1 %ready, %framed
  br i1 %owned, label %size, label %bad
size:
  %header.end = getelementptr %ube.managed.record, ptr null, i64 1
  %header.bytes = ptrtoint ptr %header.end to i64
  %maximum.total = sub i64 9223372036854775807, %header.bytes
  %maximum.bytes = sub i64 %maximum.total, 1023
  %too.large = icmp ugt i64 %bytes, %maximum.bytes
  br i1 %too.large, label %memory, label %allocate
allocate:
  call void @ube.managed.pressure(ptr %ctx, ptr %state)
  %total = add i64 %bytes, %header.bytes
  %rounded = add i64 %total, 1023
  %chunks = lshr i64 %rounded, 10
  %block = call ptr @ube.memory.new(ptr %ctx, i64 %chunks, i64 128)
  %allocated = icmp ne ptr %block, null
  br i1 %allocated, label %issue, label %memory
issue:
  %identity = call i64 @ube.managed.issue()
  %issued = icmp ne i64 %identity, 0
  br i1 %issued, label %initialize, label %discard
discard:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  br label %memory
initialize:
  %record = getelementptr %ube.block, ptr %block, i64 1
  %payload = getelementptr %ube.managed.record, ptr %record, i64 1
  %id.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 1
  %owner.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 3
  %candidate.next = getelementptr %ube.managed.record, ptr %record, i32 0, i32 4
  %bytes.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 5
  %scalars.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 6
  %payload.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %thread.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 10
  %kind.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 11
  store i64 %identity, ptr %id.ptr, align 8
  store ptr %frame, ptr %owner.ptr, align 8
  store i64 %bytes, ptr %bytes.ptr, align 8
  store i64 %scalars, ptr %scalars.ptr, align 8
  store ptr %payload, ptr %payload.ptr, align 8
  store ptr %ctx, ptr %thread.ptr, align 8
  store i64 %kind, ptr %kind.ptr, align 8
  %registered = call i1 @ube.managed.register(ptr %ctx, ptr %state, ptr %record)
  br i1 %registered, label %candidate, label %discard
candidate:
  %candidates = getelementptr %ube.thread, ptr %ctx, i32 0, i32 5
  %old.candidate = load ptr, ptr %candidates, align 8
  store ptr %old.candidate, ptr %candidate.next, align 8
  store ptr %record, ptr %candidates, align 8
  store i64 %identity, ptr %output, align 8
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  ret i1 false
memory:
  store atomic i64 7, ptr %ctx monotonic, align 8
  ret i1 false
}
define i1 @ube.text.write(ptr %ctx, i64 %identity, i64 %index, i64 %value) {
entry:
  %record = call ptr @ube.text.candidate(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %bounds, label %failed
bounds:
  %length.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 5
  %length = load i64, ptr %length.ptr, align 8
  %valid = icmp ult i64 %index, %length
  br i1 %valid, label %byte, label %range
byte:
  %byte.valid = icmp ule i64 %value, 255
  br i1 %byte.valid, label %write, label %bad
write:
  %payload.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %payload = load ptr, ptr %payload.ptr, align 8
  %address = getelementptr i8, ptr %payload, i64 %index
  %narrow = trunc i64 %value to i8
  store i8 %narrow, ptr %address, align 1
  ret i1 true
range:
  store atomic i64 9, ptr %ctx monotonic, align 8
  br label %failed
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
define i1 @ube.text.publish(ptr %ctx, ptr %destination, i64 %identity) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %zero, label %find
find:
  %record = call ptr @ube.text.candidate(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %commit, label %failed
commit:
  call void @ube.managed.store(ptr %ctx, ptr %destination, i64 %identity)
  call void @ube.managed.unlink(ptr %ctx, ptr %record)
  ret i1 true
zero:
  call void @ube.managed.store(ptr %ctx, ptr %destination, i64 0)
  ret i1 true
failed:
  ret i1 false
}
define i1 @ube.text.abandon(ptr %ctx, i64 %identity) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %done, label %find
find:
  %record = call ptr @ube.text.candidate(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %unlink, label %failed
unlink:
  call void @ube.managed.unlink(ptr %ctx, ptr %record)
  br label %done
done:
  ret i1 true
failed:
  ret i1 false
}
; Variant payload headers are immutable; exact layout metadata describes only data.
define internal ptr @ube.variant.find(ptr %ctx, i64 %identity) {
entry:
  %state = call ptr @ube.managed.state(ptr %ctx)
  %record = call ptr @ube.managed.find(ptr %state, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %kind, label %bad
kind:
  %kind.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 11
  %kind.value = load i64, ptr %kind.ptr, align 8
  %variant = icmp eq i64 %kind.value, 2
  br i1 %variant, label %done, label %bad
done:
  ret ptr %record
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  ret ptr null
}
define ptr @ube.variant.payload(ptr %ctx, i64 %identity) {
entry:
  %record = call ptr @ube.variant.find(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %read, label %failed
read:
  %data.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %data = load ptr, ptr %data.ptr, align 8
  ret ptr %data
failed:
  ret ptr null
}
define i1 @ube.variant.create(ptr %ctx, i64 %tag, i64 %nominal, i64 %rank, i64 %cells, ptr %layout, ptr %cleanup, ptr %output) {
entry:
  %positive = icmp sgt i64 %tag, 0
  %tag.bounded = icmp ult i64 %tag, 16384
  %nominal.valid = icmp sge i64 %nominal, 0
  %rank.valid = icmp sge i64 %rank, 0
  %a = and i1 %positive, %tag.bounded
  %b = and i1 %nominal.valid, %rank.valid
  %valid = and i1 %a, %b
  br i1 %valid, label %extent, label %bad
extent:
  %fits = icmp ule i64 %cells, 1152921504606846971
  br i1 %fits, label %allocate, label %memory
allocate:
  %payload.bytes = mul i64 %cells, 8
  %bytes = add i64 %payload.bytes, 32
  %allocated = call i1 @ube.managed.create(ptr %ctx, i64 %bytes, i64 0, i64 2, ptr %output)
  br i1 %allocated, label %initialize, label %failed
initialize:
  %identity = load i64, ptr %output, align 8
  %record = call ptr @ube.managed.candidate(ptr %ctx, i64 %identity)
  %data.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %header = load ptr, ptr %data.ptr, align 8
  %nominal.ptr = getelementptr i64, ptr %header, i64 1
  %rank.ptr = getelementptr i64, ptr %header, i64 2
  %cells.ptr = getelementptr i64, ptr %header, i64 3
  %data = getelementptr i64, ptr %header, i64 4
  store i64 %tag, ptr %header, align 8
  store i64 %nominal, ptr %nominal.ptr, align 8
  store i64 %rank, ptr %rank.ptr, align 8
  store i64 %cells, ptr %cells.ptr, align 8
  store ptr %data, ptr %data.ptr, align 8
  %layout.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 7
  %repeat.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 8
  %cleanup.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 12
  store ptr %layout, ptr %layout.ptr, align 8
  %has.layout = icmp ne ptr %layout, null
  %repeat = select i1 %has.layout, i64 1, i64 0
  store i64 %repeat, ptr %repeat.ptr, align 8
  store ptr %cleanup, ptr %cleanup.ptr, align 8
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  ret i1 false
memory:
  store atomic i64 7, ptr %ctx monotonic, align 8
  ret i1 false
failed:
  ret i1 false
}
define i1 @ube.variant.info(ptr %ctx, i64 %identity, ptr %tag.out, ptr %nominal.out, ptr %rank.out, ptr %cells.out) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %zero, label %read
read:
  %data = call ptr @ube.variant.payload(ptr %ctx, i64 %identity)
  %valid = icmp ne ptr %data, null
  br i1 %valid, label %header, label %failed
header:
  %tag.ptr = getelementptr i64, ptr %data, i64 -4
  %nominal.ptr = getelementptr i64, ptr %data, i64 -3
  %rank.ptr = getelementptr i64, ptr %data, i64 -2
  %cells.ptr = getelementptr i64, ptr %data, i64 -1
  %tag.value = load i64, ptr %tag.ptr, align 8
  %nominal.value = load i64, ptr %nominal.ptr, align 8
  %rank.value = load i64, ptr %rank.ptr, align 8
  %cells.value = load i64, ptr %cells.ptr, align 8
  br label %commit
zero:
  br label %commit
commit:
  %tag = phi i64 [0, %zero], [%tag.value, %header]
  %nominal = phi i64 [0, %zero], [%nominal.value, %header]
  %rank = phi i64 [0, %zero], [%rank.value, %header]
  %cells = phi i64 [0, %zero], [%cells.value, %header]
  store i64 %tag, ptr %tag.out, align 8
  store i64 %nominal, ptr %nominal.out, align 8
  store i64 %rank, ptr %rank.out, align 8
  store i64 %cells, ptr %cells.out, align 8
  ret i1 true
failed:
  ret i1 false
}
define {i1,i64} @ube.variant.tag(ptr %ctx, i64 %identity) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %zero, label %read
read:
  %data = call ptr @ube.variant.payload(ptr %ctx, i64 %identity)
  %valid = icmp ne ptr %data, null
  br i1 %valid, label %header, label %failed
header:
  %tag.ptr = getelementptr i64, ptr %data, i64 -4
  %tag = load i64, ptr %tag.ptr, align 8
  %result = insertvalue {i1,i64} {i1 true,i64 0}, i64 %tag, 1
  ret {i1,i64} %result
zero:
  ret {i1,i64} {i1 true,i64 0}
failed:
  ret {i1,i64} {i1 false,i64 0}
}
define {i1,i64} @ube.variant.scalar(ptr %ctx, i64 %identity) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %zero, label %read
read:
  %data = call ptr @ube.variant.payload(ptr %ctx, i64 %identity)
  %valid = icmp ne ptr %data, null
  br i1 %valid, label %header, label %failed
header:
  %tag.ptr = getelementptr i64, ptr %data, i64 -4
  %rank.ptr = getelementptr i64, ptr %data, i64 -2
  %cells.ptr = getelementptr i64, ptr %data, i64 -1
  %tag = load i64, ptr %tag.ptr, align 8
  %rank = load i64, ptr %rank.ptr, align 8
  %cells = load i64, ptr %cells.ptr, align 8
  %one = icmp eq i64 %cells, 1
  %not.array = icmp eq i64 %rank, 0
  %simple = icmp ult i64 %tag, 36
  %not.null = icmp ne i64 %tag, 1
  %a = and i1 %one, %not.array
  %b = and i1 %simple, %not.null
  %scalar = and i1 %a, %b
  br i1 %scalar, label %payload, label %mismatch
payload:
  %value = load i64, ptr %data, align 8
  %result = insertvalue {i1,i64} {i1 true,i64 0}, i64 %value, 1
  ret {i1,i64} %result
zero:
  ret {i1,i64} {i1 true,i64 0}
mismatch:
  store atomic i64 13, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret {i1,i64} {i1 false,i64 0}
}
define i1 @ube.variant.publish(ptr %ctx, ptr %destination, i64 %identity) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %zero, label %find
find:
  %record = call ptr @ube.variant.find(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %candidate, label %failed
candidate:
  %owned = call ptr @ube.managed.candidate(ptr %ctx, i64 %identity)
  %private = icmp ne ptr %owned, null
  br i1 %private, label %commit, label %failed
commit:
  call void @ube.managed.store(ptr %ctx, ptr %destination, i64 %identity)
  call void @ube.managed.unlink(ptr %ctx, ptr %record)
  ret i1 true
zero:
  call void @ube.managed.store(ptr %ctx, ptr %destination, i64 0)
  ret i1 true
failed:
  ret i1 false
}
define i1 @ube.variant.abandon(ptr %ctx, i64 %identity) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %done, label %find
find:
  %record = call ptr @ube.variant.find(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %candidate, label %failed
candidate:
  %owned = call ptr @ube.managed.candidate(ptr %ctx, i64 %identity)
  %private = icmp ne ptr %owned, null
  br i1 %private, label %unlink, label %failed
unlink:
  call void @ube.managed.unlink(ptr %ctx, ptr %record)
  br label %done
done:
  ret i1 true
failed:
  ret i1 false
}
; Checked nominal extraction never treats structurally equal payloads as the same type.
define i1 @ube.variant.match(ptr %ctx, i64 %identity, i64 %tag, i64 %nominal, i64 %rank, i64 %cells) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %mismatch, label %find
find:
  %data = call ptr @ube.variant.payload(ptr %ctx, i64 %identity)
  %valid = icmp ne ptr %data, null
  br i1 %valid, label %header, label %failed
header:
  %tag.ptr = getelementptr i64, ptr %data, i64 -4
  %nominal.ptr = getelementptr i64, ptr %data, i64 -3
  %rank.ptr = getelementptr i64, ptr %data, i64 -2
  %cells.ptr = getelementptr i64, ptr %data, i64 -1
  %actual.tag = load i64, ptr %tag.ptr, align 8
  %actual.nominal = load i64, ptr %nominal.ptr, align 8
  %actual.rank = load i64, ptr %rank.ptr, align 8
  %actual.cells = load i64, ptr %cells.ptr, align 8
  %tag.equal = icmp eq i64 %actual.tag, %tag
  %nominal.equal = icmp eq i64 %actual.nominal, %nominal
  %rank.equal = icmp eq i64 %actual.rank, %rank
  %cells.equal = icmp eq i64 %actual.cells, %cells
  %a = and i1 %tag.equal, %nominal.equal
  %b = and i1 %rank.equal, %cells.equal
  %equal = and i1 %a, %b
  br i1 %equal, label %done, label %mismatch
done:
  ret i1 true
mismatch:
  store atomic i64 13, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
; Reference extraction preserves object identity; Empty has the neutral reference.
define {i1,i64} @ube.variant.reference(ptr %ctx, i64 %identity, i64 %expected.nominal) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %zero, label %find
find:
  %data = call ptr @ube.variant.payload(ptr %ctx, i64 %identity)
  %valid = icmp ne ptr %data, null
  br i1 %valid, label %header, label %failed
header:
  %nominal.ptr = getelementptr i64, ptr %data, i64 -3
  %nominal = load i64, ptr %nominal.ptr, align 8
  %shape = call i1 @ube.variant.match(ptr %ctx, i64 %identity, i64 9, i64 %nominal, i64 0, i64 1)
  br i1 %shape, label %reference, label %failed
reference:
  %value = load i64, ptr %data, align 8
  %generic = icmp eq i64 %expected.nominal, 0
  %same = icmp eq i64 %expected.nominal, %nominal
  %nothing = icmp eq i64 %value, 0
  %compatible = or i1 %generic, %same
  %accepted = or i1 %compatible, %nothing
  br i1 %accepted, label %done, label %mismatch
done:
  %result = insertvalue {i1,i64} {i1 true,i64 0}, i64 %value, 1
  ret {i1,i64} %result
zero:
  ret {i1,i64} {i1 true,i64 0}
mismatch:
  store atomic i64 13, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret {i1,i64} {i1 false,i64 0}
}
define i1 @ube.variant.box(ptr %ctx, i64 %tag, i64 %value, ptr %layout, ptr %output) {
entry:
  %candidate = alloca i64, align 8
  %empty = icmp eq i64 %tag, 0
  br i1 %empty, label %zero, label %create
zero:
  call void @ube.managed.store(ptr %ctx, ptr %output, i64 0)
  ret i1 true
create:
  %created = call i1 @ube.variant.create(ptr %ctx, i64 %tag, i64 0, i64 0, i64 1, ptr %layout, ptr null, ptr %candidate)
  br i1 %created, label %initialize, label %failed
initialize:
  %identity = load i64, ptr %candidate, align 8
  %data = call ptr @ube.variant.payload(ptr %ctx, i64 %identity)
  store i64 %value, ptr %data, align 8
  call void @ube.managed.publish.range(ptr %ctx, ptr %data, ptr %layout, i64 1)
  %published = call i1 @ube.variant.publish(ptr %ctx, ptr %output, i64 %identity)
  ret i1 %published
failed:
  ret i1 false
}
define i1 @ube.text.candidate.info(ptr %ctx, i64 %identity, ptr %bytes.out, ptr %scalars.out) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %zero, label %find
find:
  %record = call ptr @ube.text.candidate(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %read, label %failed
read:
  %bytes.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 5
  %scalars.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 6
  %bytes = load i64, ptr %bytes.ptr, align 8
  %scalars = load i64, ptr %scalars.ptr, align 8
  store i64 %bytes, ptr %bytes.out, align 8
  store i64 %scalars, ptr %scalars.out, align 8
  ret i1 true
zero:
  store i64 0, ptr %bytes.out, align 8
  store i64 0, ptr %scalars.out, align 8
  ret i1 true
failed:
  ret i1 false
}
define i1 @ube.text.candidate.read(ptr %ctx, i64 %identity, i64 %index, ptr %output) {
entry:
  %record = call ptr @ube.text.candidate(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %bounds, label %failed
bounds:
  %length.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 5
  %length = load i64, ptr %length.ptr, align 8
  %valid = icmp ult i64 %index, %length
  br i1 %valid, label %read, label %range
read:
  %payload.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %payload = load ptr, ptr %payload.ptr, align 8
  %address = getelementptr i8, ptr %payload, i64 %index
  %byte = load i8, ptr %address, align 1
  %wide = zext i8 %byte to i64
  store i64 %wide, ptr %output, align 8
  ret i1 true
range:
  store atomic i64 9, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
; Text goes to a library as bytes of the system code page that end with zero, and comes back the same way.
; In front of the bytes lie their count and the buffer made before it for the same call.
define internal void @ube.library.text.release(ptr %text) {
entry:
  br label %next
next:
  %current = phi ptr [ %text, %entry ], [ %previous, %drop ]
  %more = icmp ne ptr %current, null
  br i1 %more, label %drop, label %done
drop:
  %block = getelementptr i8, ptr %current, i64 -16
  %link = getelementptr i8, ptr %current, i64 -8
  %previous = load ptr, ptr %link, align 8
  %released = call i1 @ube.target.release(ptr %block)
  br label %next
done:
  ret void
}
define ptr @ube.target.library.text(ptr %ctx, ptr %slot, ptr %before) {
entry:
  %identity = load atomic i64, ptr %slot acquire, align 8
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %size, label %find
find:
  %record = call ptr @ube.text.find(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %measure, label %failed
measure:
  %bytes.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 5
  %bytes = load i64, ptr %bytes.ptr, align 8
  %payload.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %payload = load ptr, ptr %payload.ptr, align 8
  %fits = icmp ult i64 %bytes, 134217728
  br i1 %fits, label %size, label %memory
size:
  %count = phi i64 [ 0, %entry ], [ %bytes, %measure ]
  %source = phi ptr [ null, %entry ], [ %payload, %measure ]
  %quadruple = shl i64 %count, 2
  %wide.offset = add i64 %quadruple, 18
  %wide.bytes = shl i64 %count, 1
  %total = add i64 %wide.offset, %wide.bytes
  %block = call ptr @ube.target.allocate(i64 %total)
  %allocated = icmp ne ptr %block, null
  br i1 %allocated, label %ready, label %memory
ready:
  %text = getelementptr i8, ptr %block, i64 16
  %link = getelementptr i8, ptr %block, i64 8
  store ptr %before, ptr %link, align 8
  %none = icmp eq i64 %count, 0
  br i1 %none, label %finish, label %widen
widen:
  %wide = getelementptr i8, ptr %block, i64 %wide.offset
  %count32 = trunc i64 %count to i32
  %units = call i32 @MultiByteToWideChar(i32 65001, i32 0, ptr %source, i32 %count32, ptr %wide, i32 %count32)
  %widened = icmp sgt i32 %units, 0
  br i1 %widened, label %narrow, label %invalid
narrow:
  %capacity = trunc i64 %quadruple to i32
  %written = call i32 @WideCharToMultiByte(i32 0, i32 0, ptr %wide, i32 %units, ptr %text, i32 %capacity, ptr null, ptr null)
  %narrowed = icmp sgt i32 %written, 0
  br i1 %narrowed, label %finish, label %invalid
finish:
  %length32 = phi i32 [ 0, %ready ], [ %written, %narrow ]
  %length = zext i32 %length32 to i64
  store i64 %length, ptr %block, align 8
  ret ptr %text
invalid:
  %dropped = call i1 @ube.target.release(ptr %block)
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
memory:
  store atomic i64 7, ptr %ctx monotonic, align 8
  br label %failed
failed:
  call void @ube.library.text.release(ptr %before)
  ret ptr null
}
define i1 @ube.target.library.text.back(ptr %ctx, ptr %slot, ptr %text, i1 %keep) {
entry:
  %created = alloca i64, align 8
  %block = getelementptr i8, ptr %text, i64 -16
  %length = load i64, ptr %block, align 8
  %some = icmp ne i64 %length, 0
  %wanted = and i1 %keep, %some
  br i1 %wanted, label %scratch, label %done
scratch:
  %wide.bytes = shl i64 %length, 1
  %utf8.bytes = mul i64 %length, 3
  %total = add i64 %wide.bytes, %utf8.bytes
  %work = call ptr @ube.target.allocate(i64 %total)
  %allocated = icmp ne ptr %work, null
  br i1 %allocated, label %widen, label %memory
widen:
  %length32 = trunc i64 %length to i32
  %units = call i32 @MultiByteToWideChar(i32 0, i32 0, ptr %text, i32 %length32, ptr %work, i32 %length32)
  %widened = icmp sgt i32 %units, 0
  br i1 %widened, label %encode, label %invalid
encode:
  %bytes.start = getelementptr i8, ptr %work, i64 %wide.bytes
  %capacity = trunc i64 %utf8.bytes to i32
  %encoded = call i32 @WideCharToMultiByte(i32 65001, i32 0, ptr %work, i32 %units, ptr %bytes.start, i32 %capacity, ptr null, ptr null)
  %valid = icmp sgt i32 %encoded, 0
  br i1 %valid, label %count, label %invalid
count:
  %bytes = zext i32 %encoded to i64
  br label %scan
scan:
  %index = phi i64 [ 0, %count ], [ %index.next, %scan ]
  %scalars = phi i64 [ 0, %count ], [ %scalars.next, %scan ]
  %byte.ptr = getelementptr i8, ptr %bytes.start, i64 %index
  %byte = load i8, ptr %byte.ptr, align 1
  %high = and i8 %byte, -64
  %lead = icmp ne i8 %high, -128
  %one = zext i1 %lead to i64
  %scalars.next = add i64 %scalars, %one
  %index.next = add i64 %index, 1
  %scanned = icmp eq i64 %index.next, %bytes
  br i1 %scanned, label %create, label %scan
create:
  %made = call i1 @ube.text.create(ptr %ctx, i64 %bytes, i64 %scalars.next, ptr %created)
  br i1 %made, label %locate, label %abandon
locate:
  %identity = load i64, ptr %created, align 8
  %record = call ptr @ube.text.candidate(ptr %ctx, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %fill, label %abandon
fill:
  %payload.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %payload = load ptr, ptr %payload.ptr, align 8
  br label %copy
copy:
  %at = phi i64 [ 0, %fill ], [ %at.next, %copy ]
  %from = getelementptr i8, ptr %bytes.start, i64 %at
  %to = getelementptr i8, ptr %payload, i64 %at
  %moved = load i8, ptr %from, align 1
  store i8 %moved, ptr %to, align 1
  %at.next = add i64 %at, 1
  %copied = icmp eq i64 %at.next, %bytes
  br i1 %copied, label %publish, label %copy
publish:
  %published = call i1 @ube.text.publish(ptr %ctx, ptr %slot, i64 %identity)
  %work.released = call i1 @ube.target.release(ptr %work)
  br label %done
invalid:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %abandon
abandon:
  %work.dropped = call i1 @ube.target.release(ptr %work)
  br label %done
memory:
  store atomic i64 7, ptr %ctx monotonic, align 8
  br label %done
done:
  %result = phi i1 [ true, %entry ], [ %published, %publish ], [ false, %abandon ], [ false, %memory ]
  %released = call i1 @ube.target.release(ptr %block)
  ret i1 %result
}
; Only fresh private owners receive their immutable precise layout.
define void @ube.managed.owner.layout(ptr %ctx, ptr %block, ptr %layout, i64 %count) {
entry:
  %present = icmp ne ptr %block, null
  br i1 %present, label %attach, label %done
attach:
  %layout.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 3
  %count.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 4
  %managed = icmp ne ptr %layout, null
  %repeat = select i1 %managed, i64 %count, i64 0
  store ptr %layout, ptr %layout.ptr, align 8
  store i64 %repeat, ptr %count.ptr, align 8
  br label %done
done:
  ret void
}
; Retention alone does not root a native block; active leases publish this frame.
define void @ube.managed.owner.root(ptr %ctx, ptr %frame, ptr %block) {
entry:
  %present = icmp ne ptr %block, null
  br i1 %present, label %read, label %empty
read:
  %layout.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 3
  %count.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 4
  %layout = load ptr, ptr %layout.ptr, align 8
  %count = load i64, ptr %count.ptr, align 8
  %base = getelementptr %ube.block, ptr %block, i64 1
  call void @ube.managed.root.push(ptr %ctx, ptr %frame, ptr %base, ptr %layout, i64 %count)
  ret void
empty:
  call void @ube.managed.root.push(ptr %ctx, ptr %frame, ptr null, ptr null, i64 0)
  ret void
}
; Native-owner pointers are accepted only when present in this program's block registry.
define internal i1 @ube.managed.block.valid(ptr %ctx, ptr %wanted) {
entry:
  %head = call ptr @ube.memory.head(ptr %ctx)
  %first = load ptr, ptr %head, align 8
  br label %scan
scan:
  %block = phi ptr [ %first, %entry ], [ %next, %advance ]
  %exists = icmp ne ptr %block, null
  br i1 %exists, label %inspect, label %absent
inspect:
  %same = icmp eq ptr %block, %wanted
  br i1 %same, label %found, label %advance
advance:
  %next = load ptr, ptr %block, align 8
  br label %scan
found:
  ret i1 true
absent:
  ret i1 false
}
; This bounded recursion decodes finite metadata, never follows managed identities.
; Found=True returns one exact identity. Found=False returns the slot count, or -1 on error.
define internal {i1,i64} @ube.managed.layout.visit(ptr %ctx, ptr %base, ptr %layout, i64 %repeat, i64 %index, i64 %depth) {
entry:
  %empty = icmp eq i64 %repeat, 0
  br i1 %empty, label %zero, label %validate
validate:
  %base.present = icmp ne ptr %base, null
  %layout.present = icmp ne ptr %layout, null
  %repeat.valid = icmp ule i64 %repeat, 2147483647
  %depth.valid = icmp ult i64 %depth, 66
  %pointers = and i1 %base.present, %layout.present
  %bounds = and i1 %repeat.valid, %depth.valid
  %valid = and i1 %pointers, %bounds
  br i1 %valid, label %metadata, label %bad
metadata:
  %stride.ptr = getelementptr %ube.managed.layout, ptr %layout, i32 0, i32 0
  %refs.ptr = getelementptr %ube.managed.layout, ptr %layout, i32 0, i32 1
  %offsets.ptr = getelementptr %ube.managed.layout, ptr %layout, i32 0, i32 2
  %arrays.ptr = getelementptr %ube.managed.layout, ptr %layout, i32 0, i32 3
  %entries.ptr = getelementptr %ube.managed.layout, ptr %layout, i32 0, i32 4
  %owners.ptr = getelementptr %ube.managed.layout, ptr %layout, i32 0, i32 5
  %owner.offsets.ptr = getelementptr %ube.managed.layout, ptr %layout, i32 0, i32 6
  %stride = load i64, ptr %stride.ptr, align 8
  %refs = load i64, ptr %refs.ptr, align 8
  %offsets = load ptr, ptr %offsets.ptr, align 8
  %arrays = load i64, ptr %arrays.ptr, align 8
  %entries = load ptr, ptr %entries.ptr, align 8
  %owners = load i64, ptr %owners.ptr, align 8
  %owner.offsets = load ptr, ptr %owner.offsets.ptr, align 8
  %stride.low = icmp sgt i64 %stride, 0
  %stride.high = icmp ule i64 %stride, 2147483647
  %refs.valid = icmp ule i64 %refs, 2147483647
  %arrays.valid = icmp ule i64 %arrays, 2147483647
  %owners.valid = icmp ule i64 %owners, 2147483647
  %s = and i1 %stride.low, %stride.high
  %a = and i1 %refs.valid, %arrays.valid
  %b = and i1 %a, %owners.valid
  %counts.valid = and i1 %s, %b
  %refs.empty = icmp eq i64 %refs, 0
  %refs.present = icmp ne ptr %offsets, null
  %refs.storage = or i1 %refs.empty, %refs.present
  %arrays.empty = icmp eq i64 %arrays, 0
  %arrays.present = icmp ne ptr %entries, null
  %arrays.storage = or i1 %arrays.empty, %arrays.present
  %owners.empty = icmp eq i64 %owners, 0
  %owners.present = icmp ne ptr %owner.offsets, null
  %owners.storage = or i1 %owners.empty, %owners.present
  %lists.first = and i1 %refs.storage, %arrays.storage
  %lists.valid = and i1 %lists.first, %owners.storage
  %shape = and i1 %counts.valid, %lists.valid
  br i1 %shape, label %offset.check, label %bad
offset.check:
  %direct = mul i64 %refs, %repeat
  %direct.valid = icmp ule i64 %direct, 2147483647
  br i1 %direct.valid, label %offset.loop, label %large
offset.loop:
  %offset.index = phi i64 [ 0, %offset.check ], [ %offset.next, %offset.read ]
  %has.offset = icmp ult i64 %offset.index, %refs
  br i1 %has.offset, label %offset.read, label %direct.check
offset.read:
  %offset.ptr = getelementptr i64, ptr %offsets, i64 %offset.index
  %offset = load i64, ptr %offset.ptr, align 8
  %offset.valid = icmp ult i64 %offset, %stride
  %offset.next = add i64 %offset.index, 1
  br i1 %offset.valid, label %offset.loop, label %bad
direct.check:
  %in.direct = icmp ult i64 %index, %direct
  br i1 %in.direct, label %direct.read, label %children
direct.read:
  %element = udiv i64 %index, %refs
  %reference = urem i64 %index, %refs
  %reference.ptr = getelementptr i64, ptr %offsets, i64 %reference
  %reference.offset = load i64, ptr %reference.ptr, align 8
  %element.offset = mul i64 %element, %stride
  %cell.offset = add i64 %element.offset, %reference.offset
  %cell = getelementptr i64, ptr %base, i64 %cell.offset
  %identity = load atomic i64, ptr %cell acquire, align 8
  %direct.result = insertvalue {i1,i64} {i1 true,i64 0}, i64 %identity, 1
  ret {i1,i64} %direct.result
children:
  %child.count = add i64 %arrays, %owners
  %has.children = icmp ne i64 %child.count, 0
  %counting = icmp slt i64 %index, 0
  %remaining.direct = sub i64 %index, %direct
  %initial.index = select i1 %counting, i64 -1, i64 %remaining.direct
  br i1 %has.children, label %child.loop, label %direct.count
child.loop:
  %row = phi i64 [ 0, %children ], [ %next.row, %advance ]
  %child.index = phi i64 [ 0, %children ], [ %next.child, %advance ]
  %remaining = phi i64 [ %initial.index, %children ], [ %next.remaining, %advance ]
  %total = phi i64 [ %direct, %children ], [ %new.total, %advance ]
  %row.offset = mul i64 %row, %stride
  %row.base = getelementptr i64, ptr %base, i64 %row.offset
  %is.array = icmp ult i64 %child.index, %arrays
  br i1 %is.array, label %array, label %owner
array:
  %entry.ptr = getelementptr %ube.managed.array, ptr %entries, i64 %child.index
  %descriptor.offset = load i64, ptr %entry.ptr, align 8
  %array.layout.ptr = getelementptr %ube.managed.array, ptr %entry.ptr, i32 0, i32 1
  %array.layout = load ptr, ptr %array.layout.ptr, align 8
  %descriptor.end = add i64 %descriptor.offset, 4
  %descriptor.in = icmp ule i64 %descriptor.end, %stride
  %descriptor.nonnegative = icmp sge i64 %descriptor.offset, 0
  %descriptor.valid = and i1 %descriptor.in, %descriptor.nonnegative
  br i1 %descriptor.valid, label %array.read, label %bad
array.read:
  %descriptor = getelementptr i64, ptr %row.base, i64 %descriptor.offset
  %upper.ptr = getelementptr i64, ptr %descriptor, i64 1
  %data.ptr = getelementptr i64, ptr %descriptor, i64 2
  %lower = load i64, ptr %descriptor, align 8
  %upper = load i64, ptr %upper.ptr, align 8
  %data = load ptr, ptr %data.ptr, align 8
  %nonempty = icmp sge i64 %upper, %lower
  %difference = sub i64 %upper, %lower
  %length = add i64 %difference, 1
  %array.count = select i1 %nonempty, i64 %length, i64 0
  %array.extent = icmp ule i64 %array.count, 2147483647
  %lower.valid = icmp sge i64 %lower, -2147483648
  %upper.valid = icmp sle i64 %upper, 2147483647
  %bounds.valid = and i1 %lower.valid, %upper.valid
  %array.valid = and i1 %array.extent, %bounds.valid
  br i1 %array.valid, label %visit.array, label %bad
visit.array:
  br label %visit
owner:
  %owner.index = sub i64 %child.index, %arrays
  %owner.offset.ptr = getelementptr i64, ptr %owner.offsets, i64 %owner.index
  %owner.offset = load i64, ptr %owner.offset.ptr, align 8
  %owner.in = icmp ult i64 %owner.offset, %stride
  br i1 %owner.in, label %owner.read, label %bad
owner.read:
  %owner.slot = getelementptr i64, ptr %row.base, i64 %owner.offset
  %block = load ptr, ptr %owner.slot, align 8
  %owner.present = icmp ne ptr %block, null
  br i1 %owner.present, label %owner.validate, label %empty.owner
owner.validate:
  %registered = call i1 @ube.managed.block.valid(ptr %ctx, ptr %block)
  br i1 %registered, label %owner.layout, label %bad
owner.layout:
  %block.layout.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 3
  %block.count.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 4
  %block.layout = load ptr, ptr %block.layout.ptr, align 8
  %block.count = load i64, ptr %block.count.ptr, align 8
  %block.data = getelementptr %ube.block, ptr %block, i64 1
  br label %visit
empty.owner:
  br label %visit
visit:
  %child.base = phi ptr [ %data, %visit.array ], [ %block.data, %owner.layout ], [ null, %empty.owner ]
  %child.layout = phi ptr [ %array.layout, %visit.array ], [ %block.layout, %owner.layout ], [ null, %empty.owner ]
  %child.repeat = phi i64 [ %array.count, %visit.array ], [ %block.count, %owner.layout ], [ 0, %empty.owner ]
  %next.depth = add i64 %depth, 1
  %result = call {i1,i64} @ube.managed.layout.visit(ptr %ctx, ptr %child.base, ptr %child.layout, i64 %child.repeat, i64 %remaining, i64 %next.depth)
  %found = extractvalue {i1,i64} %result, 0
  %value = extractvalue {i1,i64} %result, 1
  br i1 %found, label %return.found, label %count.child
return.found:
  ret {i1,i64} %result
count.child:
  %child.ok = icmp sge i64 %value, 0
  br i1 %child.ok, label %sum, label %error
sum:
  %new.total = add i64 %total, %value
  %total.valid = icmp ule i64 %new.total, 2147483647
  br i1 %total.valid, label %advance, label %large
advance:
  %remaining.child = sub i64 %remaining, %value
  %next.remaining = select i1 %counting, i64 -1, i64 %remaining.child
  %increment.child = add i64 %child.index, 1
  %last.child = icmp eq i64 %increment.child, %child.count
  %next.child = select i1 %last.child, i64 0, i64 %increment.child
  %increment.row = add i64 %row, 1
  %next.row = select i1 %last.child, i64 %increment.row, i64 %row
  %more.rows = icmp ult i64 %next.row, %repeat
  br i1 %more.rows, label %child.loop, label %children.count
children.count:
  %child.result = insertvalue {i1,i64} zeroinitializer, i64 %new.total, 1
  ret {i1,i64} %child.result
direct.count:
  %count.result = insertvalue {i1,i64} zeroinitializer, i64 %direct, 1
  ret {i1,i64} %count.result
zero:
  ret {i1,i64} zeroinitializer
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %error
large:
  store atomic i64 7, ptr %ctx monotonic, align 8
  br label %error
error:
  ret {i1,i64} {i1 false,i64 -1}
}
; Enumerates published typed roots only; integers and native handles are excluded.
define internal {i1,i64} @ube.managed.roots.visit(ptr %ctx, i64 %index) {
entry:
  %remaining.ptr = alloca i64, align 8
  %total.ptr = alloca i64, align 8
  store i64 %index, ptr %remaining.ptr, align 8
  store i64 0, ptr %total.ptr, align 8
  %counting = icmp slt i64 %index, 0
  %program = call ptr @ube.thread.program(ptr %ctx)
  %head = getelementptr %ube.program, ptr %program, i32 0, i32 15
  %first = load ptr, ptr %head, align 8
  br label %threads
threads:
  %thread = phi ptr [ %first, %entry ], [ %next.thread, %advance.thread ]
  %exists = icmp ne ptr %thread, null
  br i1 %exists, label %handoff, label %done
handoff:
  %handoff.slot = getelementptr %ube.thread, ptr %thread, i32 0, i32 8
  %handoff.index = load i64, ptr %remaining.ptr, align 8
  %at.handoff = icmp eq i64 %handoff.index, 0
  br i1 %at.handoff, label %return.handoff, label %count.handoff
return.handoff:
  %handoff.value = load atomic i64, ptr %handoff.slot acquire, align 8
  %handoff.result = insertvalue {i1,i64} {i1 true,i64 0}, i64 %handoff.value, 1
  ret {i1,i64} %handoff.result
count.handoff:
  %handoff.total = load i64, ptr %total.ptr, align 8
  %with.handoff = add i64 %handoff.total, 1
  store i64 %with.handoff, ptr %total.ptr, align 8
  %less.handoff = sub i64 %handoff.index, 1
  %after.handoff = select i1 %counting, i64 -1, i64 %less.handoff
  store i64 %after.handoff, ptr %remaining.ptr, align 8
  %candidates = getelementptr %ube.thread, ptr %thread, i32 0, i32 5
  %first.candidate = load ptr, ptr %candidates, align 8
  br label %candidate.loop
candidate.loop:
  %candidate = phi ptr [ %first.candidate, %count.handoff ], [ %next.candidate, %count.candidate ]
  %candidate.exists = icmp ne ptr %candidate, null
  br i1 %candidate.exists, label %candidate.read, label %frame.start
candidate.read:
  %candidate.index = load i64, ptr %remaining.ptr, align 8
  %at.candidate = icmp eq i64 %candidate.index, 0
  br i1 %at.candidate, label %return.candidate, label %count.candidate
return.candidate:
  %candidate.id.ptr = getelementptr %ube.managed.record, ptr %candidate, i32 0, i32 1
  %candidate.id = load i64, ptr %candidate.id.ptr, align 8
  %candidate.result = insertvalue {i1,i64} {i1 true,i64 0}, i64 %candidate.id, 1
  ret {i1,i64} %candidate.result
count.candidate:
  %candidate.total = load i64, ptr %total.ptr, align 8
  %with.candidate = add i64 %candidate.total, 1
  store i64 %with.candidate, ptr %total.ptr, align 8
  %less.candidate = sub i64 %candidate.index, 1
  %after.candidate = select i1 %counting, i64 -1, i64 %less.candidate
  store i64 %after.candidate, ptr %remaining.ptr, align 8
  %candidate.next.ptr = getelementptr %ube.managed.record, ptr %candidate, i32 0, i32 4
  %next.candidate = load ptr, ptr %candidate.next.ptr, align 8
  br label %candidate.loop
frame.start:
  %frame.head = getelementptr %ube.thread, ptr %thread, i32 0, i32 4
  %first.frame = load atomic ptr, ptr %frame.head acquire, align 8
  br label %frames
frames:
  %frame = phi ptr [ %first.frame, %frame.start ], [ %next.frame, %advance.frame ]
  %frame.exists = icmp ne ptr %frame, null
  br i1 %frame.exists, label %frame.read, label %advance.thread
frame.read:
  %base.ptr = getelementptr %ube.rootframe, ptr %frame, i32 0, i32 1
  %layout.ptr = getelementptr %ube.rootframe, ptr %frame, i32 0, i32 2
  %repeat.ptr = getelementptr %ube.rootframe, ptr %frame, i32 0, i32 3
  %base = load ptr, ptr %base.ptr, align 8
  %layout = load ptr, ptr %layout.ptr, align 8
  %repeat = load i64, ptr %repeat.ptr, align 8
  %frame.index = load i64, ptr %remaining.ptr, align 8
  %result = call {i1,i64} @ube.managed.layout.visit(ptr %ctx, ptr %base, ptr %layout, i64 %repeat, i64 %frame.index, i64 0)
  %found = extractvalue {i1,i64} %result, 0
  %value = extractvalue {i1,i64} %result, 1
  br i1 %found, label %return.frame, label %count.frame
return.frame:
  ret {i1,i64} %result
count.frame:
  %frame.ok = icmp sge i64 %value, 0
  br i1 %frame.ok, label %sum.frame, label %error
sum.frame:
  %frame.total = load i64, ptr %total.ptr, align 8
  %with.frame = add i64 %frame.total, %value
  %total.valid = icmp ule i64 %with.frame, 2147483647
  br i1 %total.valid, label %advance.frame, label %large
advance.frame:
  store i64 %with.frame, ptr %total.ptr, align 8
  %less.frame = sub i64 %frame.index, %value
  %after.frame = select i1 %counting, i64 -1, i64 %less.frame
  store i64 %after.frame, ptr %remaining.ptr, align 8
  %next.frame = load ptr, ptr %frame, align 8
  br label %frames
advance.thread:
  %next.thread.ptr = getelementptr %ube.thread, ptr %thread, i32 0, i32 6
  %next.thread = load ptr, ptr %next.thread.ptr, align 8
  br label %threads
done:
  %total = load i64, ptr %total.ptr, align 8
  %answer = insertvalue {i1,i64} zeroinitializer, i64 %total, 1
  ret {i1,i64} %answer
large:
  store atomic i64 7, ptr %ctx monotonic, align 8
  br label %error
error:
  ret {i1,i64} {i1 false,i64 -1}
}
define i1 @ube.managed.root.at(ptr %ctx, i64 %index, ptr %output) {
entry:
  %state = call ptr @ube.managed.owned(ptr %ctx)
  %ready = icmp ne ptr %state, null
  br i1 %ready, label %bounds, label %failed
bounds:
  %count.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 9
  %count = load i64, ptr %count.ptr, align 8
  %valid = icmp ult i64 %index, %count
  br i1 %valid, label %read, label %bad
read:
  %result = call {i1,i64} @ube.managed.roots.visit(ptr %ctx, i64 %index)
  %found = extractvalue {i1,i64} %result, 0
  %value = extractvalue {i1,i64} %result, 1
  br i1 %found, label %publish, label %failed
publish:
  store i64 %value, ptr %output, align 8
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
define internal {i1,i64} @ube.managed.edges.visit(ptr %ctx, i64 %identity, i64 %index) {
entry:
  %state = call ptr @ube.managed.owned(ptr %ctx)
  %ready = icmp ne ptr %state, null
  br i1 %ready, label %empty, label %failed
empty:
  %zero = icmp eq i64 %identity, 0
  br i1 %zero, label %none, label %find
find:
  %record = call ptr @ube.managed.find(ptr %state, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %read, label %bad
read:
  %layout.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 7
  %repeat.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 8
  %data.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %layout = load ptr, ptr %layout.ptr, align 8
  %repeat = load i64, ptr %repeat.ptr, align 8
  %data = load ptr, ptr %data.ptr, align 8
  %result = call {i1,i64} @ube.managed.layout.visit(ptr %ctx, ptr %data, ptr %layout, i64 %repeat, i64 %index, i64 0)
  ret {i1,i64} %result
none:
  ret {i1,i64} zeroinitializer
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret {i1,i64} {i1 false,i64 -1}
}
define i1 @ube.managed.edge.count(ptr %ctx, i64 %identity, ptr %output) {
entry:
  %result = call {i1,i64} @ube.managed.edges.visit(ptr %ctx, i64 %identity, i64 -1)
  %count = extractvalue {i1,i64} %result, 1
  %valid = icmp sge i64 %count, 0
  br i1 %valid, label %publish, label %failed
publish:
  store i64 %count, ptr %output, align 8
  ret i1 true
failed:
  ret i1 false
}
define i1 @ube.managed.edge.at(ptr %ctx, i64 %identity, i64 %index, ptr %output) {
entry:
  %valid = icmp sge i64 %index, 0
  br i1 %valid, label %read, label %bad
read:
  %result = call {i1,i64} @ube.managed.edges.visit(ptr %ctx, i64 %identity, i64 %index)
  %found = extractvalue {i1,i64} %result, 0
  %value = extractvalue {i1,i64} %result, 1
  br i1 %found, label %publish, label %not.found
not.found:
  %error = icmp slt i64 %value, 0
  br i1 %error, label %failed, label %bad
publish:
  store i64 %value, ptr %output, align 8
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
; Begin owns or joins one synchronous round; completed results remain until joiners consume them.
define i1 @ube.managed.begin(ptr %ctx, ptr %prior.work, ptr %prior.error) {
entry:
  %state = call ptr @ube.managed.state(ptr %ctx)
  %exists = icmp ne ptr %state, null
  br i1 %exists, label %setup, label %invalid
setup:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %owner.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 2
  %request.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 3
  %phase.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 4
  %work.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 5
  %error.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 6
  %allocation.count.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 8
  %root.count.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 9
  %joiners.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 12
  %status.ptr = getelementptr %ube.thread, ptr %ctx, i32 0, i32 7
  br label %elect
elect:
  call void @ube.thread.registry.lock(ptr %program)
  %request = load atomic i64, ptr %request.ptr seq_cst, align 8
  %active = icmp ne i64 %request, 0
  br i1 %active, label %join.check, label %admit
join.check:
  %owner = load atomic ptr, ptr %owner.ptr acquire, align 8
  %recursive = icmp eq ptr %owner, %ctx
  br i1 %recursive, label %recursive.error, label %join
recursive.error:
  call void @ube.thread.registry.unlock(ptr %program)
  br label %invalid
join:
  %joiners = load i64, ptr %joiners.ptr, align 8
  %more.joiners = add i64 %joiners, 1
  store i64 %more.joiners, ptr %joiners.ptr, align 8
  store atomic i64 1, ptr %status.ptr seq_cst, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  br label %join.wait
join.wait:
  %joining = load atomic i64, ptr %request.ptr seq_cst, align 8
  %joined = icmp eq i64 %joining, 0
  br i1 %joined, label %join.result, label %join.yield
join.yield:
  call void @Sleep(i32 0)
  br label %join.wait
join.result:
  call void @ube.thread.registry.lock(ptr %program)
  %joined.work = load i64, ptr %work.ptr, align 8
  %joined.error = load i64, ptr %error.ptr, align 8
  store i64 %joined.work, ptr %prior.work, align 8
  store i64 %joined.error, ptr %prior.error, align 8
  %remaining.joiners = load i64, ptr %joiners.ptr, align 8
  %less.joiners = sub i64 %remaining.joiners, 1
  store i64 %less.joiners, ptr %joiners.ptr, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  call void @ube.managed.enter(ptr %ctx)
  ret i1 false
admit:
  %waiting.joiners = load i64, ptr %joiners.ptr, align 8
  %readers.done = icmp eq i64 %waiting.joiners, 0
  br i1 %readers.done, label %own, label %admit.wait
admit.wait:
  store atomic i64 2, ptr %status.ptr seq_cst, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  call void @Sleep(i32 0)
  br label %elect
own:
  store atomic i64 0, ptr %status.ptr seq_cst, align 8
  store atomic ptr %ctx, ptr %owner.ptr release, align 8
  store i64 0, ptr %phase.ptr, align 8
  store i64 0, ptr %work.ptr, align 8
  store i64 0, ptr %error.ptr, align 8
  store atomic i64 1, ptr %request.ptr seq_cst, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  br label %rendezvous
rendezvous:
  call void @ube.thread.registry.lock(ptr %program)
  %thread.head = getelementptr %ube.program, ptr %program, i32 0, i32 15
  %first.thread = load ptr, ptr %thread.head, align 8
  br label %threads
threads:
  %thread = phi ptr [ %first.thread, %rendezvous ], [ %next.thread, %advance ]
  %thread.exists = icmp ne ptr %thread, null
  br i1 %thread.exists, label %inspect, label %stopped
inspect:
  %mine = icmp eq ptr %thread, %ctx
  br i1 %mine, label %advance, label %inspect.status
inspect.status:
  %thread.status.ptr = getelementptr %ube.thread, ptr %thread, i32 0, i32 7
  %thread.status = load atomic i64, ptr %thread.status.ptr seq_cst, align 8
  %running = icmp eq i64 %thread.status, 0
  br i1 %running, label %wait, label %advance
advance:
  %next.ptr = getelementptr %ube.thread, ptr %thread, i32 0, i32 6
  %next.thread = load ptr, ptr %next.ptr, align 8
  br label %threads
wait:
  call void @ube.thread.registry.unlock(ptr %program)
  call void @Sleep(i32 0)
  br label %rendezvous
stopped:
  call void @ube.thread.registry.unlock(ptr %program)
  call void @ube.program.storage.lock(ptr %program)
  %retired = call i1 @ube.memory.collect.locked(ptr %ctx)
  call void @ube.program.storage.unlock(ptr %program)
  store i64 0, ptr %prior.work, align 8
  store i64 0, ptr %prior.error, align 8
  %first.record = load atomic ptr, ptr %state acquire, align 8
  br label %snapshot
snapshot:
  %record = phi ptr [ %first.record, %stopped ], [ %next.record, %record.read ]
  %allocation.count = phi i64 [ 0, %stopped ], [ %next.count, %record.read ]
  %record.exists = icmp ne ptr %record, null
  br i1 %record.exists, label %capacity, label %roots
capacity:
  %capacity.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 16
  %capacity.value = load i64, ptr %capacity.ptr, align 8
  %room = icmp ult i64 %allocation.count, %capacity.value
  br i1 %room, label %record.read, label %metadata.error
record.read:
  %identity.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 1
  %identity = load i64, ptr %identity.ptr, align 8
  %snapshot.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 10
  %snapshot.data = load ptr, ptr %snapshot.ptr, align 8
  %slot = getelementptr i64, ptr %snapshot.data, i64 %allocation.count
  store i64 %identity, ptr %slot, align 8
  %mark.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 2
  store i64 0, ptr %mark.ptr, align 8
  %next.record = load ptr, ptr %record, align 8
  %next.count = add i64 %allocation.count, 1
  br label %snapshot
roots:
  %live.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 17
  %live = load i64, ptr %live.ptr, align 8
  %consistent = icmp eq i64 %allocation.count, %live
  br i1 %consistent, label %counts, label %metadata.error
counts:
  store i64 %allocation.count, ptr %allocation.count.ptr, align 8
  %root.result = call {i1,i64} @ube.managed.roots.visit(ptr %ctx, i64 -1)
  %root.count = extractvalue {i1,i64} %root.result, 1
  %roots.valid = icmp sge i64 %root.count, 0
  br i1 %roots.valid, label %ready, label %root.error
ready:
  store i64 %root.count, ptr %root.count.ptr, align 8
  store i64 1, ptr %phase.ptr, align 8
  ret i1 true
metadata.error:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %root.error
root.error:
  %failure = load atomic i64, ptr %ctx monotonic, align 8
  store i64 %failure, ptr %prior.error, align 8
  store i64 %failure, ptr %error.ptr, align 8
  store i64 -1, ptr %root.count.ptr, align 8
  ret i1 true
invalid:
  store i64 0, ptr %prior.work, align 8
  store i64 5, ptr %prior.error, align 8
  ret i1 false
}
define i1 @ube.managed.end(ptr %ctx, i64 %work, i64 %error) {
entry:
  %state = call ptr @ube.managed.owned(ptr %ctx)
  %ready = icmp ne ptr %state, null
  br i1 %ready, label %start, label %failed
start:
  %first = load atomic ptr, ptr %state acquire, align 8
  br label %scan
scan:
  %record = phi ptr [ %first, %start ], [ %next, %clear ]
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %clear, label %publish
clear:
  %mark.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 2
  store i64 0, ptr %mark.ptr, align 8
  %next = load ptr, ptr %record, align 8
  br label %scan
publish:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.thread.registry.lock(ptr %program)
  %owner.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 2
  %request.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 3
  %phase.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 4
  %work.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 5
  %error.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 6
  %epoch.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 7
  %epoch = load i64, ptr %epoch.ptr, align 8
  %next.epoch = add i64 %epoch, 1
  store i64 %next.epoch, ptr %epoch.ptr, align 8
  store i64 %work, ptr %work.ptr, align 8
  store i64 %error, ptr %error.ptr, align 8
  store i64 0, ptr %phase.ptr, align 8
  store atomic ptr null, ptr %owner.ptr release, align 8
  %lease.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 14
  store ptr null, ptr %lease.ptr, align 8
  store atomic i64 0, ptr %request.ptr seq_cst, align 8
  call void @ube.thread.registry.unlock(ptr %program)
  ret i1 true
failed:
  ret i1 false
}
; The ordinary UBE collector has already selected this unmarked identity after sealing.
define i1 @ube.managed.reclaim(ptr %ctx, i64 %identity) {
entry:
  %state = call ptr @ube.managed.owned(ptr %ctx)
  %ready = icmp ne ptr %state, null
  br i1 %ready, label %phase, label %failed
phase:
  %phase.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 4
  %phase.value = load i64, ptr %phase.ptr, align 8
  %sealed = icmp eq i64 %phase.value, 2
  br i1 %sealed, label %find, label %bad
find:
  %record = call ptr @ube.managed.find(ptr %state, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %inspect, label %bad
inspect:
  %mark.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 2
  %owner.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 3
  %mark = load i64, ptr %mark.ptr, align 8
  %owner = load ptr, ptr %owner.ptr, align 8
  %unmarked = icmp eq i64 %mark, 0
  %published = icmp eq ptr %owner, null
  %eligible = and i1 %unmarked, %published
  br i1 %eligible, label %cleanup, label %bad
cleanup:
  %cleanup.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 12
  %cleanup.function = load ptr, ptr %cleanup.ptr, align 8
  %has.cleanup = icmp ne ptr %cleanup.function, null
  br i1 %has.cleanup, label %retire.payload, label %lock
retire.payload:
; Retire native owners once, before taking storage locks; failed OS release may retry.
  %payload.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %payload = load ptr, ptr %payload.ptr, align 8
  call void %cleanup.function(ptr %ctx, ptr %payload)
  store ptr null, ptr %cleanup.ptr, align 8
  br label %lock
lock:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  %block = getelementptr %ube.block, ptr %record, i64 -1
  %native.head = call ptr @ube.memory.head(ptr %ctx)
  br label %native.scan
native.scan:
  %native.link = phi ptr [ %native.head, %lock ], [ %native.item, %native.advance ]
  %native.item = load ptr, ptr %native.link, align 8
  %native.exists = icmp ne ptr %native.item, null
  br i1 %native.exists, label %native.inspect, label %locked.bad
native.inspect:
  %native.same = icmp eq ptr %native.item, %block
  br i1 %native.same, label %managed.start, label %native.advance
native.advance:
  br label %native.scan
managed.start:
  br label %managed.scan
managed.scan:
  %managed.link = phi ptr [ %state, %managed.start ], [ %managed.item, %managed.advance ]
  %managed.item = load ptr, ptr %managed.link, align 8
  %managed.exists = icmp ne ptr %managed.item, null
  br i1 %managed.exists, label %managed.inspect, label %locked.bad
managed.inspect:
  %managed.same = icmp eq ptr %managed.item, %record
  br i1 %managed.same, label %release, label %managed.advance
managed.advance:
  br label %managed.scan
release:
  %next.native = load ptr, ptr %block, align 8
  %next.managed = load ptr, ptr %record, align 8
  %charge.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 2
  %charge = load atomic i64, ptr %charge.ptr monotonic, align 8
  %released = call i1 @ube.target.release(ptr %block)
  br i1 %released, label %unlink, label %retained
unlink:
  store ptr %next.native, ptr %native.link, align 8
  store atomic ptr %next.managed, ptr %managed.link release, align 8
  %live.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 17
  %live = load i64, ptr %live.ptr, align 8
  %less.live = sub i64 %live, 1
  store i64 %less.live, ptr %live.ptr, align 8
  %bytes.ptr = call ptr @ube.memory.bytes(ptr %ctx)
  %blocks.ptr = call ptr @ube.memory.count(ptr %ctx)
  %bytes = load atomic i64, ptr %bytes.ptr monotonic, align 8
  %blocks = load atomic i64, ptr %blocks.ptr monotonic, align 8
  %less.bytes = sub i64 %bytes, %charge
  %less.blocks = sub i64 %blocks, 1
  store atomic i64 %less.bytes, ptr %bytes.ptr monotonic, align 8
  store atomic i64 %less.blocks, ptr %blocks.ptr monotonic, align 8
  call void @ube.program.storage.unlock(ptr %program)
  %count.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 8
  %count = load i64, ptr %count.ptr, align 8
  br label %snapshot
snapshot:
  %index = phi i64 [ 0, %unlink ], [ %next.index, %slot ]
  %more = icmp ult i64 %index, %count
  br i1 %more, label %slot, label %done
slot:
  %snapshot.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 10
  %snapshot.data = load ptr, ptr %snapshot.ptr, align 8
  %slot.ptr = getelementptr i64, ptr %snapshot.data, i64 %index
  %slot.value = load i64, ptr %slot.ptr, align 8
  %same = icmp eq i64 %slot.value, %identity
  %new.value = select i1 %same, i64 0, i64 %slot.value
  store i64 %new.value, ptr %slot.ptr, align 8
  %next.index = add i64 %index, 1
  br label %snapshot
retained:
  call void @ube.program.storage.unlock(ptr %program)
  store atomic i64 57, ptr %ctx monotonic, align 8
  br label %failed
locked.bad:
  call void @ube.program.storage.unlock(ptr %program)
  br label %bad
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
done:
  ret i1 true
failed:
  ret i1 false
}
; The linked UBE callback runs with independent bounded support call depth.
define {i1,i64} @ube.managed.collect(ptr %ctx, i64 %report) {
entry:
  %incoming.error = load atomic i64, ptr %ctx monotonic, align 8
  %depth.ptr = getelementptr %ube.thread, ptr %ctx, i32 0, i32 1
  %incoming.depth = load atomic i64, ptr %depth.ptr monotonic, align 8
  %state = call ptr @ube.managed.state(ptr %ctx)
  %present = icmp ne ptr %state, null
  br i1 %present, label %owner, label %native
native:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  %retired = call i1 @ube.memory.collect.locked(ptr %ctx)
  call void @ube.program.storage.unlock(ptr %program)
  ret {i1,i64} {i1 true,i64 0}
owner:
  %owner.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 2
  %coordinator = load atomic ptr, ptr %owner.ptr acquire, align 8
  %recursive = icmp eq ptr %coordinator, %ctx
  br i1 %recursive, label %suppressed, label %callback
callback:
  %callback.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 1
  %procedure = load ptr, ptr %callback.ptr, align 8
  store atomic i64 0, ptr %depth.ptr monotonic, align 8
  %result = call {i1,i64} %procedure(ptr %ctx, i64 %report)
  %success = extractvalue {i1,i64} %result, 0
  %still.owner = load atomic ptr, ptr %owner.ptr acquire, align 8
  %unfinished = icmp eq ptr %still.owner, %ctx
  br i1 %unfinished, label %abort, label %restore
abort:
  %failure = load atomic i64, ptr %ctx monotonic, align 8
  %finished = call i1 @ube.managed.end(ptr %ctx, i64 0, i64 %failure)
  br label %restore
restore:
  store atomic i64 %incoming.depth, ptr %depth.ptr monotonic, align 8
  %reporting = icmp ne i64 %report, 0
  br i1 %reporting, label %done, label %preserve
preserve:
  store atomic i64 %incoming.error, ptr %ctx monotonic, align 8
  br label %done
done:
  ret {i1,i64} %result
suppressed:
  ret {i1,i64} {i1 true,i64 0}
}
; The bounded heap's numeric traversal queue is reserved within the same program quota.
define i1 @ube.managed.workspace(ptr %ctx, ptr %array, i64 %count, i64 %preserve) {
entry:
  %state = call ptr @ube.managed.owned(ptr %ctx)
  %ready = icmp ne ptr %state, null
  br i1 %ready, label %validate, label %failed
validate:
  %not.preserve = icmp eq i64 %preserve, 0
  %nonnegative = icmp sge i64 %count, 0
  %arguments = and i1 %not.preserve, %nonnegative
  br i1 %arguments, label %capacity, label %bad
capacity:
  %capacity.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 16
  %capacity.value = load i64, ptr %capacity.ptr, align 8
  %fits = icmp ule i64 %count, %capacity.value
  br i1 %fits, label %descriptor, label %memory
descriptor:
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %block.ptr = getelementptr i64, ptr %array, i64 3
  %lower = load i64, ptr %array, align 8
  %upper = load i64, ptr %upper.ptr, align 8
  %data = load ptr, ptr %data.ptr, align 8
  %block = load ptr, ptr %block.ptr, align 8
  %lease.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 14
  %lease = load ptr, ptr %lease.ptr, align 8
  %unowned = icmp eq ptr %block, null
  %empty = icmp slt i64 %upper, %lower
  %unleased = icmp eq ptr %lease, null
  %mine = icmp eq ptr %lease, %array
  %zero = icmp eq i64 %count, 0
  br i1 %zero, label %release.check, label %acquire.check
release.check:
  %empty.unleased = and i1 %empty, %unleased
  %releasable = or i1 %mine, %empty.unleased
  %release.valid = and i1 %releasable, %unowned
  br i1 %release.valid, label %release, label %bad
release:
  store i64 0, ptr %array, align 8
  store i64 -1, ptr %upper.ptr, align 8
  store ptr null, ptr %data.ptr, align 8
  store ptr null, ptr %lease.ptr, align 8
  ret i1 true
acquire.check:
  %empty.unowned = and i1 %empty, %unowned
  %available = and i1 %empty.unowned, %unleased
  br i1 %available, label %acquire, label %bad
acquire:
  %workspace.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 13
  %workspace = load ptr, ptr %workspace.ptr, align 8
  br label %clear
clear:
  %index = phi i64 [ 0, %acquire ], [ %next, %clear ]
  %cell = getelementptr i64, ptr %workspace, i64 %index
  store volatile i64 0, ptr %cell, align 8
  %next = add i64 %index, 1
  %more = icmp ult i64 %next, %count
  br i1 %more, label %clear, label %publish
publish:
  %last = sub i64 %count, 1
  store i64 0, ptr %array, align 8
  store i64 %last, ptr %upper.ptr, align 8
  store ptr %workspace, ptr %data.ptr, align 8
  store ptr %array, ptr %lease.ptr, align 8
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
memory:
  store atomic i64 7, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
; Exact typed payload publication boundary; layout/count are compiler metadata.
define void @ube.managed.publish.range(ptr %ctx, ptr %destination, ptr %layout, i64 %count) {
entry:
  fence release
  ret void
}
define i1 @ube.managed.shutdown(ptr %ctx) {
entry:
  %state = call ptr @ube.managed.state(ptr %ctx)
  %present = icmp ne ptr %state, null
  br i1 %present, label %roots, label %done
roots:
  %global = getelementptr %ube.managed.state, ptr %state, i32 0, i32 11
  %roots.ptr = getelementptr %ube.thread, ptr %ctx, i32 0, i32 4
  %root = load ptr, ptr %roots.ptr, align 8
  %is.global = icmp eq ptr %root, %global
  %no.roots = icmp eq ptr %root, null
  %ready = or i1 %is.global, %no.roots
  br i1 %ready, label %retire, label %busy
retire:
  br i1 %is.global, label %pop, label %collect
pop:
  call void @ube.managed.root.pop(ptr %ctx, ptr %global)
  br label %collect
collect:
  call void @ube.managed.discard(ptr %ctx)
  %result = call { i1, i64 } @ube.managed.collect(ptr %ctx, i64 -1)
  %success = extractvalue { i1, i64 } %result, 0
  %head = load ptr, ptr %state, align 8
  %empty = icmp eq ptr %head, null
  %clean = and i1 %success, %empty
  br i1 %clean, label %detach, label %busy
detach:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %slot = getelementptr %ube.program, ptr %program, i32 0, i32 14
  store atomic ptr null, ptr %slot release, align 8
  %metadata.ptr = getelementptr %ube.managed.state, ptr %state, i32 0, i32 15
  %metadata = load ptr, ptr %metadata.ptr, align 8
  store ptr null, ptr %metadata.ptr, align 8
  call void @ube.block.drop(ptr %ctx, ptr %metadata)
  %block = getelementptr %ube.block, ptr %state, i64 -1
  call void @ube.block.drop(ptr %ctx, ptr %block)
  br label %done
busy:
  ret i1 false
done:
  ret i1 true
}
