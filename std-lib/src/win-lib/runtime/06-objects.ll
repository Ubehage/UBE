; Genuine class identities share precise managed allocation metadata, never value-record identities.
define internal ptr @ube.object.find(ptr %ctx, i64 %identity) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %nothing, label %read.state
read.state:
  %state = call ptr @ube.managed.state(ptr %ctx)
  %installed = icmp ne ptr %state, null
  br i1 %installed, label %find, label %bad
find:
  %record = call ptr @ube.managed.find(ptr %state, i64 %identity)
  %exists = icmp ne ptr %record, null
  br i1 %exists, label %read.kind, label %bad
read.kind:
  %kind.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 11
  %kind = load i64, ptr %kind.ptr, align 8
  %object = icmp eq i64 %kind, 3
  br i1 %object, label %size, label %bad
size:
  %bytes.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 5
  %bytes = load i64, ptr %bytes.ptr, align 8
  %valid = icmp uge i64 %bytes, 24
  br i1 %valid, label %done, label %bad
done:
  ret ptr %record
nothing:
  store atomic i64 91, ptr %ctx monotonic, align 8
  ret ptr null
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  ret ptr null
}
; Header: immutable class descriptor, atomic owning thread context, owner-only recursion.
define i1 @ube.object.create(ptr %ctx, ptr %descriptor, ptr %layout, i64 %bytes, ptr %cleanup, ptr %output) {
entry:
  %identity.slot = alloca i64, align 8
  %descriptor.valid = icmp ne ptr %descriptor, null
  %output.valid = icmp ne ptr %output, null
  %size.valid = icmp ule i64 %bytes, 9223372036854775783
  %pointers.valid = and i1 %descriptor.valid, %output.valid
  %valid = and i1 %pointers.valid, %size.valid
  br i1 %valid, label %allocate, label %bad
allocate:
  %total = add i64 %bytes, 24
  %allocated = call i1 @ube.managed.create(ptr %ctx, i64 %total, i64 0, i64 3, ptr %identity.slot)
  br i1 %allocated, label %initialize, label %failed
initialize:
  %identity = load i64, ptr %identity.slot, align 8
  ; A rejected candidate stays frame-owned for ordinary cleanup; output is untouched.
  %record = call ptr @ube.managed.candidate(ptr %ctx, i64 %identity)
  %present = icmp ne ptr %record, null
  br i1 %present, label %metadata, label %failed
metadata:
  %data.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %header = load ptr, ptr %data.ptr, align 8
  %fields = getelementptr i8, ptr %header, i64 24
  store ptr %descriptor, ptr %header, align 8
  store ptr %fields, ptr %data.ptr, align 8
  %layout.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 7
  %count.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 8
  %cleanup.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 12
  %has.layout = icmp ne ptr %layout, null
  %count = zext i1 %has.layout to i64
  store ptr %layout, ptr %layout.ptr, align 8
  store i64 %count, ptr %count.ptr, align 8
  store ptr %cleanup, ptr %cleanup.ptr, align 8
  store i64 %identity, ptr %output, align 8
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
; The caller keeps an exact identity root alive while using the returned field address.
define ptr @ube.object.address(ptr %ctx, i64 %identity, ptr %descriptor) {
entry:
  %record = call ptr @ube.object.find(ptr %ctx, i64 %identity)
  %present = icmp ne ptr %record, null
  br i1 %present, label %type, label %failed
type:
  %data.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %fields = load ptr, ptr %data.ptr, align 8
  %header = getelementptr i8, ptr %fields, i64 -24
  %actual = load ptr, ptr %header, align 8
  %same = icmp eq ptr %actual, %descriptor
  br i1 %same, label %done, label %bad
done:
  ret ptr %fields
bad:
  store atomic i64 13, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret ptr null
}
; Source Object may hide its static class, but each instance retains its exact nominal identity.
define {i1,i64} @ube.object.nominal(ptr %ctx, i64 %identity) {
entry:
  %empty = icmp eq i64 %identity, 0
  br i1 %empty, label %nothing, label %find
find:
  %record = call ptr @ube.object.find(ptr %ctx, i64 %identity)
  %present = icmp ne ptr %record, null
  br i1 %present, label %descriptor, label %failed
descriptor:
  %data.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %fields = load ptr, ptr %data.ptr, align 8
  %header = getelementptr i8, ptr %fields, i64 -24
  %description = load ptr, ptr %header, align 8
  %described = icmp ne ptr %description, null
  br i1 %described, label %read.nominal, label %bad
read.nominal:
  %nominal = load i64, ptr %description, align 8
  %valid = icmp sgt i64 %nominal, 0
  br i1 %valid, label %done, label %bad
done:
  %result = insertvalue {i1,i64} {i1 true,i64 0}, i64 %nominal, 1
  ret {i1,i64} %result
nothing:
  ret {i1,i64} {i1 true,i64 0}
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret {i1,i64} zeroinitializer
}
; Rooted callers remain registered UBE threads for the entire acquired/waiting interval.
define {i1,i64} @ube.monitor.tryenter(ptr %ctx, i64 %identity) {
entry:
  %record = call ptr @ube.object.find(ptr %ctx, i64 %identity)
  %present = icmp ne ptr %record, null
  br i1 %present, label %inspect, label %failed
inspect:
  %data.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %fields = load ptr, ptr %data.ptr, align 8
  %owner.ptr = getelementptr i8, ptr %fields, i64 -16
  %depth.ptr = getelementptr i8, ptr %fields, i64 -8
  %owner = load atomic ptr, ptr %owner.ptr acquire, align 8
  %mine = icmp eq ptr %owner, %ctx
  br i1 %mine, label %reenter, label %acquire
reenter:
  %depth = load i64, ptr %depth.ptr, align 8
  %positive = icmp ugt i64 %depth, 0
  %room = icmp ult i64 %depth, 9223372036854775807
  %valid = and i1 %positive, %room
  br i1 %valid, label %increment, label %overflow
increment:
  %next = add i64 %depth, 1
  store i64 %next, ptr %depth.ptr, align 8
  br label %acquired
acquire:
  %pair = cmpxchg ptr %owner.ptr, ptr null, ptr %ctx acquire monotonic
  %won = extractvalue {ptr,i1} %pair, 1
  br i1 %won, label %initialize, label %busy
initialize:
  store i64 1, ptr %depth.ptr, align 8
  br label %acquired
acquired:
  ret {i1,i64} {i1 true,i64 1}
busy:
  ret {i1,i64} {i1 true,i64 0}
overflow:
  store atomic i64 6, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret {i1,i64} zeroinitializer
}
; Valid compiler-owned release is allocation-free, cannot fail, and preserves Err.
define i1 @ube.monitor.leave(ptr %ctx, i64 %identity) {
entry:
  %record = call ptr @ube.object.find(ptr %ctx, i64 %identity)
  %present = icmp ne ptr %record, null
  br i1 %present, label %inspect, label %failed
inspect:
  %data.ptr = getelementptr %ube.managed.record, ptr %record, i32 0, i32 9
  %fields = load ptr, ptr %data.ptr, align 8
  %owner.ptr = getelementptr i8, ptr %fields, i64 -16
  %depth.ptr = getelementptr i8, ptr %fields, i64 -8
  %owner = load atomic ptr, ptr %owner.ptr acquire, align 8
  %mine = icmp eq ptr %owner, %ctx
  br i1 %mine, label %read.depth, label %bad
read.depth:
  %depth = load i64, ptr %depth.ptr, align 8
  %valid = icmp ugt i64 %depth, 0
  br i1 %valid, label %decrement, label %bad
decrement:
  %next = sub i64 %depth, 1
  store i64 %next, ptr %depth.ptr, align 8
  %last = icmp eq i64 %next, 0
  br i1 %last, label %release, label %done
release:
  store atomic ptr null, ptr %owner.ptr release, align 8
  br label %done
done:
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
; Scheduling backoff only: correctness depends on atomics and roots, never the sleep duration.
define i1 @ube.monitor.yield(ptr %ctx) {
entry:
  call void @ube.managed.safe(ptr %ctx)
  call void @Sleep(i32 1)
  call void @ube.managed.enter(ptr %ctx)
  ret i1 true
}
; Structured cleanup retains both slots on an invalid acquired-state release.
define i1 @ube.monitor.retire(ptr %ctx, ptr %identity.slot, ptr %acquired.slot) {
entry:
  %identity.valid = icmp ne ptr %identity.slot, null
  %acquired.valid = icmp ne ptr %acquired.slot, null
  %valid = and i1 %identity.valid, %acquired.valid
  br i1 %valid, label %inspect, label %bad
inspect:
  %acquired = load atomic i64, ptr %acquired.slot acquire, align 8
  %empty = icmp eq i64 %acquired, 0
  br i1 %empty, label %clear, label %owned
owned:
  %held = icmp eq i64 %acquired, 1
  br i1 %held, label %release, label %bad
release:
  %identity = load atomic i64, ptr %identity.slot acquire, align 8
  %released = call i1 @ube.monitor.leave(ptr %ctx, i64 %identity)
  br i1 %released, label %clear, label %failed
clear:
  store atomic i64 0, ptr %acquired.slot release, align 8
  call void @ube.managed.store(ptr %ctx, ptr %identity.slot, i64 0)
  ret i1 true
bad:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %failed
failed:
  ret i1 false
}
