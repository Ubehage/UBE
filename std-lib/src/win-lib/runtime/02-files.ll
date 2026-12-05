@ube.resource.next = internal global i64 1, align 8
declare dllimport ptr @CreateFileW(ptr, i32, i32, ptr, i32, i32, ptr)
declare dllimport i32 @GetFileType(ptr)
declare dllimport i32 @GetFileSizeEx(ptr, ptr)
declare dllimport i32 @ReadFile(ptr, ptr, i32, ptr, ptr)
declare dllimport i32 @WriteFile(ptr, ptr, i32, ptr, ptr)
declare dllimport i32 @CloseHandle(ptr)
declare dllimport i32 @FlushFileBuffers(ptr)
declare dllimport i32 @MultiByteToWideChar(i32, i32, ptr, i32, ptr, i32)
define ptr @ube.target.file.open(ptr %path, i1 %write) {
entry:
  %access = select i1 %write, i32 1073741952, i32 -2147483648
  %creation = select i1 %write, i32 1, i32 3
  %sharing = select i1 %write, i32 0, i32 7
  %handle = call ptr @CreateFileW(ptr %path, i32 %access, i32 %sharing, ptr null, i32 %creation, i32 128, ptr null)
  %answer = call ptr @ube.target.file.outcome(ptr %handle)
  ret ptr %answer
}
define ptr @ube.target.file.rewrite(ptr %path, i1 %keep, i1 %readable) {
entry:
  %creation = select i1 %keep, i32 4, i32 2
  %access = select i1 %readable, i32 -1073741824, i32 1073741952
  %sharing = select i1 %readable, i32 3, i32 0
  %handle = call ptr @CreateFileW(ptr %path, i32 %access, i32 %sharing, ptr null, i32 %creation, i32 128, ptr null)
  %answer = call ptr @ube.target.file.outcome(ptr %handle)
  ret ptr %answer
}
define internal ptr @ube.target.file.outcome(ptr %handle) {
entry:
  %failed = icmp eq ptr %handle, inttoptr (i64 -1 to ptr)
  br i1 %failed, label %why, label %done
why:
  %error = call i32 @GetLastError()
  %shared = icmp eq i32 %error, 32
  %answer = select i1 %shared, ptr inttoptr (i64 -2 to ptr), ptr %handle
  ret ptr %answer
done:
  ret ptr %handle
}
define i32 @ube.target.file.type(ptr %handle) {
entry:
  %kind = call i32 @GetFileType(ptr %handle)
  ret i32 %kind
}
define i1 @ube.target.file.size(ptr %handle, ptr %size) {
entry:
  %status = call i32 @GetFileSizeEx(ptr %handle, ptr %size)
  %ok = icmp ne i32 %status, 0
  ret i1 %ok
}
define i1 @ube.target.file.read(ptr %handle, ptr %bytes, i32 %count, ptr %progress) {
entry:
  %status = call i32 @ReadFile(ptr %handle, ptr %bytes, i32 %count, ptr %progress, ptr null)
  %ok = icmp ne i32 %status, 0
  ret i1 %ok
}
define i1 @ube.target.file.write(ptr %handle, ptr %bytes, i32 %count, ptr %progress) {
entry:
  %status = call i32 @WriteFile(ptr %handle, ptr %bytes, i32 %count, ptr %progress, ptr null)
  %ok = icmp ne i32 %status, 0
  ret i1 %ok
}
define i1 @ube.target.file.close(ptr %handle) {
entry:
  %status = call i32 @CloseHandle(ptr %handle)
  %ok = icmp ne i32 %status, 0
  ret i1 %ok
}
define i1 @ube.target.file.flush(ptr %handle) {
entry:
  %status = call i32 @FlushFileBuffers(ptr %handle)
  %ok = icmp ne i32 %status, 0
  ret i1 %ok
}
define i32 @ube.target.file.utf8(ptr %bytes, i32 %count, ptr %wide, i32 %capacity) {
entry:
  %length = call i32 @MultiByteToWideChar(i32 65001, i32 8, ptr %bytes, i32 %count, ptr %wide, i32 %capacity)
  ret i32 %length
}
define internal i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 %code, i64 %number) {
entry:
  %err = getelementptr %ube.thread, ptr %ctx, i32 0, i32 0
  store atomic i64 %number, ptr %err monotonic, align 8
  store atomic i64 %code, ptr %failure monotonic, align 8
  ret i1 false
}
define internal i1 @ube.file.aliasfail(ptr %ctx) {
entry:
  %err = getelementptr %ube.thread, ptr %ctx, i32 0, i32 0
  store atomic i64 5, ptr %err monotonic, align 8
  ret i1 false
}
define internal i64 @ube.resource.token() {
entry:
  br label %attempt
attempt:
  %old = load atomic i64, ptr @ube.resource.next acquire, align 8
  %exhausted = icmp ugt i64 %old, 2147483647
  br i1 %exhausted, label %failed, label %advance
advance:
  %next = add i64 %old, 1
  %pair = cmpxchg ptr @ube.resource.next, i64 %old, i64 %next acq_rel acquire
  %won = extractvalue { i64, i1 } %pair, 1
  br i1 %won, label %done, label %attempt
done:
  ret i64 %old
failed:
  ret i64 0
}
define internal void @ube.resource.release(ptr %ctx) {
entry:
  %first = call ptr @ube.resource.more(ptr %ctx)
  %head = load atomic ptr, ptr %first acquire, align 8
  store atomic ptr null, ptr %first release, align 8
  br label %scan
scan:
  %chunk = phi ptr [ %head, %entry ], [ %next, %drop ]
  %none = icmp eq ptr %chunk, null
  br i1 %none, label %done, label %drop
drop:
  %next = load atomic ptr, ptr %chunk acquire, align 8
  %released = call i1 @ube.target.release(ptr %chunk)
  br label %scan
done:
  ret void
}
define internal i1 @ube.resource.grow(ptr %ctx) {
entry:
  %chunk = call ptr @ube.target.allocate(i64 2568)
  %none = icmp eq ptr %chunk, null
  br i1 %none, label %failed, label %first
first:
  %head = call ptr @ube.resource.more(ptr %ctx)
  br label %walk
walk:
  %link = phi ptr [ %head, %first ], [ %seen, %walk ]
  %pair = cmpxchg ptr %link, ptr null, ptr %chunk acq_rel acquire
  %seen = extractvalue { ptr, i1 } %pair, 0
  %won = extractvalue { ptr, i1 } %pair, 1
  br i1 %won, label %done, label %walk
done:
  ret i1 true
failed:
  ret i1 false
}
define internal ptr @ube.resource.reserve(ptr %ctx) {
entry:
  br label %scan
scan:
  %index = phi i64 [ 0, %entry ], [ %next, %advance ], [ %index, %grow ]
  %slot = call ptr @ube.resource.slot(ptr %ctx, i64 %index)
  %absent = icmp eq ptr %slot, null
  br i1 %absent, label %grow, label %look
grow:
  %grown = call i1 @ube.resource.grow(ptr %ctx)
  br i1 %grown, label %scan, label %failed
look:
  %token = load atomic i64, ptr %slot acquire, align 8
  %empty = icmp eq i64 %token, 0
  br i1 %empty, label %claim, label %advance
claim:
  %busy = getelementptr %ube.resource, ptr %slot, i32 0, i32 4
  %pair = cmpxchg ptr %busy, i64 0, i64 1 acq_rel acquire
  %won = extractvalue { i64, i1 } %pair, 1
  br i1 %won, label %check, label %advance
check:
  %again = load atomic i64, ptr %slot acquire, align 8
  %still.empty = icmp eq i64 %again, 0
  br i1 %still.empty, label %done, label %unlock
unlock:
  store atomic i64 0, ptr %busy release, align 8
  br label %advance
advance:
  %next = add i64 %index, 1
  br label %scan
done:
  ret ptr %slot
failed:
  ret ptr null
}
define internal void @ube.resource.unlock(ptr %slot) {
entry:
  %busy = getelementptr %ube.resource, ptr %slot, i32 0, i32 4
  store atomic i64 0, ptr %busy release, align 8
  ret void
}
define internal i1 @ube.resource.empty(ptr %ctx) {
entry:
  br label %scan
scan:
  %index = phi i64 [ 0, %entry ], [ %next, %advance ]
  %slot = call ptr @ube.resource.slot(ptr %ctx, i64 %index)
  %absent = icmp eq ptr %slot, null
  br i1 %absent, label %done, label %look
look:
  %token = load atomic i64, ptr %slot acquire, align 8
  %busy.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 4
  %busy = load atomic i64, ptr %busy.ptr acquire, align 8
  %occupied = or i64 %token, %busy
  %live = icmp ne i64 %occupied, 0
  br i1 %live, label %failed, label %advance
advance:
  %next = add i64 %index, 1
  br label %scan
done:
  ret i1 true
failed:
  ret i1 false
}
define internal ptr @ube.resource.acquire(ptr %ctx, i64 %wanted, ptr %failure) {
entry:
  %positive = icmp sgt i64 %wanted, 0
  br i1 %positive, label %scan, label %stale
scan:
  %index = phi i64 [ 0, %entry ], [ %next, %advance ]
  %slot = call ptr @ube.resource.slot(ptr %ctx, i64 %index)
  %absent = icmp eq ptr %slot, null
  br i1 %absent, label %stale, label %look
look:
  %token = load atomic i64, ptr %slot acquire, align 8
  %matches = icmp eq i64 %token, %wanted
  br i1 %matches, label %claim, label %advance
claim:
  %busy.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 4
  %pair = cmpxchg ptr %busy.ptr, i64 0, i64 1 acq_rel acquire
  %won = extractvalue { i64, i1 } %pair, 1
  br i1 %won, label %check, label %busy
check:
  %again = load atomic i64, ptr %slot acquire, align 8
  %same = icmp eq i64 %again, %wanted
  br i1 %same, label %done, label %unlock
unlock:
  call void @ube.resource.unlock(ptr %slot)
  br label %stale
advance:
  %next = add i64 %index, 1
  br label %scan
done:
  ret ptr %slot
busy:
  %busy.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 13, i64 5)
  ret ptr null
stale:
  %stale.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 9, i64 5)
  ret ptr null
}
define internal void @ube.resource.forget(ptr %ctx, ptr %slot) {
entry:
  %block.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 2
  %block = load ptr, ptr %block.ptr
  store ptr null, ptr %block.ptr
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  store ptr null, ptr %handle.ptr
  store atomic i64 0, ptr %slot release, align 8
  call void @ube.block.drop(ptr %ctx, ptr %block)
  call void @ube.resource.unlock(ptr %slot)
  %collected = call i1 @ube.memory.collect(ptr %ctx)
  ret void
}
define internal i1 @ube.file.overlaps(ptr %array, ptr %output) {
entry:
  %address = ptrtoint ptr %output to i64
  %descriptor = ptrtoint ptr %array to i64
  %desc.after = sub i64 %address, %descriptor
  %desc.before = sub i64 %descriptor, %address
  %desc.inside = icmp ult i64 %desc.after, 32
  %desc.cross = icmp ult i64 %desc.before, 8
  %desc.overlap = or i1 %desc.inside, %desc.cross
  %lower = load atomic i64, ptr %array monotonic, align 8
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %upper = load atomic i64, ptr %upper.ptr monotonic, align 8
  %distance = sub i64 %upper, %lower
  %length = add i64 %distance, 1
  %bytes = mul i64 %length, 8
  %nonempty = icmp ne i64 %length, 0
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %data = load ptr, ptr %data.ptr
  %payload = ptrtoint ptr %data to i64
  %data.after = sub i64 %address, %payload
  %data.before = sub i64 %payload, %address
  %data.inside = icmp ult i64 %data.after, %bytes
  %data.cross = icmp ult i64 %data.before, 8
  %data.overlap = or i1 %data.inside, %data.cross
  %occupied = and i1 %nonempty, %data.overlap
  %overlap = or i1 %desc.overlap, %occupied
  ret i1 %overlap
}
define internal i1 @ube.file.open.pinned(ptr %ctx, ptr %path, i64 %maximum, ptr %token.out, ptr %length.out, ptr %failure, i1 %write) {
entry:
  %mode = select i1 %write, i64 2, i64 1
  %result = call i1 @ube.file.open.mode(ptr %ctx, ptr %path, i64 %maximum, ptr %token.out, ptr %length.out, ptr %failure, i64 %mode)
  ret i1 %result
}
define internal i1 @ube.file.open(ptr %ctx, ptr %path, i64 %maximum, ptr %token.out, ptr %length.out, ptr %failure, i1 %write) {
entry:
  %descriptor.path = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %path, ptr %token.out)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %path, ptr %length.out)
  %alias.2 = call i1 @ube.array.descriptor.overlaps(ptr %path, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  %aliases.2 = or i1 %aliases.1, %alias.2
  br i1 %aliases.2, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.path = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %path)
  store { i64, i64, ptr, ptr } %snapshot.path, ptr %descriptor.path
  %pin.path = extractvalue { i64, i64, ptr, ptr } %snapshot.path, 3
  %accepted = call i1 @ube.file.open.pinned(ptr %ctx, ptr %descriptor.path, i64 %maximum, ptr %token.out, ptr %length.out, ptr %failure, i1 %write)
  call void @ube.block.drop(ptr %ctx, ptr %pin.path)
  ret i1 %accepted
}
define internal i1 @ube.file.open.mode(ptr %ctx, ptr %path, i64 %maximum, ptr %token.out, ptr %length.out, ptr %failure, i64 %mode) {
entry:
  %create = icmp eq i64 %mode, 2
  %replace = icmp eq i64 %mode, 4
  %keep.only = icmp eq i64 %mode, 5
  %update = icmp eq i64 %mode, 6
  %keep = or i1 %keep.only, %update
  %rewrite = or i1 %replace, %keep
  %write = or i1 %create, %rewrite
  %directory = icmp eq i64 %mode, 3
  %size.out = alloca i64, align 8
  %alias.a = icmp eq ptr %token.out, %length.out
  %alias.b = icmp eq ptr %token.out, %failure
  %alias.c = icmp eq ptr %length.out, %failure
  %null.a = icmp eq ptr %token.out, null
  %null.b = icmp eq ptr %length.out, null
  %null.c = icmp eq ptr %failure, null
  %alias.ab = or i1 %alias.a, %alias.b
  %alias.abc = or i1 %alias.ab, %alias.c
  %null.ab = or i1 %null.a, %null.b
  %null.abc = or i1 %null.ab, %null.c
  %overlap.token = call i1 @ube.file.overlaps(ptr %path, ptr %token.out)
  %overlap.length = call i1 @ube.file.overlaps(ptr %path, ptr %length.out)
  %overlap.failure = call i1 @ube.file.overlaps(ptr %path, ptr %failure)
  %overlap.ab = or i1 %overlap.token, %overlap.length
  %overlap = or i1 %overlap.ab, %overlap.failure
  %scalar.alias = or i1 %alias.abc, %null.abc
  %alias = or i1 %scalar.alias, %overlap
  br i1 %alias, label %alias.fail, label %outputs
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
outputs:
  store atomic i64 0, ptr %length.out monotonic, align 8
  store atomic i64 0, ptr %failure monotonic, align 8
  %old.token = load atomic i64, ptr %token.out monotonic, align 8
  %owned = icmp ne i64 %old.token, 0
  %negative = icmp slt i64 %maximum, 0
  %bad.request = or i1 %owned, %negative
  br i1 %bad.request, label %request.fail, label %path.size
request.fail:
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
path.size:
  %lower = load atomic i64, ptr %path monotonic, align 8
  %upper.ptr = getelementptr i64, ptr %path, i64 1
  %upper = load atomic i64, ptr %upper.ptr monotonic, align 8
  %distance = sub i64 %upper, %lower
  %length = add i64 %distance, 1
  %empty = icmp sle i64 %length, 0
  %long = icmp sgt i64 %length, 4096
  %bad.path = or i1 %empty, %long
  br i1 %bad.path, label %path.fail, label %path.data
path.data:
  %data.ptr = getelementptr i64, ptr %path, i64 2
  %data = load ptr, ptr %data.ptr
  br label %scan
scan:
  %index = phi i64 [ 0, %path.data ], [ %next, %advance ]
  %cell = getelementptr i64, ptr %data, i64 %index
  %byte = load atomic i64, ptr %cell monotonic, align 8
  %zero = icmp eq i64 %byte, 0
  br i1 %zero, label %path.fail, label %advance
advance:
  %next = add i64 %index, 1
  %more = icmp ult i64 %next, %length
  br i1 %more, label %scan, label %reserve
path.fail:
  %path.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 2, i64 5)
  ret i1 false
reserve:
  %slot = call ptr @ube.resource.reserve(ptr %ctx)
  %no.slot = icmp eq ptr %slot, null
  br i1 %no.slot, label %allocation.fail, label %identity
identity:
  %token = call i64 @ube.resource.token()
  %exhausted = icmp eq i64 %token, 0
  br i1 %exhausted, label %unreserve, label %allocate
allocate:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 8192, i64 1)
  %no.memory = icmp eq ptr %block, null
  br i1 %no.memory, label %unreserve, label %pack.start
unreserve:
  call void @ube.resource.unlock(ptr %slot)
  br label %allocation.fail
allocation.fail:
  %allocation.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 8, i64 7)
  ret i1 false
pack.start:
  %block.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 2
  store ptr %block, ptr %block.ptr
  %packed = getelementptr %ube.block, ptr %block, i64 1
  %wide = getelementptr i8, ptr %packed, i64 4096
  br label %pack
pack:
  %pack.index = phi i64 [ 0, %pack.start ], [ %pack.next, %pack ]
  %pack.source = getelementptr i64, ptr %data, i64 %pack.index
  %pack.value = load atomic i64, ptr %pack.source monotonic, align 8
  %pack.byte = trunc i64 %pack.value to i8
  %pack.target = getelementptr i8, ptr %packed, i64 %pack.index
  store volatile i8 %pack.byte, ptr %pack.target
  %pack.next = add i64 %pack.index, 1
  %pack.more = icmp ult i64 %pack.next, %length
  br i1 %pack.more, label %pack, label %convert
convert:
  %length32 = trunc i64 %length to i32
  call void @ube.managed.safe(ptr %ctx)
  %wide.length = call i32 @ube.target.file.utf8(ptr %packed, i32 %length32, ptr %wide, i32 4096)
  call void @ube.managed.enter(ptr %ctx)
  %wide.bad = icmp sle i32 %wide.length, 0
  %wide.large = icmp sgt i32 %wide.length, 4096
  %wide.invalid = or i1 %wide.bad, %wide.large
  br i1 %wide.invalid, label %conversion.fail, label %open
conversion.fail:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  br label %path.fail
open:
  %terminator = getelementptr i16, ptr %wide, i32 %wide.length
  store i16 0, ptr %terminator
  br i1 %directory, label %open.directory, label %open.file
open.directory:
  call void @ube.managed.safe(ptr %ctx)
  %directory.handle = call ptr @ube.target.directory.open(ptr %wide)
  call void @ube.managed.enter(ptr %ctx)
  br label %opened
open.file:
  br i1 %rewrite, label %open.rewrite, label %open.plain
open.rewrite:
  call void @ube.managed.safe(ptr %ctx)
  %rewrite.handle = call ptr @ube.target.file.rewrite(ptr %wide, i1 %keep, i1 %update)
  call void @ube.managed.enter(ptr %ctx)
  br label %opened
open.plain:
  call void @ube.managed.safe(ptr %ctx)
  %file.handle = call ptr @ube.target.file.open(ptr %wide, i1 %create)
  call void @ube.managed.enter(ptr %ctx)
  br label %opened
opened:
  %handle = phi ptr [ %directory.handle, %open.directory ], [ %file.handle, %open.plain ], [ %rewrite.handle, %open.rewrite ]
  %in.use = icmp eq ptr %handle, inttoptr (i64 -2 to ptr)
  br i1 %in.use, label %in.use.fail, label %opened.check
in.use.fail:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  %in.use.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 20, i64 70)
  ret i1 false
opened.check:
  %invalid.handle = icmp eq ptr %handle, inttoptr (i64 -1 to ptr)
  %null.handle = icmp eq ptr %handle, null
  %bad.handle = or i1 %invalid.handle, %null.handle
  br i1 %bad.handle, label %open.fail, label %admit
open.fail:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  %open.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 3, i64 57)
  ret i1 false
admit:
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  store ptr %handle, ptr %handle.ptr
  %mode.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 3
  %kind.written = select i1 %rewrite, i64 2, i64 %mode
  %kind.stored = select i1 %update, i64 6, i64 %kind.written
  store atomic i64 %kind.stored, ptr %mode.ptr monotonic, align 8
  call void @ube.managed.safe(ptr %ctx)
  %kind = call i32 @ube.target.file.type(ptr %handle)
  call void @ube.managed.enter(ptr %ctx)
  %regular = icmp eq i32 %kind, 1
  br i1 %regular, label %mode.check, label %query.fail
mode.check:
  br i1 %directory, label %directory.check, label %file.check
directory.check:
  call void @ube.managed.safe(ptr %ctx)
  %is.directory = call i1 @ube.target.directory.check(ptr %handle)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %is.directory, label %success.create, label %query.fail
file.check:
  br i1 %write, label %success.create, label %query
query:
  store atomic i64 0, ptr %size.out monotonic, align 8
  call void @ube.managed.safe(ptr %ctx)
  %queried = call i1 @ube.target.file.size(ptr %handle, ptr %size.out)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %queried, label %size.check, label %query.fail
size.check:
  %size = load atomic i64, ptr %size.out monotonic, align 8
  %size.negative = icmp slt i64 %size, 0
  br i1 %size.negative, label %query.fail, label %size.limit
size.limit:
  %too.large = icmp sgt i64 %size, %maximum
  br i1 %too.large, label %limit.fail, label %success.read
query.fail:
  br label %reject
limit.fail:
  br label %reject
reject:
  %failure.code = phi i64 [ 3, %query.fail ], [ 4, %limit.fail ]
  %error.number = phi i64 [ 57, %query.fail ], [ 6, %limit.fail ]
  call void @ube.managed.safe(ptr %ctx)
  %closed = call i1 @ube.target.file.close(ptr %handle)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %closed, label %rejected, label %retained
rejected:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  %reject.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 %failure.code, i64 %error.number)
  ret i1 false
retained:
  store atomic i64 %token, ptr %slot release, align 8
  store atomic i64 %token, ptr %token.out monotonic, align 8
  call void @ube.resource.unlock(ptr %slot)
  %close.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 7, i64 57)
  ret i1 false
success.create:
  br label %success
success.read:
  br label %success
success:
  %result.length = phi i64 [ 0, %success.create ], [ %size, %success.read ]
  store atomic i64 %token, ptr %slot release, align 8
  store atomic i64 %token, ptr %token.out monotonic, align 8
  store atomic i64 %result.length, ptr %length.out monotonic, align 8
  call void @ube.resource.unlock(ptr %slot)
  ret i1 true
}
define internal i1 @ube.file.transfer.pinned(ptr %ctx, i64 %token, ptr %array, i64 %start, i64 %count, ptr %progress, ptr %failure, i1 %write) {
entry:
  %native.progress = alloca i32, align 4
  %alias = icmp eq ptr %progress, %failure
  %null.progress = icmp eq ptr %progress, null
  %null.failure = icmp eq ptr %failure, null
  %null.output = or i1 %null.progress, %null.failure
  %overlap.progress = call i1 @ube.file.overlaps(ptr %array, ptr %progress)
  %overlap.failure = call i1 @ube.file.overlaps(ptr %array, ptr %failure)
  %overlap = or i1 %overlap.progress, %overlap.failure
  %bad.scalar = or i1 %alias, %null.output
  %bad.output = or i1 %bad.scalar, %overlap
  br i1 %bad.output, label %alias.fail, label %outputs
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
outputs:
  store atomic i64 0, ptr %progress monotonic, align 8
  store atomic i64 0, ptr %failure monotonic, align 8
  %lower = load atomic i64, ptr %array monotonic, align 8
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %upper = load atomic i64, ptr %upper.ptr monotonic, align 8
  %distance = sub i64 %upper, %lower
  %length = add i64 %distance, 1
  %start.negative = icmp slt i64 %start, 0
  %count.negative = icmp slt i64 %count, 0
  %count.large = icmp sgt i64 %count, 65536
  %start.past = icmp sgt i64 %start, %length
  %negative = or i1 %start.negative, %count.negative
  %past = or i1 %count.large, %start.past
  %invalid = or i1 %negative, %past
  br i1 %invalid, label %request.fail, label %range
range:
  %remaining = sub i64 %length, %start
  %past.end = icmp sgt i64 %count, %remaining
  br i1 %past.end, label %request.fail, label %lookup
request.fail:
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
lookup:
  %slot = call ptr @ube.resource.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %slot, null
  br i1 %missing, label %failed, label %mode
mode:
  %mode.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 3
  %actual.mode = load atomic i64, ptr %mode.ptr monotonic, align 8
  %wanted.mode = select i1 %write, i64 2, i64 1
  %same.mode = icmp eq i64 %actual.mode, %wanted.mode
  %both.mode = icmp eq i64 %actual.mode, 6
  %right.mode = or i1 %same.mode, %both.mode
  br i1 %right.mode, label %check.empty, label %mode.fail
mode.fail:
  call void @ube.resource.unlock(ptr %slot)
  %mode.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 9, i64 5)
  ret i1 false
check.empty:
  %empty = icmp eq i64 %count, 0
  br i1 %empty, label %empty.success, label %prepare
empty.success:
  call void @ube.resource.unlock(ptr %slot)
  ret i1 true
prepare:
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %data = load ptr, ptr %data.ptr
  %payload = getelementptr i64, ptr %data, i64 %start
  %owner.ptr = getelementptr i64, ptr %array, i64 3
  %owner = load ptr, ptr %owner.ptr
  call void @ube.block.retain(ptr %owner)
  %scratch.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 2
  %scratch.block = load ptr, ptr %scratch.ptr
  %scratch = getelementptr %ube.block, ptr %scratch.block, i64 1
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  %handle = load ptr, ptr %handle.ptr
  %count32 = trunc i64 %count to i32
  store i32 0, ptr %native.progress
  br i1 %write, label %pack, label %read
pack:
  %index = phi i64 [ 0, %prepare ], [ %next, %pack ]
  %source = getelementptr i64, ptr %payload, i64 %index
  %value = load atomic i64, ptr %source monotonic, align 8
  %byte = trunc i64 %value to i8
  %target = getelementptr i8, ptr %scratch, i64 %index
  store volatile i8 %byte, ptr %target
  %next = add i64 %index, 1
  %more = icmp ult i64 %next, %count
  br i1 %more, label %pack, label %native.write
native.write:
  call void @ube.managed.safe(ptr %ctx)
  %write.ok = call i1 @ube.target.file.write(ptr %handle, ptr %scratch, i32 %count32, ptr %native.progress)
  call void @ube.managed.enter(ptr %ctx)
  br label %observed
read:
  call void @ube.managed.safe(ptr %ctx)
  %read.ok = call i1 @ube.target.file.read(ptr %handle, ptr %scratch, i32 %count32, ptr %native.progress)
  call void @ube.managed.enter(ptr %ctx)
  br label %observed
observed:
  %ok = phi i1 [ %write.ok, %native.write ], [ %read.ok, %read ]
  %done32 = load i32, ptr %native.progress
  %done = zext i32 %done32 to i64
  %bad.progress = icmp ugt i64 %done, %count
  br i1 %bad.progress, label %io.fail, label %publish.mode
publish.mode:
  br i1 %write, label %write.progress, label %read.status
write.progress:
  store atomic i64 %done, ptr %progress monotonic, align 8
  br i1 %ok, label %success, label %io.fail
read.status:
  br i1 %ok, label %read.progress, label %io.fail
read.progress:
  %has.bytes = icmp ne i64 %done, 0
  br i1 %has.bytes, label %unpack, label %read.complete
unpack:
  %read.index = phi i64 [ 0, %read.progress ], [ %read.next, %unpack ]
  %read.source = getelementptr i8, ptr %scratch, i64 %read.index
  %read.byte = load i8, ptr %read.source
  %read.value = zext i8 %read.byte to i64
  %read.target = getelementptr i64, ptr %payload, i64 %read.index
  store atomic volatile i64 %read.value, ptr %read.target monotonic, align 8
  %read.next = add i64 %read.index, 1
  %read.more = icmp ult i64 %read.next, %done
  br i1 %read.more, label %unpack, label %read.complete
read.complete:
  store atomic i64 %done, ptr %progress monotonic, align 8
  br label %success
success:
  call void @ube.block.drop(ptr %ctx, ptr %owner)
  call void @ube.resource.unlock(ptr %slot)
  ret i1 true
io.fail:
  call void @ube.block.drop(ptr %ctx, ptr %owner)
  call void @ube.resource.unlock(ptr %slot)
  %code = select i1 %write, i64 15, i64 5
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 %code, i64 57)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.file.transfer(ptr %ctx, i64 %token, ptr %array, i64 %start, i64 %count, ptr %progress, ptr %failure, i1 %write) {
entry:
  %descriptor.array = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %array, ptr %progress)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %array, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  br i1 %aliases.1, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.array = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %array)
  store { i64, i64, ptr, ptr } %snapshot.array, ptr %descriptor.array
  %pin.array = extractvalue { i64, i64, ptr, ptr } %snapshot.array, 3
  %accepted = call i1 @ube.file.transfer.pinned(ptr %ctx, i64 %token, ptr %descriptor.array, i64 %start, i64 %count, ptr %progress, ptr %failure, i1 %write)
  call void @ube.block.drop(ptr %ctx, ptr %pin.array)
  ret i1 %accepted
}
define internal i1 @ube.file.close(ptr %ctx, ptr %token.out, ptr %failure) {
entry:
  %closed = call i1 @ube.resource.close.single(ptr %ctx, ptr %token.out, ptr %failure, i64 1, i64 3)
  ret i1 %closed
}
define internal i1 @ube.resource.close.single(ptr %ctx, ptr %token.out, ptr %failure, i64 %minimum.kind, i64 %maximum.kind) {
entry:
  %alias = icmp eq ptr %token.out, %failure
  %null.token = icmp eq ptr %token.out, null
  %null.failure = icmp eq ptr %failure, null
  %null.output = or i1 %null.token, %null.failure
  %bad.output = or i1 %alias, %null.output
  br i1 %bad.output, label %alias.fail, label %outputs
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
outputs:
  store atomic i64 0, ptr %failure monotonic, align 8
  %token = load atomic i64, ptr %token.out monotonic, align 8
  %empty = icmp eq i64 %token, 0
  br i1 %empty, label %success, label %lookup
lookup:
  %slot = call ptr @ube.resource.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %slot, null
  br i1 %missing, label %failed, label %kind
kind:
  %kind.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 3
  %kind.value = load atomic i64, ptr %kind.ptr monotonic, align 8
  %kind.low = icmp sge i64 %kind.value, %minimum.kind
  %kind.high = icmp sle i64 %kind.value, %maximum.kind
  %in.range = and i1 %kind.low, %kind.high
  %both.kind = icmp eq i64 %kind.value, 6
  %for.files = icmp eq i64 %minimum.kind, 1
  %both.file = and i1 %both.kind, %for.files
  %file.kind = or i1 %in.range, %both.file
  br i1 %file.kind, label %close, label %kind.fail
kind.fail:
  call void @ube.resource.unlock(ptr %slot)
  %kind.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 9, i64 5)
  ret i1 false
close:
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  %handle = load ptr, ptr %handle.ptr
  call void @ube.managed.safe(ptr %ctx)
  %closed = call i1 @ube.target.file.close(ptr %handle)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %closed, label %released, label %close.fail
released:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  store atomic i64 0, ptr %token.out monotonic, align 8
  br label %success
close.fail:
  call void @ube.resource.unlock(ptr %slot)
  %status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 7, i64 57)
  ret i1 false
success:
  ret i1 true
failed:
  ret i1 false
}
define internal i1 @ube.file.flush(ptr %ctx, i64 %token, ptr %failure) {
entry:
  %null.output = icmp eq ptr %failure, null
  br i1 %null.output, label %alias.fail, label %lookup
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
lookup:
  store atomic i64 0, ptr %failure monotonic, align 8
  %slot = call ptr @ube.resource.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %slot, null
  br i1 %missing, label %failed, label %mode
mode:
  %mode.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 3
  %actual.mode = load atomic i64, ptr %mode.ptr monotonic, align 8
  %write.mode = icmp eq i64 %actual.mode, 2
  %both.mode = icmp eq i64 %actual.mode, 6
  %writable = or i1 %write.mode, %both.mode
  br i1 %writable, label %flush, label %mode.fail
mode.fail:
  call void @ube.resource.unlock(ptr %slot)
  %mode.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 9, i64 5)
  ret i1 false
flush:
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  %handle = load ptr, ptr %handle.ptr
  call void @ube.managed.safe(ptr %ctx)
  %ok = call i1 @ube.target.file.flush(ptr %handle)
  call void @ube.managed.enter(ptr %ctx)
  call void @ube.resource.unlock(ptr %slot)
  br i1 %ok, label %success, label %flush.fail
flush.fail:
  %flush.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 16, i64 57)
  ret i1 false
success:
  ret i1 true
failed:
  ret i1 false
}
declare dllimport ptr @GetCommandLineW()
declare dllimport ptr @GetStdHandle(i32)
declare dllimport i32 @WideCharToMultiByte(i32, i32, ptr, i32, ptr, i32, ptr, ptr)
define ptr @ube.target.system.commandline() {
entry:
  %result = call ptr @GetCommandLineW()
  ret ptr %result
}
define ptr @ube.target.system.standard(i32 %which) {
entry:
  %result = call ptr @GetStdHandle(i32 %which)
  ret ptr %result
}
define i32 @ube.target.system.utf8(ptr %wide, i32 %units, ptr %bytes, i32 %capacity) {
entry:
  %result = call i32 @WideCharToMultiByte(i32 65001, i32 128, ptr %wide, i32 %units, ptr %bytes, i32 %capacity, ptr null, ptr null)
  ret i32 %result
}
define internal i1 @ube.system.outputs(ptr %ctx, ptr %array, ptr %count, ptr %failure) {
entry:
  %alias = icmp eq ptr %count, %failure
  %null.count = icmp eq ptr %count, null
  %null.failure = icmp eq ptr %failure, null
  %overlap.count = call i1 @ube.file.overlaps(ptr %array, ptr %count)
  %overlap.failure = call i1 @ube.file.overlaps(ptr %array, ptr %failure)
  %null = or i1 %null.count, %null.failure
  %overlap = or i1 %overlap.count, %overlap.failure
  %bad.scalar = or i1 %alias, %null
  %bad = or i1 %bad.scalar, %overlap
  br i1 %bad, label %failed, label %done
failed:
  %status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
done:
  store atomic i64 0, ptr %failure monotonic, align 8
  ret i1 true
}
define internal i1 @ube.system.commandline.pinned(ptr %ctx, ptr %array, ptr %count, ptr %failure) {
entry:
  %outputs = call i1 @ube.system.outputs(ptr %ctx, ptr %array, ptr %count, ptr %failure)
  br i1 %outputs, label %acquire, label %failed
acquire:
  call void @ube.managed.safe(ptr %ctx)
  %wide = call ptr @ube.target.system.commandline()
  call void @ube.managed.enter(ptr %ctx)
  %missing = icmp eq ptr %wide, null
  br i1 %missing, label %io.fail, label %scan
scan:
  %index = phi i64 [ 0, %acquire ], [ %next, %advance ]
  %unit.ptr = getelementptr i16, ptr %wide, i64 %index
  %unit = load i16, ptr %unit.ptr
  %end = icmp eq i16 %unit, 0
  br i1 %end, label %length, label %advance
advance:
  %next = add i64 %index, 1
  %bounded = icmp ult i64 %next, 32767
  br i1 %bounded, label %scan, label %request.fail
length:
  %empty = icmp eq i64 %index, 0
  br i1 %empty, label %empty.success, label %measure
empty.success:
  store atomic i64 0, ptr %count monotonic, align 8
  ret i1 true
measure:
  %units = trunc i64 %index to i32
  call void @ube.managed.safe(ptr %ctx)
  %size32 = call i32 @ube.target.system.utf8(ptr %wide, i32 %units, ptr null, i32 0)
  call void @ube.managed.enter(ptr %ctx)
  %size = sext i32 %size32 to i64
  %lower = load atomic i64, ptr %array monotonic, align 8
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %upper = load atomic i64, ptr %upper.ptr monotonic, align 8
  %distance = sub i64 %upper, %lower
  %capacity = add i64 %distance, 1
  %invalid = icmp sle i64 %size, 0
  %large = icmp sgt i64 %size, 131072
  %short = icmp sgt i64 %size, %capacity
  %bad.bound = or i1 %large, %short
  %bad = or i1 %invalid, %bad.bound
  br i1 %bad, label %request.fail, label %allocate
allocate:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 16384, i64 1)
  %no.memory = icmp eq ptr %block, null
  br i1 %no.memory, label %memory.fail, label %convert
convert:
  %scratch = getelementptr %ube.block, ptr %block, i64 1
  call void @ube.managed.safe(ptr %ctx)
  %converted = call i32 @ube.target.system.utf8(ptr %wide, i32 %units, ptr %scratch, i32 131072)
  call void @ube.managed.enter(ptr %ctx)
  %complete = icmp eq i32 %converted, %size32
  br i1 %complete, label %prepare, label %conversion.fail
prepare:
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %data = load ptr, ptr %data.ptr
  br label %copy
copy:
  %position = phi i64 [ 0, %prepare ], [ %after, %copy ]
  %source = getelementptr i8, ptr %scratch, i64 %position
  %byte = load i8, ptr %source
  %value = zext i8 %byte to i64
  %destination = getelementptr i64, ptr %data, i64 %position
  store atomic volatile i64 %value, ptr %destination monotonic, align 8
  %after = add i64 %position, 1
  %more = icmp ult i64 %after, %size
  br i1 %more, label %copy, label %success
success:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  store atomic i64 %size, ptr %count monotonic, align 8
  ret i1 true
conversion.fail:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  br label %io.fail
request.fail:
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
memory.fail:
  %memory.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 3, i64 7)
  ret i1 false
io.fail:
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.system.commandline(ptr %ctx, ptr %array, ptr %count, ptr %failure) {
entry:
  %descriptor.array = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %array, ptr %count)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %array, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  br i1 %aliases.1, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.array = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %array)
  store { i64, i64, ptr, ptr } %snapshot.array, ptr %descriptor.array
  %pin.array = extractvalue { i64, i64, ptr, ptr } %snapshot.array, 3
  %accepted = call i1 @ube.system.commandline.pinned(ptr %ctx, ptr %descriptor.array, ptr %count, ptr %failure)
  call void @ube.block.drop(ptr %ctx, ptr %pin.array)
  ret i1 %accepted
}
define internal i1 @ube.system.write.pinned(ptr %ctx, i64 %stream, ptr %array, i64 %start, i64 %count, ptr %written, ptr %failure) {
entry:
  %progress = alloca i32, align 4
  %outputs = call i1 @ube.system.outputs(ptr %ctx, ptr %array, ptr %written, ptr %failure)
  br i1 %outputs, label %validate, label %failed
validate:
  store atomic i64 0, ptr %written monotonic, align 8
  %stdout = icmp eq i64 %stream, 1
  %stderr = icmp eq i64 %stream, 2
  %stream.ok = or i1 %stdout, %stderr
  %lower = load atomic i64, ptr %array monotonic, align 8
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %upper = load atomic i64, ptr %upper.ptr monotonic, align 8
  %distance = sub i64 %upper, %lower
  %length = add i64 %distance, 1
  %start.bad = icmp ult i64 %length, %start
  %count.bad = icmp ugt i64 %count, 65536
  %bad.range = or i1 %start.bad, %count.bad
  %range.ok = xor i1 %bad.range, true
  %request.ok = and i1 %stream.ok, %range.ok
  br i1 %request.ok, label %range, label %request.fail
range:
  %remaining = sub i64 %length, %start
  %past.end = icmp ugt i64 %count, %remaining
  br i1 %past.end, label %request.fail, label %handle
handle:
  %which = select i1 %stdout, i32 -11, i32 -12
  call void @ube.managed.safe(ptr %ctx)
  %native.handle = call ptr @ube.target.system.standard(i32 %which)
  call void @ube.managed.enter(ptr %ctx)
  %null = icmp eq ptr %native.handle, null
  %invalid = icmp eq ptr %native.handle, inttoptr (i64 -1 to ptr)
  %bad.handle = or i1 %null, %invalid
  br i1 %bad.handle, label %io.fail, label %empty.check
empty.check:
  %empty = icmp eq i64 %count, 0
  br i1 %empty, label %empty.success, label %allocate
empty.success:
  ret i1 true
allocate:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 8192, i64 1)
  %no.memory = icmp eq ptr %block, null
  br i1 %no.memory, label %memory.fail, label %prepare
prepare:
  %scratch = getelementptr %ube.block, ptr %block, i64 1
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %data = load ptr, ptr %data.ptr
  %source.base = getelementptr i64, ptr %data, i64 %start
  br label %pack
pack:
  %index = phi i64 [ 0, %prepare ], [ %next, %pack ]
  %source = getelementptr i64, ptr %source.base, i64 %index
  %value = load atomic i64, ptr %source monotonic, align 8
  %byte = trunc i64 %value to i8
  %destination = getelementptr i8, ptr %scratch, i64 %index
  store volatile i8 %byte, ptr %destination
  %next = add i64 %index, 1
  %more = icmp ult i64 %next, %count
  br i1 %more, label %pack, label %write
write:
  store i32 0, ptr %progress
  %count32 = trunc i64 %count to i32
  call void @ube.managed.safe(ptr %ctx)
  %accepted = call i1 @ube.target.file.write(ptr %native.handle, ptr %scratch, i32 %count32, ptr %progress)
  call void @ube.managed.enter(ptr %ctx)
  %done32 = load i32, ptr %progress
  %done = zext i32 %done32 to i64
  call void @ube.block.drop(ptr %ctx, ptr %block)
  %bad.progress = icmp ugt i64 %done, %count
  br i1 %bad.progress, label %io.fail, label %publish
publish:
  store atomic i64 %done, ptr %written monotonic, align 8
  br i1 %accepted, label %success, label %io.fail
success:
  ret i1 true
request.fail:
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
memory.fail:
  %memory.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 3, i64 7)
  ret i1 false
io.fail:
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 15, i64 57)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.system.write(ptr %ctx, i64 %stream, ptr %array, i64 %start, i64 %count, ptr %written, ptr %failure) {
entry:
  %descriptor.array = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %array, ptr %written)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %array, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  br i1 %aliases.1, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.array = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %array)
  store { i64, i64, ptr, ptr } %snapshot.array, ptr %descriptor.array
  %pin.array = extractvalue { i64, i64, ptr, ptr } %snapshot.array, 3
  %accepted = call i1 @ube.system.write.pinned(ptr %ctx, i64 %stream, ptr %descriptor.array, i64 %start, i64 %count, ptr %written, ptr %failure)
  call void @ube.block.drop(ptr %ctx, ptr %pin.array)
  ret i1 %accepted
}
declare dllimport i32 @GetFullPathNameW(ptr, i32, ptr, ptr)
declare dllimport i32 @GetFinalPathNameByHandleW(ptr, ptr, i32, i32)
declare dllimport i32 @CompareStringOrdinal(ptr, i32, ptr, i32, i32)
define i32 @ube.target.path.full(ptr %input, ptr %output, i32 %capacity) {
entry:
  %result = call i32 @GetFullPathNameW(ptr %input, i32 %capacity, ptr %output, ptr null)
  ret i32 %result
}
define i32 @ube.target.path.final(ptr %handle, ptr %output, i32 %capacity) {
entry:
  %result = call i32 @GetFinalPathNameByHandleW(ptr %handle, ptr %output, i32 %capacity, i32 0)
  ret i32 %result
}
define i32 @ube.target.path.compare(ptr %first, i32 %first.length, ptr %second, i32 %second.length) {
entry:
  %result = call i32 @CompareStringOrdinal(ptr %first, i32 %first.length, ptr %second, i32 %second.length, i32 1)
  ret i32 %result
}
define internal i1 @ube.path.outputs(ptr %ctx, ptr %first, ptr %second, ptr %value, ptr %failure) {
entry:
  %alias = icmp eq ptr %value, %failure
  %null.value = icmp eq ptr %value, null
  %null.failure = icmp eq ptr %failure, null
  %first.value = call i1 @ube.file.overlaps(ptr %first, ptr %value)
  %first.failure = call i1 @ube.file.overlaps(ptr %first, ptr %failure)
  %second.value = call i1 @ube.file.overlaps(ptr %second, ptr %value)
  %second.failure = call i1 @ube.file.overlaps(ptr %second, ptr %failure)
  %null = or i1 %null.value, %null.failure
  %first.overlap = or i1 %first.value, %first.failure
  %second.overlap = or i1 %second.value, %second.failure
  %overlap = or i1 %first.overlap, %second.overlap
  %bad.scalar = or i1 %alias, %null
  %bad = or i1 %bad.scalar, %overlap
  br i1 %bad, label %failed, label %done
failed:
  %status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
done:
  store atomic i64 0, ptr %failure monotonic, align 8
  ret i1 true
}
define internal i32 @ube.path.decode(ptr %array, ptr %packed, ptr %wide) {
entry:
  %lower = load atomic i64, ptr %array monotonic, align 8
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %upper = load atomic i64, ptr %upper.ptr monotonic, align 8
  %distance = sub i64 %upper, %lower
  %length = add i64 %distance, 1
  %large = icmp ugt i64 %length, 4096
  br i1 %large, label %failed, label %empty.check
empty.check:
  %empty = icmp eq i64 %length, 0
  br i1 %empty, label %empty.done, label %prepare
empty.done:
  store i16 0, ptr %wide
  ret i32 0
prepare:
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %data = load ptr, ptr %data.ptr
  br label %pack
pack:
  %index = phi i64 [ 0, %prepare ], [ %next, %copy ]
  %source = getelementptr i64, ptr %data, i64 %index
  %value = load atomic i64, ptr %source monotonic, align 8
  %zero = icmp eq i64 %value, 0
  br i1 %zero, label %failed, label %copy
copy:
  %byte = trunc i64 %value to i8
  %destination = getelementptr i8, ptr %packed, i64 %index
  store volatile i8 %byte, ptr %destination
  %next = add i64 %index, 1
  %more = icmp ult i64 %next, %length
  br i1 %more, label %pack, label %convert
convert:
  %bytes = trunc i64 %length to i32
  %units = call i32 @ube.target.file.utf8(ptr %packed, i32 %bytes, ptr %wide, i32 4096)
  %valid = icmp sgt i32 %units, 0
  br i1 %valid, label %done, label %failed
done:
  %units64 = zext i32 %units to i64
  %terminator = getelementptr i16, ptr %wide, i64 %units64
  store i16 0, ptr %terminator
  ret i32 %units
failed:
  ret i32 -1
}
define internal i1 @ube.path.publish(ptr %ctx, ptr %wide, i32 %units, ptr %array, ptr %count, ptr %failure, ptr %packed) {
entry:
  call void @ube.managed.safe(ptr %ctx)
  %size32 = call i32 @ube.target.system.utf8(ptr %wide, i32 %units, ptr null, i32 0)
  call void @ube.managed.enter(ptr %ctx)
  %size = sext i32 %size32 to i64
  %lower = load atomic i64, ptr %array monotonic, align 8
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %upper = load atomic i64, ptr %upper.ptr monotonic, align 8
  %distance = sub i64 %upper, %lower
  %capacity = add i64 %distance, 1
  %invalid = icmp sle i64 %size, 0
  %large = icmp sgt i64 %size, 4096
  %short = icmp sgt i64 %size, %capacity
  %bad.bound = or i1 %large, %short
  %bad = or i1 %invalid, %bad.bound
  br i1 %bad, label %request.fail, label %convert
convert:
  call void @ube.managed.safe(ptr %ctx)
  %converted = call i32 @ube.target.system.utf8(ptr %wide, i32 %units, ptr %packed, i32 4096)
  call void @ube.managed.enter(ptr %ctx)
  %complete = icmp eq i32 %converted, %size32
  br i1 %complete, label %prepare, label %io.fail
prepare:
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %data = load ptr, ptr %data.ptr
  br label %copy
copy:
  %position = phi i64 [ 0, %prepare ], [ %after, %copy ]
  %source = getelementptr i8, ptr %packed, i64 %position
  %byte = load i8, ptr %source
  %value = zext i8 %byte to i64
  %destination = getelementptr i64, ptr %data, i64 %position
  store atomic volatile i64 %value, ptr %destination monotonic, align 8
  %after = add i64 %position, 1
  %more = icmp ult i64 %after, %size
  br i1 %more, label %copy, label %done
done:
  store atomic i64 %size, ptr %count monotonic, align 8
  ret i1 true
request.fail:
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
io.fail:
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
}
define internal void @ube.path.finish(ptr %ctx, ptr %block, ptr %slot) {
entry:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  %owned = icmp ne ptr %slot, null
  br i1 %owned, label %unlock, label %done
unlock:
  call void @ube.resource.unlock(ptr %slot)
  br label %done
done:
  ret void
}
define internal i1 @ube.path.resolve.pinned(ptr %ctx, ptr %input, i64 %token, ptr %output, ptr %count, ptr %failure, i1 %final) {
entry:
  %first = select i1 %final, ptr %output, ptr %input
  %outputs = call i1 @ube.path.outputs(ptr %ctx, ptr %first, ptr %output, ptr %count, ptr %failure)
  br i1 %outputs, label %choose, label %failed
choose:
  br i1 %final, label %acquire, label %allocate
acquire:
  %acquired = call ptr @ube.resource.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %acquired, null
  br i1 %missing, label %failed, label %kind
kind:
  %kind.ptr = getelementptr %ube.resource, ptr %acquired, i32 0, i32 3
  %kind.value = load atomic i64, ptr %kind.ptr monotonic, align 8
  %kind.low = icmp sge i64 %kind.value, 1
  %kind.high = icmp sle i64 %kind.value, 3
  %file.kind = and i1 %kind.low, %kind.high
  br i1 %file.kind, label %allocate, label %kind.fail
kind.fail:
  call void @ube.resource.unlock(ptr %acquired)
  %kind.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 9, i64 5)
  ret i1 false
allocate:
  %slot = phi ptr [ null, %choose ], [ %acquired, %kind ]
  %block = call ptr @ube.memory.new(ptr %ctx, i64 4608, i64 1)
  %no.memory = icmp eq ptr %block, null
  br i1 %no.memory, label %memory.fail, label %prepare
prepare:
  %scratch = getelementptr %ube.block, ptr %block, i64 1
  %wide.input = getelementptr i8, ptr %scratch, i64 4096
  %wide.output = getelementptr i8, ptr %scratch, i64 20480
  %packed.output = getelementptr i8, ptr %scratch, i64 32768
  br i1 %final, label %physical, label %decode
physical:
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  %handle = load ptr, ptr %handle.ptr
  call void @ube.managed.safe(ptr %ctx)
  %physical.length = call i32 @ube.target.path.final(ptr %handle, ptr %wide.output, i32 4097)
  call void @ube.managed.enter(ptr %ctx)
  br label %length
decode:
  %input.length = call i32 @ube.path.decode(ptr %input, ptr %scratch, ptr %wide.input)
  %input.valid = icmp sgt i32 %input.length, 0
  br i1 %input.valid, label %full, label %request.fail
full:
  call void @ube.managed.safe(ptr %ctx)
  %full.length = call i32 @ube.target.path.full(ptr %wide.input, ptr %wide.output, i32 4097)
  call void @ube.managed.enter(ptr %ctx)
  br label %length
length:
  %units = phi i32 [ %physical.length, %physical ], [ %full.length, %full ]
  %missing.length = icmp eq i32 %units, 0
  br i1 %missing.length, label %io.fail, label %bound
bound:
  %excessive = icmp ugt i32 %units, 4096
  br i1 %excessive, label %request.fail, label %publish
publish:
  %result = call i1 @ube.path.publish(ptr %ctx, ptr %wide.output, i32 %units, ptr %output, ptr %count, ptr %failure, ptr %packed.output)
  call void @ube.path.finish(ptr %ctx, ptr %block, ptr %slot)
  ret i1 %result
memory.fail:
  call void @ube.path.finish(ptr %ctx, ptr %block, ptr %slot)
  %memory.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 3, i64 7)
  ret i1 false
request.fail:
  call void @ube.path.finish(ptr %ctx, ptr %block, ptr %slot)
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
io.fail:
  call void @ube.path.finish(ptr %ctx, ptr %block, ptr %slot)
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.path.resolve(ptr %ctx, ptr %input, i64 %token, ptr %output, ptr %count, ptr %failure, i1 %final) {
entry:
  %descriptor.input = alloca { i64, i64, ptr, ptr }, align 8
  %descriptor.output = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %input, ptr %count)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %input, ptr %failure)
  %alias.2 = call i1 @ube.array.descriptor.overlaps(ptr %output, ptr %count)
  %alias.3 = call i1 @ube.array.descriptor.overlaps(ptr %output, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  %aliases.2 = or i1 %aliases.1, %alias.2
  %aliases.3 = or i1 %aliases.2, %alias.3
  br i1 %aliases.3, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.input = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %input)
  store { i64, i64, ptr, ptr } %snapshot.input, ptr %descriptor.input
  %pin.input = extractvalue { i64, i64, ptr, ptr } %snapshot.input, 3
  %snapshot.output = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %output)
  store { i64, i64, ptr, ptr } %snapshot.output, ptr %descriptor.output
  %pin.output = extractvalue { i64, i64, ptr, ptr } %snapshot.output, 3
  %same.output.input = icmp eq ptr %output, %input
  %selected.output.input = select i1 %same.output.input, ptr %descriptor.input, ptr %descriptor.output
  %accepted = call i1 @ube.path.resolve.pinned(ptr %ctx, ptr %descriptor.input, i64 %token, ptr %selected.output.input, ptr %count, ptr %failure, i1 %final)
  call void @ube.block.drop(ptr %ctx, ptr %pin.input)
  call void @ube.block.drop(ptr %ctx, ptr %pin.output)
  ret i1 %accepted
}
define internal i1 @ube.path.compare.pinned(ptr %ctx, ptr %first, ptr %second, ptr %ordering, ptr %failure) {
entry:
  %outputs = call i1 @ube.path.outputs(ptr %ctx, ptr %first, ptr %second, ptr %ordering, ptr %failure)
  br i1 %outputs, label %allocate, label %failed
allocate:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 4608, i64 1)
  %no.memory = icmp eq ptr %block, null
  br i1 %no.memory, label %memory.fail, label %prepare
prepare:
  %scratch = getelementptr %ube.block, ptr %block, i64 1
  %wide.first = getelementptr i8, ptr %scratch, i64 4096
  %packed.second = getelementptr i8, ptr %scratch, i64 16384
  %wide.second = getelementptr i8, ptr %scratch, i64 20480
  %first.length = call i32 @ube.path.decode(ptr %first, ptr %scratch, ptr %wide.first)
  %first.invalid = icmp slt i32 %first.length, 0
  br i1 %first.invalid, label %request.fail, label %second.decode
second.decode:
  %second.length = call i32 @ube.path.decode(ptr %second, ptr %packed.second, ptr %wide.second)
  %second.invalid = icmp slt i32 %second.length, 0
  br i1 %second.invalid, label %request.fail, label %empty.check
empty.check:
  %first.empty = icmp eq i32 %first.length, 0
  %second.empty = icmp eq i32 %second.length, 0
  %any.empty = or i1 %first.empty, %second.empty
  br i1 %any.empty, label %empty, label %compare
empty:
  %same = icmp eq i32 %first.length, %second.length
  %different = select i1 %first.empty, i64 -1, i64 1
  %empty.value = select i1 %same, i64 0, i64 %different
  br label %publish
compare:
  call void @ube.managed.safe(ptr %ctx)
  %comparison = call i32 @ube.target.path.compare(ptr %wide.first, i32 %first.length, ptr %wide.second, i32 %second.length)
  call void @ube.managed.enter(ptr %ctx)
  %too.low = icmp slt i32 %comparison, 1
  %too.high = icmp sgt i32 %comparison, 3
  %invalid = or i1 %too.low, %too.high
  br i1 %invalid, label %io.fail, label %normalize
normalize:
  %normalized = sub i32 %comparison, 2
  %value = sext i32 %normalized to i64
  br label %publish
publish:
  %result = phi i64 [ %empty.value, %empty ], [ %value, %normalize ]
  store atomic i64 %result, ptr %ordering monotonic, align 8
  call void @ube.block.drop(ptr %ctx, ptr %block)
  ret i1 true
memory.fail:
  %memory.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 3, i64 7)
  ret i1 false
request.fail:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
io.fail:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.path.compare(ptr %ctx, ptr %first, ptr %second, ptr %ordering, ptr %failure) {
entry:
  %descriptor.first = alloca { i64, i64, ptr, ptr }, align 8
  %descriptor.second = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %first, ptr %ordering)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %first, ptr %failure)
  %alias.2 = call i1 @ube.array.descriptor.overlaps(ptr %second, ptr %ordering)
  %alias.3 = call i1 @ube.array.descriptor.overlaps(ptr %second, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  %aliases.2 = or i1 %aliases.1, %alias.2
  %aliases.3 = or i1 %aliases.2, %alias.3
  br i1 %aliases.3, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.first = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %first)
  store { i64, i64, ptr, ptr } %snapshot.first, ptr %descriptor.first
  %pin.first = extractvalue { i64, i64, ptr, ptr } %snapshot.first, 3
  %snapshot.second = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %second)
  store { i64, i64, ptr, ptr } %snapshot.second, ptr %descriptor.second
  %pin.second = extractvalue { i64, i64, ptr, ptr } %snapshot.second, 3
  %same.second.first = icmp eq ptr %second, %first
  %selected.second.first = select i1 %same.second.first, ptr %descriptor.first, ptr %descriptor.second
  %accepted = call i1 @ube.path.compare.pinned(ptr %ctx, ptr %descriptor.first, ptr %selected.second.first, ptr %ordering, ptr %failure)
  call void @ube.block.drop(ptr %ctx, ptr %pin.first)
  call void @ube.block.drop(ptr %ctx, ptr %pin.second)
  ret i1 %accepted
}
declare dllimport i32 @GetFileInformationByHandle(ptr, ptr)
define ptr @ube.target.directory.open(ptr %path) {
entry:
  %handle = call ptr @CreateFileW(ptr %path, i32 128, i32 7, ptr null, i32 3, i32 33554432, ptr null)
  ret ptr %handle
}
define i1 @ube.target.file.info(ptr %handle, ptr %information) {
entry:
  %status = call i32 @GetFileInformationByHandle(ptr %handle, ptr %information)
  %ok = icmp ne i32 %status, 0
  ret i1 %ok
}
define internal i1 @ube.target.directory.check(ptr %handle) {
entry:
  %information = alloca [52 x i8], align 4
  %accepted = call i1 @ube.target.file.info(ptr %handle, ptr %information)
  br i1 %accepted, label %inspect, label %failed
inspect:
  %attributes = load i32, ptr %information
  %directory = and i32 %attributes, 16
  %ok = icmp ne i32 %directory, 0
  ret i1 %ok
failed:
  ret i1 false
}
define internal i1 @ube.directory.open.pinned(ptr %ctx, ptr %path, ptr %token, ptr %failure) {
entry:
  %length = alloca i64, align 8
  %result = call i1 @ube.file.open.mode(ptr %ctx, ptr %path, i64 0, ptr %token, ptr %length, ptr %failure, i64 3)
  ret i1 %result
}
define internal i1 @ube.directory.open(ptr %ctx, ptr %path, ptr %token, ptr %failure) {
entry:
  %descriptor.path = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %path, ptr %token)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %path, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  br i1 %aliases.1, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.path = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %path)
  store { i64, i64, ptr, ptr } %snapshot.path, ptr %descriptor.path
  %pin.path = extractvalue { i64, i64, ptr, ptr } %snapshot.path, 3
  %accepted = call i1 @ube.directory.open.pinned(ptr %ctx, ptr %descriptor.path, ptr %token, ptr %failure)
  call void @ube.block.drop(ptr %ctx, ptr %pin.path)
  ret i1 %accepted
}
define internal i1 @ube.file.identity.pinned(ptr %ctx, i64 %token, ptr %array, ptr %failure) {
entry:
  %information = alloca [52 x i8], align 4
  %null = icmp eq ptr %failure, null
  %overlap = call i1 @ube.file.overlaps(ptr %array, ptr %failure)
  %bad.output = or i1 %null, %overlap
  br i1 %bad.output, label %alias.fail, label %capacity
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
capacity:
  store atomic i64 0, ptr %failure monotonic, align 8
  %lower = load atomic i64, ptr %array monotonic, align 8
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %upper = load atomic i64, ptr %upper.ptr monotonic, align 8
  %distance = sub i64 %upper, %lower
  %length = add i64 %distance, 1
  %short = icmp slt i64 %length, 12
  br i1 %short, label %request.fail, label %acquire
request.fail:
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
acquire:
  %slot = call ptr @ube.resource.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %slot, null
  br i1 %missing, label %failed, label %kind
kind:
  %kind.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 3
  %kind.value = load atomic i64, ptr %kind.ptr monotonic, align 8
  %kind.low = icmp sge i64 %kind.value, 1
  %kind.high = icmp sle i64 %kind.value, 3
  %right.kind = and i1 %kind.low, %kind.high
  br i1 %right.kind, label %query, label %kind.fail
kind.fail:
  call void @ube.resource.unlock(ptr %slot)
  %kind.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 9, i64 5)
  ret i1 false
query:
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  %handle = load ptr, ptr %handle.ptr
  call void @ube.managed.safe(ptr %ctx)
  %accepted = call i1 @ube.target.file.info(ptr %handle, ptr %information)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %accepted, label %prepare, label %io.fail
prepare:
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %data = load ptr, ptr %data.ptr
  br label %copy
copy:
  %index = phi i64 [ 0, %prepare ], [ %next, %copy ]
  %volume = icmp ult i64 %index, 4
  %base = select i1 %volume, i64 28, i64 40
  %offset = add i64 %base, %index
  %source = getelementptr i8, ptr %information, i64 %offset
  %byte = load i8, ptr %source
  %value = zext i8 %byte to i64
  %destination = getelementptr i64, ptr %data, i64 %index
  store atomic volatile i64 %value, ptr %destination monotonic, align 8
  %next = add i64 %index, 1
  %more = icmp ult i64 %next, 12
  br i1 %more, label %copy, label %done
done:
  call void @ube.resource.unlock(ptr %slot)
  ret i1 true
io.fail:
  call void @ube.resource.unlock(ptr %slot)
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.file.identity(ptr %ctx, i64 %token, ptr %array, ptr %failure) {
entry:
  %descriptor.array = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %array, ptr %failure)
  br i1 %alias.0, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.array = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %array)
  store { i64, i64, ptr, ptr } %snapshot.array, ptr %descriptor.array
  %pin.array = extractvalue { i64, i64, ptr, ptr } %snapshot.array, 3
  %accepted = call i1 @ube.file.identity.pinned(ptr %ctx, i64 %token, ptr %descriptor.array, ptr %failure)
  call void @ube.block.drop(ptr %ctx, ptr %pin.array)
  ret i1 %accepted
}
define internal i1 @ube.file.length(ptr %ctx, i64 %token, ptr %length, ptr %failure) {
entry:
  %size = alloca i64, align 8
  %alias = icmp eq ptr %length, %failure
  %null.length = icmp eq ptr %length, null
  %null.failure = icmp eq ptr %failure, null
  %null = or i1 %null.length, %null.failure
  %bad.output = or i1 %alias, %null
  br i1 %bad.output, label %alias.fail, label %acquire
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
acquire:
  store atomic i64 0, ptr %failure monotonic, align 8
  %slot = call ptr @ube.resource.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %slot, null
  br i1 %missing, label %failed, label %kind
kind:
  %kind.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 3
  %kind.value = load atomic i64, ptr %kind.ptr monotonic, align 8
  %kind.low = icmp sge i64 %kind.value, 1
  %kind.high = icmp sle i64 %kind.value, 2
  %in.range = and i1 %kind.low, %kind.high
  %both.kind = icmp eq i64 %kind.value, 6
  %right.kind = or i1 %in.range, %both.kind
  br i1 %right.kind, label %query, label %kind.fail
kind.fail:
  call void @ube.resource.unlock(ptr %slot)
  %kind.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 9, i64 5)
  ret i1 false
query:
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  %handle = load ptr, ptr %handle.ptr
  store atomic i64 0, ptr %size monotonic, align 8
  call void @ube.managed.safe(ptr %ctx)
  %accepted = call i1 @ube.target.file.size(ptr %handle, ptr %size)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %accepted, label %range, label %io.fail
range:
  %value = load atomic i64, ptr %size monotonic, align 8
  %invalid = icmp ugt i64 %value, 2147483647
  br i1 %invalid, label %range.fail, label %done
done:
  store atomic i64 %value, ptr %length monotonic, align 8
  call void @ube.resource.unlock(ptr %slot)
  ret i1 true
range.fail:
  call void @ube.resource.unlock(ptr %slot)
  %range.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 4, i64 6)
  ret i1 false
io.fail:
  call void @ube.resource.unlock(ptr %slot)
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
failed:
  ret i1 false
}
@ube.file.numbers = internal global [513 x i64] zeroinitializer, align 8
declare dllimport i32 @SetFilePointerEx(ptr, i64, ptr, i32)
define i1 @ube.target.file.move(ptr %handle, i64 %offset, ptr %position, i32 %origin) {
entry:
  %status = call i32 @SetFilePointerEx(ptr %handle, i64 %offset, ptr %position, i32 %origin)
  %ok = icmp ne i32 %status, 0
  ret i1 %ok
}
@ube.file.states = internal global [513 x i64] zeroinitializer, align 8
define internal i1 @ube.file.number(ptr %ctx, i64 %number, i64 %expected, i64 %replacement, ptr %found) {
entry:
  %same = call i1 @ube.file.cell(ptr @ube.file.numbers, i64 %number, i64 %expected, i64 %replacement, ptr %found)
  ret i1 %same
}
define internal i1 @ube.file.state(ptr %ctx, i64 %number, i64 %expected, i64 %replacement, ptr %found) {
entry:
  %same = call i1 @ube.file.cell(ptr @ube.file.states, i64 %number, i64 %expected, i64 %replacement, ptr %found)
  ret i1 %same
}
define internal i1 @ube.file.rewrite(ptr %ctx, ptr %path, i64 %keep, ptr %token.out, ptr %failure) {
entry:
  %descriptor.path = alloca { i64, i64, ptr, ptr }, align 8
  %length = alloca i64, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %path, ptr %token.out)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %path, ptr %failure)
  %aliases = or i1 %alias.0, %alias.1
  br i1 %aliases, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.path = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %path)
  store { i64, i64, ptr, ptr } %snapshot.path, ptr %descriptor.path
  %pin.path = extractvalue { i64, i64, ptr, ptr } %snapshot.path, 3
  %kept = icmp ne i64 %keep, 0
  %both = icmp eq i64 %keep, 2
  %mode.kept = select i1 %kept, i64 5, i64 4
  %mode = select i1 %both, i64 6, i64 %mode.kept
  %accepted = call i1 @ube.file.open.mode(ptr %ctx, ptr %descriptor.path, i64 0, ptr %token.out, ptr %length, ptr %failure, i64 %mode)
  call void @ube.block.drop(ptr %ctx, ptr %pin.path)
  ret i1 %accepted
}
define internal i1 @ube.file.cell(ptr %table, i64 %number, i64 %expected, i64 %replacement, ptr %found) {
entry:
  %null = icmp eq ptr %found, null
  %low = icmp slt i64 %number, 1
  %high = icmp sgt i64 %number, 512
  %outside = or i1 %low, %high
  %bad = or i1 %null, %outside
  br i1 %bad, label %refused, label %exchange
refused:
  ret i1 false
exchange:
  %cell = getelementptr [513 x i64], ptr %table, i64 0, i64 %number
  %pair = cmpxchg ptr %cell, i64 %expected, i64 %replacement seq_cst seq_cst
  %old = extractvalue { i64, i1 } %pair, 0
  %same = extractvalue { i64, i1 } %pair, 1
  store atomic i64 %old, ptr %found monotonic, align 8
  ret i1 %same
}
define internal i1 @ube.file.move(ptr %ctx, i64 %token, i64 %offset, i64 %origin, ptr %position, ptr %failure) {
entry:
  %place = alloca i64, align 8
  %alias = icmp eq ptr %position, %failure
  %null.position = icmp eq ptr %position, null
  %null.failure = icmp eq ptr %failure, null
  %null = or i1 %null.position, %null.failure
  %bad.output = or i1 %alias, %null
  br i1 %bad.output, label %alias.fail, label %request
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
request:
  store atomic i64 0, ptr %failure monotonic, align 8
  %origin.low = icmp slt i64 %origin, 0
  %origin.high = icmp sgt i64 %origin, 2
  %bad.origin = or i1 %origin.low, %origin.high
  br i1 %bad.origin, label %request.fail, label %acquire
request.fail:
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
acquire:
  %slot = call ptr @ube.resource.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %slot, null
  br i1 %missing, label %failed, label %kind
kind:
  %kind.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 3
  %kind.value = load atomic i64, ptr %kind.ptr monotonic, align 8
  %kind.low = icmp sge i64 %kind.value, 1
  %kind.high = icmp sle i64 %kind.value, 2
  %in.range = and i1 %kind.low, %kind.high
  %both.kind = icmp eq i64 %kind.value, 6
  %right.kind = or i1 %in.range, %both.kind
  br i1 %right.kind, label %move, label %kind.fail
kind.fail:
  call void @ube.resource.unlock(ptr %slot)
  %kind.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 9, i64 5)
  ret i1 false
move:
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  %handle = load ptr, ptr %handle.ptr
  store atomic i64 0, ptr %place monotonic, align 8
  %origin32 = trunc i64 %origin to i32
  call void @ube.managed.safe(ptr %ctx)
  %accepted = call i1 @ube.target.file.move(ptr %handle, i64 %offset, ptr %place, i32 %origin32)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %accepted, label %range, label %io.fail
range:
  %value = load atomic i64, ptr %place monotonic, align 8
  %invalid = icmp ugt i64 %value, 2147483647
  br i1 %invalid, label %range.fail, label %done
done:
  store atomic i64 %value, ptr %position monotonic, align 8
  call void @ube.resource.unlock(ptr %slot)
  ret i1 true
range.fail:
  call void @ube.resource.unlock(ptr %slot)
  %range.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 4, i64 6)
  ret i1 false
io.fail:
  call void @ube.resource.unlock(ptr %slot)
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
failed:
  ret i1 false
}
declare dllimport i32 @GetModuleFileNameW(ptr, ptr, i32)
declare dllimport i64 @GetTickCount64()
declare dllimport i32 @GetLocaleInfoW(i32, i32, ptr, i32)
define i64 @ube.target.locale.sign(i32 %type) {
entry:
  %buffer = alloca [8 x i16], align 2
  %count = call i32 @GetLocaleInfoW(i32 1024, i32 %type, ptr %buffer, i32 8)
  %given = icmp sge i32 %count, 2
  br i1 %given, label %read, label %none
read:
  %unit = load i16, ptr %buffer, align 2
  %value = zext i16 %unit to i64
  ret i64 %value
none:
  ret i64 0
}
define internal i1 @ube.system.locale.sign(ptr %ctx, i64 %which, ptr %sign) {
entry:
  %null = icmp eq ptr %sign, null
  br i1 %null, label %refused, label %ask
ask:
  %grouping = icmp eq i64 %which, 1
  %type = select i1 %grouping, i32 15, i32 14
  %value = call i64 @ube.target.locale.sign(i32 %type)
  %known = icmp ne i64 %value, 0
  %below = icmp ult i64 %value, 55296
  %above = icmp ugt i64 %value, 57343
  %scalar = or i1 %below, %above
  %usable = and i1 %known, %scalar
  br i1 %usable, label %give, label %refused
give:
  store atomic i64 %value, ptr %sign monotonic, align 8
  ret i1 true
refused:
  ret i1 false
}
define i32 @ube.target.system.executable(ptr %output, i32 %capacity) {
entry:
  %length = call i32 @GetModuleFileNameW(ptr null, ptr %output, i32 %capacity)
  ret i32 %length
}
define i64 @ube.target.system.clock() {
entry:
  %value = call i64 @GetTickCount64()
  ret i64 %value
}
define internal i1 @ube.system.executable.pinned(ptr %ctx, ptr %output, ptr %count, ptr %failure) {
entry:
  %outputs = call i1 @ube.system.outputs(ptr %ctx, ptr %output, ptr %count, ptr %failure)
  br i1 %outputs, label %allocate, label %failed
allocate:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 4608, i64 1)
  %missing = icmp eq ptr %block, null
  br i1 %missing, label %memory.fail, label %query
query:
  %scratch = getelementptr %ube.block, ptr %block, i64 1
  %wide = getelementptr i8, ptr %scratch, i64 20480
  %packed = getelementptr i8, ptr %scratch, i64 32768
  call void @ube.managed.safe(ptr %ctx)
  %units = call i32 @ube.target.system.executable(ptr %wide, i32 4097)
  call void @ube.managed.enter(ptr %ctx)
  %empty = icmp eq i32 %units, 0
  br i1 %empty, label %io.fail, label %range
range:
  %large = icmp ugt i32 %units, 4096
  br i1 %large, label %request.fail, label %publish
publish:
  %result = call i1 @ube.path.publish(ptr %ctx, ptr %wide, i32 %units, ptr %output, ptr %count, ptr %failure, ptr %packed)
  call void @ube.block.drop(ptr %ctx, ptr %block)
  ret i1 %result
memory.fail:
  %memory.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 3, i64 7)
  ret i1 false
io.fail:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
request.fail:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.system.executable(ptr %ctx, ptr %output, ptr %count, ptr %failure) {
entry:
  %descriptor.output = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %output, ptr %count)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %output, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  br i1 %aliases.1, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.output = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %output)
  store { i64, i64, ptr, ptr } %snapshot.output, ptr %descriptor.output
  %pin.output = extractvalue { i64, i64, ptr, ptr } %snapshot.output, 3
  %accepted = call i1 @ube.system.executable.pinned(ptr %ctx, ptr %descriptor.output, ptr %count, ptr %failure)
  call void @ube.block.drop(ptr %ctx, ptr %pin.output)
  ret i1 %accepted
}
define internal i1 @ube.system.clock(ptr %ctx, ptr %value, ptr %failure) {
entry:
  %alias = icmp eq ptr %value, %failure
  %null.value = icmp eq ptr %value, null
  %null.failure = icmp eq ptr %failure, null
  %null = or i1 %null.value, %null.failure
  %bad.output = or i1 %alias, %null
  br i1 %bad.output, label %alias.fail, label %query
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
query:
  call void @ube.managed.safe(ptr %ctx)
  %ticks = call i64 @ube.target.system.clock()
  call void @ube.managed.enter(ptr %ctx)
  store atomic i64 %ticks, ptr %value monotonic, align 8
  store atomic i64 0, ptr %failure monotonic, align 8
  ret i1 true
}
declare dllimport i32 @GetLastError()
declare dllimport i32 @CreateDirectoryW(ptr, ptr)
declare dllimport i32 @RemoveDirectoryW(ptr)
declare dllimport i32 @DeleteFileW(ptr)
declare dllimport i32 @MoveFileExW(ptr, ptr, i32)
declare dllimport i32 @GetFileAttributesW(ptr)
define internal i64 @ube.target.path.error(i32 %accepted) {
entry:
  %ok = icmp ne i32 %accepted, 0
  br i1 %ok, label %done, label %failed
done:
  ret i64 0
failed:
  %error32 = call i32 @GetLastError()
  %error = zext i32 %error32 to i64
  %empty = icmp eq i64 %error, 0
  %result = select i1 %empty, i64 1, i64 %error
  ret i64 %result
}
define i64 @ube.target.directory.create(ptr %path) {
entry:
  %accepted = call i32 @CreateDirectoryW(ptr %path, ptr null)
  %error = call i64 @ube.target.path.error(i32 %accepted)
  ret i64 %error
}
define i64 @ube.target.directory.remove(ptr %path) {
entry:
  %accepted = call i32 @RemoveDirectoryW(ptr %path)
  %error = call i64 @ube.target.path.error(i32 %accepted)
  ret i64 %error
}
define i64 @ube.target.file.delete(ptr %path) {
entry:
  %accepted = call i32 @DeleteFileW(ptr %path)
  %error = call i64 @ube.target.path.error(i32 %accepted)
  ret i64 %error
}
define i64 @ube.target.file.replace(ptr %source, ptr %destination) {
entry:
  %accepted = call i32 @MoveFileExW(ptr %source, ptr %destination, i32 9)
  %error = call i64 @ube.target.path.error(i32 %accepted)
  ret i64 %error
}
define i64 @ube.target.path.attributes(ptr %path) {
entry:
  %attributes = call i32 @GetFileAttributesW(ptr %path)
  %invalid = icmp eq i32 %attributes, -1
  br i1 %invalid, label %failed, label %done
done:
  %value = zext i32 %attributes to i64
  ret i64 %value
failed:
  %error = call i64 @ube.target.path.error(i32 0)
  %negative = sub i64 0, %error
  ret i64 %negative
}
define internal i1 @ube.path.mutate.pinned(ptr %ctx, ptr %first, ptr %second, ptr %failure, i64 %operation) {
entry:
  %replace = icmp eq i64 %operation, 4
  %other = select i1 %replace, ptr %second, ptr %first
  %null = icmp eq ptr %failure, null
  %first.overlap = call i1 @ube.file.overlaps(ptr %first, ptr %failure)
  %second.overlap = call i1 @ube.file.overlaps(ptr %other, ptr %failure)
  %overlap = or i1 %first.overlap, %second.overlap
  %bad.output = or i1 %null, %overlap
  br i1 %bad.output, label %alias.fail, label %allocate
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
allocate:
  store atomic i64 0, ptr %failure monotonic, align 8
  %block = call ptr @ube.memory.new(ptr %ctx, i64 4608, i64 1)
  %missing = icmp eq ptr %block, null
  br i1 %missing, label %memory.fail, label %prepare
prepare:
  %scratch = getelementptr %ube.block, ptr %block, i64 1
  %wide.first = getelementptr i8, ptr %scratch, i64 4096
  %packed.second = getelementptr i8, ptr %scratch, i64 16384
  %wide.second = getelementptr i8, ptr %scratch, i64 20480
  %first.length = call i32 @ube.path.decode(ptr %first, ptr %scratch, ptr %wide.first)
  %first.valid = icmp sgt i32 %first.length, 0
  br i1 %first.valid, label %select, label %request.fail
select:
  br i1 %replace, label %second.decode, label %create.check
second.decode:
  %second.length = call i32 @ube.path.decode(ptr %second, ptr %packed.second, ptr %wide.second)
  %second.valid = icmp sgt i32 %second.length, 0
  br i1 %second.valid, label %move, label %request.fail
move:
  call void @ube.managed.safe(ptr %ctx)
  %move.error = call i64 @ube.target.file.replace(ptr %wide.first, ptr %wide.second)
  call void @ube.managed.enter(ptr %ctx)
  br label %result
create.check:
  %create = icmp eq i64 %operation, 1
  br i1 %create, label %create.directory, label %remove.check
create.directory:
  call void @ube.managed.safe(ptr %ctx)
  %create.error = call i64 @ube.target.directory.create(ptr %wide.first)
  call void @ube.managed.enter(ptr %ctx)
  br label %result
remove.check:
  %directory = icmp eq i64 %operation, 2
  br i1 %directory, label %remove.directory, label %delete.file
remove.directory:
  call void @ube.managed.safe(ptr %ctx)
  %remove.error = call i64 @ube.target.directory.remove(ptr %wide.first)
  call void @ube.managed.enter(ptr %ctx)
  br label %result
delete.file:
  call void @ube.managed.safe(ptr %ctx)
  %delete.error = call i64 @ube.target.file.delete(ptr %wide.first)
  call void @ube.managed.enter(ptr %ctx)
  br label %result
result:
  %error = phi i64 [ %move.error, %move ], [ %create.error, %create.directory ], [ %remove.error, %remove.directory ], [ %delete.error, %delete.file ]
  call void @ube.block.drop(ptr %ctx, ptr %block)
  %success = icmp eq i64 %error, 0
  br i1 %success, label %done, label %classify
classify:
  %file.exists = icmp eq i64 %error, 80
  %directory.exists = icmp eq i64 %error, 183
  %exists = or i1 %file.exists, %directory.exists
  %creating = icmp eq i64 %operation, 1
  %collision = and i1 %exists, %creating
  %file.missing = icmp eq i64 %error, 2
  %path.missing = icmp eq i64 %error, 3
  %absent = or i1 %file.missing, %path.missing
  %code.absence = select i1 %absent, i64 18, i64 5
  %number.absence = select i1 %absent, i64 53, i64 57
  %code = select i1 %collision, i64 17, i64 %code.absence
  %number = select i1 %collision, i64 58, i64 %number.absence
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 %code, i64 %number)
  ret i1 false
done:
  ret i1 true
memory.fail:
  %memory.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 3, i64 7)
  ret i1 false
request.fail:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
}
define internal i1 @ube.path.mutate(ptr %ctx, ptr %first, ptr %second, ptr %failure, i64 %operation) {
entry:
  %descriptor.first = alloca { i64, i64, ptr, ptr }, align 8
  %descriptor.second = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %first, ptr %failure)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %second, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  br i1 %aliases.1, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.first = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %first)
  store { i64, i64, ptr, ptr } %snapshot.first, ptr %descriptor.first
  %pin.first = extractvalue { i64, i64, ptr, ptr } %snapshot.first, 3
  %snapshot.second = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %second)
  store { i64, i64, ptr, ptr } %snapshot.second, ptr %descriptor.second
  %pin.second = extractvalue { i64, i64, ptr, ptr } %snapshot.second, 3
  %same.second.first = icmp eq ptr %second, %first
  %selected.second.first = select i1 %same.second.first, ptr %descriptor.first, ptr %descriptor.second
  %accepted = call i1 @ube.path.mutate.pinned(ptr %ctx, ptr %descriptor.first, ptr %selected.second.first, ptr %failure, i64 %operation)
  call void @ube.block.drop(ptr %ctx, ptr %pin.first)
  call void @ube.block.drop(ptr %ctx, ptr %pin.second)
  ret i1 %accepted
}
define internal i1 @ube.directory.create(ptr %ctx, ptr %path, ptr %failure) {
entry:
  %result = call i1 @ube.path.mutate(ptr %ctx, ptr %path, ptr null, ptr %failure, i64 1)
  ret i1 %result
}
define internal i1 @ube.directory.remove(ptr %ctx, ptr %path, ptr %failure) {
entry:
  %result = call i1 @ube.path.mutate(ptr %ctx, ptr %path, ptr null, ptr %failure, i64 2)
  ret i1 %result
}
define internal i1 @ube.file.delete(ptr %ctx, ptr %path, ptr %failure) {
entry:
  %result = call i1 @ube.path.mutate(ptr %ctx, ptr %path, ptr null, ptr %failure, i64 3)
  ret i1 %result
}
define internal i1 @ube.file.replace(ptr %ctx, ptr %source, ptr %destination, ptr %failure) {
entry:
  %result = call i1 @ube.path.mutate(ptr %ctx, ptr %source, ptr %destination, ptr %failure, i64 4)
  ret i1 %result
}
define internal i1 @ube.path.kind.pinned(ptr %ctx, ptr %path, ptr %kind, ptr %failure) {
entry:
  %outputs = call i1 @ube.system.outputs(ptr %ctx, ptr %path, ptr %kind, ptr %failure)
  br i1 %outputs, label %allocate, label %failed
allocate:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 4608, i64 1)
  %missing = icmp eq ptr %block, null
  br i1 %missing, label %memory.fail, label %prepare
prepare:
  %scratch = getelementptr %ube.block, ptr %block, i64 1
  %wide = getelementptr i8, ptr %scratch, i64 4096
  %length = call i32 @ube.path.decode(ptr %path, ptr %scratch, ptr %wide)
  %valid = icmp sgt i32 %length, 0
  br i1 %valid, label %query, label %request.fail
query:
  call void @ube.managed.safe(ptr %ctx)
  %attributes = call i64 @ube.target.path.attributes(ptr %wide)
  call void @ube.managed.enter(ptr %ctx)
  call void @ube.block.drop(ptr %ctx, ptr %block)
  %negative = icmp slt i64 %attributes, 0
  br i1 %negative, label %classify, label %present
classify:
  %file.missing = icmp eq i64 %attributes, -2
  %path.missing = icmp eq i64 %attributes, -3
  %absent = or i1 %file.missing, %path.missing
  br i1 %absent, label %missing.path, label %io.fail
missing.path:
  store atomic i64 0, ptr %kind monotonic, align 8
  ret i1 true
present:
  %directory.bit = and i64 %attributes, 16
  %directory = icmp ne i64 %directory.bit, 0
  %value = select i1 %directory, i64 2, i64 1
  store atomic i64 %value, ptr %kind monotonic, align 8
  ret i1 true
memory.fail:
  %memory.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 3, i64 7)
  ret i1 false
request.fail:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
io.fail:
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.path.kind(ptr %ctx, ptr %path, ptr %kind, ptr %failure) {
entry:
  %descriptor.path = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %path, ptr %kind)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %path, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  br i1 %aliases.1, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.path = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %path)
  store { i64, i64, ptr, ptr } %snapshot.path, ptr %descriptor.path
  %pin.path = extractvalue { i64, i64, ptr, ptr } %snapshot.path, 3
  %accepted = call i1 @ube.path.kind.pinned(ptr %ctx, ptr %descriptor.path, ptr %kind, ptr %failure)
  call void @ube.block.drop(ptr %ctx, ptr %pin.path)
  ret i1 %accepted
}
declare dllimport ptr @CreateEventExW(ptr, ptr, i32, i32)
declare dllimport void @SetLastError(i32)
declare dllimport i32 @LCMapStringEx(ptr, i32, ptr, i32, ptr, i32, ptr, ptr, i64)
@ube.lease.locale = private constant [1 x i16] zeroinitializer
@ube.lease.prefix = private constant [18 x i16] [i16 71, i16 108, i16 111, i16 98, i16 97, i16 108, i16 92, i16 85, i16 66, i16 69, i16 46, i16 76, i16 101, i16 97, i16 115, i16 101, i16 46, i16 0]
define { ptr, i32 } @ube.target.lease.create(ptr %name) {
entry:
  call void @SetLastError(i32 0)
  %handle = call ptr @CreateEventExW(ptr null, ptr %name, i32 1, i32 2)
  %error = call i32 @GetLastError()
  %first = insertvalue { ptr, i32 } zeroinitializer, ptr %handle, 0
  %result = insertvalue { ptr, i32 } %first, i32 %error, 1
  ret { ptr, i32 } %result
}
define internal i1 @ube.lease.acquire.pinned(ptr %ctx, ptr %key, ptr %token.out, ptr %failure) {
entry:
  %outputs = call i1 @ube.path.outputs(ptr %ctx, ptr %key, ptr %key, ptr %token.out, ptr %failure)
  br i1 %outputs, label %empty, label %failed
empty:
  %old = load atomic i64, ptr %token.out monotonic, align 8
  %clear = icmp eq i64 %old, 0
  br i1 %clear, label %reserve, label %invalid
reserve:
  %slot = call ptr @ube.resource.reserve(ptr %ctx)
  %no.slot = icmp eq ptr %slot, null
  br i1 %no.slot, label %memory.fail, label %identity
identity:
  %token = call i64 @ube.resource.token()
  %exhausted = icmp eq i64 %token, 0
  br i1 %exhausted, label %unreserve, label %allocate
allocate:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 8192, i64 1)
  %no.memory = icmp eq ptr %block, null
  br i1 %no.memory, label %unreserve, label %prepare
unreserve:
  call void @ube.resource.unlock(ptr %slot)
  br label %memory.fail
prepare:
  %block.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 2
  store ptr %block, ptr %block.ptr
  %scratch = getelementptr %ube.block, ptr %block, i64 1
  %wide = getelementptr i8, ptr %scratch, i64 4096
  %upper = getelementptr i8, ptr %scratch, i64 16384
  %name = getelementptr i8, ptr %scratch, i64 32768
  %length = call i32 @ube.path.decode(ptr %key, ptr %scratch, ptr %wide)
  %valid.length = icmp sgt i32 %length, 0
  br i1 %valid.length, label %normalize, label %bad.key
normalize:
  call void @ube.managed.safe(ptr %ctx)
  %units = call i32 @LCMapStringEx(ptr @ube.lease.locale, i32 512, ptr %wide, i32 %length, ptr %upper, i32 4096, ptr null, ptr null, i64 0)
  call void @ube.managed.enter(ptr %ctx)
  %positive = icmp sgt i32 %units, 0
  %bounded = icmp ule i32 %units, 4096
  %mapped = and i1 %positive, %bounded
  br i1 %mapped, label %compare, label %bad.key
compare:
  call void @ube.managed.safe(ptr %ctx)
  %equivalent = call i32 @CompareStringOrdinal(ptr %wide, i32 %length, ptr %upper, i32 %units, i32 1)
  call void @ube.managed.enter(ptr %ctx)
  %same = icmp eq i32 %equivalent, 2
  br i1 %same, label %hash, label %bad.key
hash:
  %index = phi i32 [ 0, %compare ], [ %next, %hash ]
  %first = phi i64 [ 2166136261, %compare ], [ %next.first, %hash ]
  %second = phi i64 [ 2246822519, %compare ], [ %next.second, %hash ]
  %character = getelementptr i16, ptr %upper, i32 %index
  %unit = load i16, ptr %character, align 2
  %value = zext i16 %unit to i64
  %first.product = mul i64 %first, 257
  %first.sum = add i64 %first.product, %value
  %next.first = urem i64 %first.sum, 4294967291
  %second.product = mul i64 %second, 65537
  %second.sum = add i64 %second.product, %value
  %next.second = urem i64 %second.sum, 4294967279
  %next = add i32 %index, 1
  %more = icmp ult i32 %next, %units
  br i1 %more, label %hash, label %prefix
prefix:
  %prefix.index = phi i64 [ 0, %hash ], [ %prefix.next, %prefix ]
  %prefix.source = getelementptr i16, ptr @ube.lease.prefix, i64 %prefix.index
  %prefix.unit = load i16, ptr %prefix.source, align 2
  %prefix.target = getelementptr i16, ptr %name, i64 %prefix.index
  store i16 %prefix.unit, ptr %prefix.target, align 2
  %prefix.next = add i64 %prefix.index, 1
  %prefix.more = icmp ult i64 %prefix.next, 17
  br i1 %prefix.more, label %prefix, label %hex
hex:
  %digit = phi i64 [ 0, %prefix ], [ %digit.next, %hex ]
  %first.half = icmp ult i64 %digit, 8
  %selected = select i1 %first.half, i64 %next.first, i64 %next.second
  %relative = and i64 %digit, 7
  %reverse = sub i64 7, %relative
  %shift = mul i64 %reverse, 4
  %shifted = lshr i64 %selected, %shift
  %nibble = and i64 %shifted, 15
  %number = icmp ult i64 %nibble, 10
  %decimal = add i64 %nibble, 48
  %letter = add i64 %nibble, 55
  %ascii = select i1 %number, i64 %decimal, i64 %letter
  %ascii16 = trunc i64 %ascii to i16
  %position = add i64 %digit, 17
  %destination = getelementptr i16, ptr %name, i64 %position
  store i16 %ascii16, ptr %destination, align 2
  %digit.next = add i64 %digit, 1
  %hex.more = icmp ult i64 %digit.next, 16
  br i1 %hex.more, label %hex, label %create
create:
  %terminator = getelementptr i16, ptr %name, i64 33
  store i16 0, ptr %terminator, align 2
  call void @ube.managed.safe(ptr %ctx)
  %created = call { ptr, i32 } @ube.target.lease.create(ptr %name)
  call void @ube.managed.enter(ptr %ctx)
  %handle = extractvalue { ptr, i32 } %created, 0
  %error = extractvalue { ptr, i32 } %created, 1
  %missing = icmp eq ptr %handle, null
  br i1 %missing, label %create.fail, label %retain
retain:
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  store ptr %handle, ptr %handle.ptr
  %kind.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 3
  store atomic i64 5, ptr %kind.ptr monotonic, align 8
  %exists = icmp eq i32 %error, 183
  br i1 %exists, label %reject.close, label %publish
reject.close:
  call void @ube.managed.safe(ptr %ctx)
  %closed = call i1 @ube.target.file.close(ptr %handle)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %closed, label %rejected, label %retained.rejection
rejected:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  br label %busy
retained.rejection:
  store atomic i64 %token, ptr %slot release, align 8
  store atomic i64 %token, ptr %token.out monotonic, align 8
  call void @ube.resource.unlock(ptr %slot)
  br label %busy
publish:
  store atomic i64 %token, ptr %slot release, align 8
  store atomic i64 %token, ptr %token.out monotonic, align 8
  call void @ube.resource.unlock(ptr %slot)
  ret i1 true
bad.key:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  br label %invalid
create.fail:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  %create.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 3, i64 57)
  ret i1 false
busy:
  %busy.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 19, i64 58)
  ret i1 false
memory.fail:
  %memory.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 8, i64 7)
  ret i1 false
invalid:
  %invalid.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.lease.acquire(ptr %ctx, ptr %key, ptr %token, ptr %failure) {
entry:
  %descriptor = alloca { i64, i64, ptr, ptr }, align 8
  %alias.token = call i1 @ube.array.descriptor.overlaps(ptr %key, ptr %token)
  %alias.failure = call i1 @ube.array.descriptor.overlaps(ptr %key, ptr %failure)
  %alias = or i1 %alias.token, %alias.failure
  br i1 %alias, label %invalid, label %pin
pin:
  %snapshot = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %key)
  store { i64, i64, ptr, ptr } %snapshot, ptr %descriptor
  %owner = extractvalue { i64, i64, ptr, ptr } %snapshot, 3
  %accepted = call i1 @ube.lease.acquire.pinned(ptr %ctx, ptr %descriptor, ptr %token, ptr %failure)
  call void @ube.block.drop(ptr %ctx, ptr %owner)
  ret i1 %accepted
invalid:
  %status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
}
define internal i1 @ube.lease.close(ptr %ctx, ptr %token, ptr %failure) {
entry:
  %closed = call i1 @ube.resource.close.single(ptr %ctx, ptr %token, ptr %failure, i64 5, i64 5)
  ret i1 %closed
}
