%ube.block = type { ptr, i64, i64, ptr, i64 }
%ube.rootframe = type { ptr, ptr, ptr, i64 }
define internal i1 @ube.array.descriptor.overlaps(ptr %array, ptr %output) {
entry:
  %start = ptrtoint ptr %array to i64
  %address = ptrtoint ptr %output to i64
  %distance = sub i64 %address, %start
  %inside = icmp ult i64 %distance, 32
  %before = sub i64 %start, %address
  %crosses = icmp ult i64 %before, 8
  %intersects = or i1 %inside, %crosses
  %exists = icmp ne ptr %array, null
  %overlaps = and i1 %intersects, %exists
  ret i1 %overlaps
}
define internal ptr @ube.thread.program(ptr %ctx) {
entry:
  %address = getelementptr %ube.thread, ptr %ctx, i32 0, i32 2
  %program = load ptr, ptr %address
  ret ptr %program
}
define void @ube.thread.init(ptr %ctx, ptr %program, ptr %control) {
entry:
  %err = getelementptr %ube.thread, ptr %ctx, i32 0, i32 0
  %depth = getelementptr %ube.thread, ptr %ctx, i32 0, i32 1
  %owner = getelementptr %ube.thread, ptr %ctx, i32 0, i32 2
  %state = getelementptr %ube.thread, ptr %ctx, i32 0, i32 3
  store atomic i64 0, ptr %err monotonic, align 8
  store atomic i64 0, ptr %depth monotonic, align 8
  store ptr %program, ptr %owner
  store ptr %control, ptr %state
  %root = icmp eq ptr %control, null
  %initial = select i1 %root, i64 0, i64 2
  call void @ube.managed.thread.register(ptr %ctx, i64 %initial)
  ret void
}
define internal ptr @ube.module.state(ptr %ctx, i64 %index) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %address = getelementptr %ube.program, ptr %program, i32 0, i32 0, i64 %index
  ret ptr %address
}

define internal ptr @ube.storage.address(ptr %ctx, i64 %index) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %address = getelementptr %ube.program, ptr %program, i32 0, i32 1, i64 %index
  ret ptr %address
}

%ube.resource.chunk = type { ptr, [64 x %ube.resource] }
define internal ptr @ube.resource.more(ptr %ctx) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %address = getelementptr %ube.program, ptr %program, i32 0, i32 16
  ret ptr %address
}

define internal ptr @ube.resource.slot(ptr %ctx, i64 %index) {
entry:
  %inside = icmp ult i64 %index, 64
  br i1 %inside, label %fixed, label %extended
fixed:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %address = getelementptr %ube.program, ptr %program, i32 0, i32 5, i64 %index
  ret ptr %address
extended:
  %past = sub i64 %index, 64
  %wanted = lshr i64 %past, 6
  %within = and i64 %past, 63
  %first = call ptr @ube.resource.more(ptr %ctx)
  br label %walk
walk:
  %link = phi ptr [ %first, %extended ], [ %chunk, %step ]
  %left = phi i64 [ %wanted, %extended ], [ %fewer, %step ]
  %chunk = load atomic ptr, ptr %link acquire, align 8
  %missing = icmp eq ptr %chunk, null
  br i1 %missing, label %absent, label %found
found:
  %last = icmp eq i64 %left, 0
  br i1 %last, label %here, label %step
step:
  %fewer = sub i64 %left, 1
  br label %walk
here:
  %extra = getelementptr %ube.resource.chunk, ptr %chunk, i32 0, i32 1, i64 %within
  ret ptr %extra
absent:
  ret ptr null
}

define internal ptr @ube.module.owner(ptr %ctx, i64 %index) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %address = getelementptr %ube.program, ptr %program, i32 0, i32 9, i64 %index
  ret ptr %address
}

define internal ptr @ube.memory.head(ptr %ctx) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %address = getelementptr %ube.program, ptr %program, i32 0, i32 2
  ret ptr %address
}

define internal ptr @ube.memory.bytes(ptr %ctx) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %address = getelementptr %ube.program, ptr %program, i32 0, i32 3
  ret ptr %address
}

define internal ptr @ube.memory.count(ptr %ctx) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %address = getelementptr %ube.program, ptr %program, i32 0, i32 4
  ret ptr %address
}
declare dllimport ptr @VirtualAlloc(ptr, i64, i32, i32)
declare dllimport i32 @VirtualFree(ptr, i64, i32)
define ptr @ube.target.allocate(i64 %bytes) {
entry:
  %p = call ptr @VirtualAlloc(ptr null, i64 %bytes, i32 12288, i32 4)
  ret ptr %p
}
define i1 @ube.target.release(ptr %block) {
entry:
  %status = call i32 @VirtualFree(ptr %block, i64 0, i32 32768)
  %ok = icmp ne i32 %status, 0
  ret i1 %ok
}
define internal void @ube.block.retain(ptr %block) {
entry:
  %exists = icmp ne ptr %block, null
  br i1 %exists, label %retain, label %done
retain:
  %refs.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 1
  %previous = atomicrmw add ptr %refs.ptr, i64 1 monotonic
  br label %done
done:
  ret void
}
define internal void @ube.block.drop(ptr %ctx, ptr %block) {
entry:
  %exists = icmp ne ptr %block, null
  br i1 %exists, label %drop, label %done
drop:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %pending = getelementptr %ube.program, ptr %program, i32 0, i32 12
  %refs.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 1
  %previous = atomicrmw sub ptr %refs.ptr, i64 1 release
  %last = icmp eq i64 %previous, 1
  br i1 %last, label %retired, label %done
retired:
  %marked = atomicrmw or ptr %pending, i64 1 release
  br label %done
done:
  ret void
}
define internal i1 @ube.memory.collect.locked(ptr %ctx) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %pending = getelementptr %ube.program, ptr %program, i32 0, i32 12
  %acknowledged = atomicrmw xchg ptr %pending, i64 0 acq_rel
  %head = call ptr @ube.memory.head(ptr %ctx)
  %bytes.ptr = call ptr @ube.memory.bytes(ptr %ctx)
  %count.ptr = call ptr @ube.memory.count(ptr %ctx)
  br label %scan
scan:
  %link = phi ptr [ %head, %entry ], [ %block, %keep ], [ %link, %freed ]
  %worked = phi i1 [ false, %entry ], [ %worked, %keep ], [ true, %freed ]
  %block = load ptr, ptr %link
  %exists = icmp ne ptr %block, null
  br i1 %exists, label %inspect, label %done
inspect:
  %refs.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 1
  %refs = load atomic i64, ptr %refs.ptr acquire, align 8
  %unused = icmp eq i64 %refs, 0
  br i1 %unused, label %release, label %keep
release:
  %next = load ptr, ptr %block
  %charge.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 2
  %charge = load atomic i64, ptr %charge.ptr monotonic, align 8
  %ok = call i1 @ube.target.release(ptr %block)
  br i1 %ok, label %freed, label %refused
refused:
  %remarked = atomicrmw or ptr %pending, i64 1 release
  br label %keep
freed:
  store ptr %next, ptr %link
  %bytes = load atomic i64, ptr %bytes.ptr monotonic, align 8
  %less.bytes = sub i64 %bytes, %charge
  store atomic i64 %less.bytes, ptr %bytes.ptr monotonic, align 8
  %count = load atomic i64, ptr %count.ptr monotonic, align 8
  %less.count = sub i64 %count, 1
  store atomic i64 %less.count, ptr %count.ptr monotonic, align 8
  br label %scan
keep:
  br label %scan
done:
  ret i1 %worked
}
define internal ptr @ube.memory.new.locked(ptr %ctx, i64 %count, i64 %stride) {
entry:
  %negative = icmp sle i64 %count, 0
  %bad.stride.low = icmp sle i64 %stride, 0
  %bad.stride.high = icmp sgt i64 %stride, 128
  %bad.stride = or i1 %bad.stride.low, %bad.stride.high
  %bad = or i1 %negative, %bad.stride
  br i1 %bad, label %failed, label %extent
extent:
  %maximum.count = udiv i64 1152921504606846459, %stride
  %extent.large = icmp ugt i64 %count, %maximum.count
  br i1 %extent.large, label %failed, label %size
size:
  %cells = mul i64 %count, %stride
  %payload.bytes = mul i64 %cells, 8
  %total = add i64 %payload.bytes, 40
  %rounded = add i64 %total, 4095
  %pages = lshr i64 %rounded, 12
  %charge = shl i64 %pages, 12
  %available = sub i64 9223372036854775807, %charge
  %head = call ptr @ube.memory.head(ptr %ctx)
  %bytes.ptr = call ptr @ube.memory.bytes(ptr %ctx)
  %count.ptr = call ptr @ube.memory.count(ptr %ctx)
  br label %attempt
attempt:
  %bytes = load atomic i64, ptr %bytes.ptr monotonic, align 8
  %blocks = load atomic i64, ptr %count.ptr monotonic, align 8
  %over.bytes = icmp ugt i64 %bytes, %available
  %over.blocks = icmp uge i64 %blocks, 9223372036854775807
  %over = or i1 %over.bytes, %over.blocks
  br i1 %over, label %miss, label %allocate
allocate:
  %block = call ptr @ube.target.allocate(i64 %charge)
  %ok = icmp ne ptr %block, null
  br i1 %ok, label %allocated, label %miss
miss:
  br label %failed
allocated:
  %old.head = load ptr, ptr %head
  store ptr %old.head, ptr %block
  %refs.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 1
  store atomic i64 1, ptr %refs.ptr monotonic, align 8
  %charge.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 2
  store atomic i64 %charge, ptr %charge.ptr monotonic, align 8
  store ptr %block, ptr %head
  %new.bytes = add i64 %bytes, %charge
  %new.blocks = add i64 %blocks, 1
  store atomic i64 %new.bytes, ptr %bytes.ptr monotonic, align 8
  store atomic i64 %new.blocks, ptr %count.ptr monotonic, align 8
  %layout.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 3
  %repeat.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 4
  store ptr null, ptr %layout.ptr, align 8
  store i64 0, ptr %repeat.ptr, align 8
  %data = getelementptr %ube.block, ptr %block, i64 1
  br label %zero
zero:
  %index = phi i64 [ 0, %allocated ], [ %next.index, %zero ]
  %cell = getelementptr i64, ptr %data, i64 %index
  store atomic volatile i64 0, ptr %cell monotonic, align 8
  %next.index = add i64 %index, 1
  %more = icmp ult i64 %next.index, %cells
  br i1 %more, label %zero, label %done
done:
  ret ptr %block
failed:
  ret ptr null
}
define internal void @ube.array.clear(ptr %ctx, ptr %array) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  call void @ube.array.clear.locked(ptr %ctx, ptr %array)
  call void @ube.program.storage.unlock(ptr %program)
  ret void
}
define internal void @ube.array.clear.locked(ptr %ctx, ptr %array) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.array.lock(ptr %program, ptr %array)
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %block.ptr = getelementptr i64, ptr %array, i64 3
  %old = load ptr, ptr %block.ptr
  store atomic i64 0, ptr %array monotonic, align 8
  store atomic i64 -1, ptr %upper.ptr monotonic, align 8
  store ptr null, ptr %data.ptr
  store ptr null, ptr %block.ptr
  call void @ube.block.drop(ptr %ctx, ptr %old)
  call void @ube.array.unlock(ptr %program, ptr %array)
  ret void
}
define internal void @ube.box.drop(ptr %ctx, ptr %block, i1 %contains.array) {
entry:
  %exists = icmp ne ptr %block, null
  br i1 %exists, label %inspect, label %done
inspect:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  %refs.ptr = getelementptr %ube.block, ptr %block, i32 0, i32 1
  %refs = load atomic i64, ptr %refs.ptr acquire, align 8
  %last = icmp eq i64 %refs, 1
  %clear = and i1 %last, %contains.array
  br i1 %clear, label %clear.array, label %drop
clear.array:
  %array = getelementptr %ube.block, ptr %block, i64 1
  call void @ube.array.clear.locked(ptr %ctx, ptr %array)
  br label %drop
drop:
  call void @ube.block.drop(ptr %ctx, ptr %block)
  call void @ube.program.storage.unlock(ptr %program)
  br label %done
done:
  ret void
}
define internal void @ube.array.install(ptr %ctx, ptr %array, ptr %block, i64 %lower, i64 %upper) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  call void @ube.array.lock(ptr %program, ptr %array)
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %block.ptr = getelementptr i64, ptr %array, i64 3
  %old = load ptr, ptr %block.ptr
  %data = getelementptr %ube.block, ptr %block, i64 1
  store atomic i64 %lower, ptr %array monotonic, align 8
  store atomic i64 %upper, ptr %upper.ptr monotonic, align 8
  store ptr %data, ptr %data.ptr
  store ptr %block, ptr %block.ptr
  call void @ube.block.drop(ptr %ctx, ptr %old)
  call void @ube.array.unlock(ptr %program, ptr %array)
  call void @ube.program.storage.unlock(ptr %program)
  ret void
}
define internal void @ube.cells.copy(ptr %source, ptr %destination, i64 %count) {
entry:
  %empty = icmp eq i64 %count, 0
  br i1 %empty, label %done, label %copy
copy:
  %index = phi i64 [ 0, %entry ], [ %next, %copy ]
  %from = getelementptr i64, ptr %source, i64 %index
  %to = getelementptr i64, ptr %destination, i64 %index
  %value = load atomic volatile i64, ptr %from monotonic, align 8
  store atomic volatile i64 %value, ptr %to monotonic, align 8
  %next = add i64 %index, 1
  %more = icmp ult i64 %next, %count
  br i1 %more, label %copy, label %done
done:
  ret void
}
define internal i1 @ube.array.tryresize(ptr %ctx, ptr %array, i64 %count, i64 %preserve, i64 %stride, ptr %layout) {
entry:
  %err = getelementptr %ube.thread, ptr %ctx, i32 0, i32 0
  %negative = icmp slt i64 %count, 0
  %outside.long = icmp ugt i64 %count, 2147483647
  %invalid.count = or i1 %negative, %outside.long
  br i1 %invalid.count, label %argument.fail, label %empty.test
empty.test:
  %empty = icmp eq i64 %count, 0
  br i1 %empty, label %empty.resize, label %allocate
empty.resize:
  call void @ube.array.clear(ptr %ctx, ptr %array)
  %empty.collected = call i1 @ube.memory.collect(ptr %ctx)
  ret i1 true
allocate:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 %count, i64 %stride)
  %ok = icmp ne ptr %block, null
  br i1 %ok, label %prepared, label %memory.fail
prepared:
  call void @ube.managed.owner.layout(ptr %ctx, ptr %block, ptr %layout, i64 %count)
  %upper = sub i64 %count, 1
  %keep = icmp ne i64 %preserve, 0
  br i1 %keep, label %intersection, label %publish
intersection:
  %snapshot = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %array)
  %old.lower = extractvalue { i64, i64, ptr, ptr } %snapshot, 0
  %old.upper = extractvalue { i64, i64, ptr, ptr } %snapshot, 1
  %old.data = extractvalue { i64, i64, ptr, ptr } %snapshot, 2
  %old.block = extractvalue { i64, i64, ptr, ptr } %snapshot, 3
  %positive.lower = icmp sgt i64 %old.lower, 0
  %first = select i1 %positive.lower, i64 %old.lower, i64 0
  %smaller.upper = icmp slt i64 %old.upper, %upper
  %last = select i1 %smaller.upper, i64 %old.upper, i64 %upper
  %overlap = icmp sle i64 %first, %last
  br i1 %overlap, label %copy, label %publish
copy:
  %data = getelementptr %ube.block, ptr %block, i64 1
  %old.index = sub i64 %first, %old.lower
  %old.offset = mul i64 %old.index, %stride
  %new.offset = mul i64 %first, %stride
  %source = getelementptr i64, ptr %old.data, i64 %old.offset
  %destination = getelementptr i64, ptr %data, i64 %new.offset
  %distance = sub i64 %last, %first
  %elements = add i64 %distance, 1
  %cells = mul i64 %elements, %stride
  call void @ube.cells.copy(ptr %source, ptr %destination, i64 %cells)
  br label %publish
publish:
  %pin = phi ptr [null, %prepared], [%old.block, %intersection], [%old.block, %copy]
  %managed = icmp ne ptr %layout, null
  br i1 %managed, label %publish.managed, label %install
publish.managed:
  %published.data = getelementptr %ube.block, ptr %block, i64 1
  call void @ube.managed.publish.range(ptr %ctx, ptr %published.data, ptr %layout, i64 %count)
  br label %install
install:
  call void @ube.array.install(ptr %ctx, ptr %array, ptr %block, i64 0, i64 %upper)
  call void @ube.block.drop(ptr %ctx, ptr %pin)
  %collected = call i1 @ube.memory.collect(ptr %ctx)
  ret i1 true
argument.fail:
  store atomic i64 5, ptr %err monotonic, align 8
  ret i1 false
memory.fail:
  store atomic i64 7, ptr %err monotonic, align 8
  ret i1 false
}
define internal i1 @ube.array.trycopy(ptr %ctx, ptr %destination, ptr %source, i64 %stride, ptr %layout) {
entry:
  %root = alloca %ube.rootframe, align 8
  %err = getelementptr %ube.thread, ptr %ctx, i32 0, i32 0
  %snapshot = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %source)
  %lower = extractvalue { i64, i64, ptr, ptr } %snapshot, 0
  %upper = extractvalue { i64, i64, ptr, ptr } %snapshot, 1
  %source.data = extractvalue { i64, i64, ptr, ptr } %snapshot, 2
  %pin = extractvalue { i64, i64, ptr, ptr } %snapshot, 3
  %distance = sub i64 %upper, %lower
  %count = add i64 %distance, 1
  %managed = icmp ne ptr %layout, null
  %root.count = select i1 %managed, i64 %count, i64 0
  call void @ube.managed.root.push(ptr %ctx, ptr %root, ptr %source.data, ptr %layout, i64 %root.count)
  %empty = icmp eq i64 %count, 0
  br i1 %empty, label %empty.copy, label %allocate
empty.copy:
  call void @ube.array.clear(ptr %ctx, ptr %destination)
  call void @ube.managed.root.pop(ptr %ctx, ptr %root)
  call void @ube.block.drop(ptr %ctx, ptr %pin)
  %empty.collected = call i1 @ube.memory.collect(ptr %ctx)
  ret i1 true
allocate:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 %count, i64 %stride)
  %ok = icmp ne ptr %block, null
  br i1 %ok, label %copy, label %memory.fail
copy:
  %destination.data = getelementptr %ube.block, ptr %block, i64 1
  call void @ube.managed.owner.layout(ptr %ctx, ptr %block, ptr %layout, i64 %count)
  %cells = mul i64 %count, %stride
  call void @ube.cells.copy(ptr %source.data, ptr %destination.data, i64 %cells)
  br i1 %managed, label %publish.managed, label %install
publish.managed:
  call void @ube.managed.publish.range(ptr %ctx, ptr %destination.data, ptr %layout, i64 %count)
  br label %install
install:
  call void @ube.array.install(ptr %ctx, ptr %destination, ptr %block, i64 %lower, i64 %upper)
  call void @ube.managed.root.pop(ptr %ctx, ptr %root)
  call void @ube.block.drop(ptr %ctx, ptr %pin)
  %collected = call i1 @ube.memory.collect(ptr %ctx)
  ret i1 true
memory.fail:
  call void @ube.managed.root.pop(ptr %ctx, ptr %root)
  call void @ube.block.drop(ptr %ctx, ptr %pin)
  store atomic i64 7, ptr %err monotonic, align 8
  ret i1 false
}
define internal void @ube.program.storage.lock(ptr %program) {
entry:
  %lock = getelementptr %ube.program, ptr %program, i32 0, i32 6
  br label %attempt
attempt:
  %pair = cmpxchg ptr %lock, i64 0, i64 1 acquire monotonic
  %won = extractvalue { i64, i1 } %pair, 1
  br i1 %won, label %done, label %attempt
done:
  ret void
}
define internal void @ube.program.storage.unlock(ptr %program) {
entry:
  %lock = getelementptr %ube.program, ptr %program, i32 0, i32 6
  store atomic i64 0, ptr %lock release, align 8
  ret void
}
define internal ptr @ube.array.lock.address(ptr %program, ptr %array) {
entry:
  %address = ptrtoint ptr %array to i64
  %low = lshr i64 %address, 3
  %page = lshr i64 %address, 12
  %stack = lshr i64 %address, 16
  %region = lshr i64 %address, 22
  %high = lshr i64 %address, 32
  %a = xor i64 %low, %page
  %b = xor i64 %a, %stack
  %c = xor i64 %b, %region
  %d = xor i64 %c, %high
  %stripe = and i64 %d, 63
  %index = add i64 %stripe, 1
  %lock = getelementptr %ube.program, ptr %program, i32 0, i32 13, i64 %index, i64 0
  ret ptr %lock
}
define internal void @ube.array.lock(ptr %program, ptr %array) {
entry:
  %lock = call ptr @ube.array.lock.address(ptr %program, ptr %array)
  br label %attempt
attempt:
  %pair = cmpxchg ptr %lock, i64 0, i64 1 acquire monotonic
  %won = extractvalue { i64, i1 } %pair, 1
  br i1 %won, label %done, label %attempt
done:
  ret void
}
define internal void @ube.array.unlock(ptr %program, ptr %array) {
entry:
  %lock = call ptr @ube.array.lock.address(ptr %program, ptr %array)
  store atomic i64 0, ptr %lock release, align 8
  ret void
}
define internal { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %array) {
entry:
  %empty = icmp eq ptr %array, null
  br i1 %empty, label %absent, label %capture
absent:
  ret { i64, i64, ptr, ptr } { i64 0, i64 -1, ptr null, ptr null }
capture:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.array.lock(ptr %program, ptr %array)
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %block.ptr = getelementptr i64, ptr %array, i64 3
  %lower = load atomic i64, ptr %array monotonic, align 8
  %upper = load atomic i64, ptr %upper.ptr monotonic, align 8
  %data = load ptr, ptr %data.ptr
  %block = load ptr, ptr %block.ptr
  call void @ube.block.retain(ptr %block)
  call void @ube.array.unlock(ptr %program, ptr %array)
  %first = insertvalue { i64, i64, ptr, ptr } poison, i64 %lower, 0
  %second = insertvalue { i64, i64, ptr, ptr } %first, i64 %upper, 1
  %third = insertvalue { i64, i64, ptr, ptr } %second, ptr %data, 2
  %result = insertvalue { i64, i64, ptr, ptr } %third, ptr %block, 3
  ret { i64, i64, ptr, ptr } %result
}
define internal i1 @ube.array.move(ptr %ctx, ptr %destination, ptr %source) {
entry:
  %same = icmp eq ptr %destination, %source
  br i1 %same, label %success, label %lock
lock:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  %destination.lock = call ptr @ube.array.lock.address(ptr %program, ptr %destination)
  %source.lock = call ptr @ube.array.lock.address(ptr %program, ptr %source)
  %ordered = icmp ult ptr %destination.lock, %source.lock
  %first = select i1 %ordered, ptr %destination, ptr %source
  %second = select i1 %ordered, ptr %source, ptr %destination
  %collision = icmp eq ptr %destination.lock, %source.lock
  call void @ube.array.lock(ptr %program, ptr %first)
  br i1 %collision, label %inspect, label %lock.second
lock.second:
  call void @ube.array.lock(ptr %program, ptr %second)
  br label %inspect
inspect:
  %source.upper.ptr = getelementptr i64, ptr %source, i64 1
  %source.data.ptr = getelementptr i64, ptr %source, i64 2
  %source.block.ptr = getelementptr i64, ptr %source, i64 3
  %lower = load atomic i64, ptr %source monotonic, align 8
  %upper = load atomic i64, ptr %source.upper.ptr monotonic, align 8
  %data = load ptr, ptr %source.data.ptr
  %block = load ptr, ptr %source.block.ptr
  %nonempty = icmp sge i64 %upper, %lower
  %inline = icmp eq ptr %block, null
  %invalid = and i1 %nonempty, %inline
  br i1 %invalid, label %reject, label %commit
reject:
  store atomic i64 5, ptr %ctx monotonic, align 8
  br label %unlock
commit:
  %destination.upper.ptr = getelementptr i64, ptr %destination, i64 1
  %destination.data.ptr = getelementptr i64, ptr %destination, i64 2
  %destination.block.ptr = getelementptr i64, ptr %destination, i64 3
  %old = load ptr, ptr %destination.block.ptr
  store atomic i64 %lower, ptr %destination monotonic, align 8
  store atomic i64 %upper, ptr %destination.upper.ptr monotonic, align 8
  store ptr %data, ptr %destination.data.ptr
  store ptr %block, ptr %destination.block.ptr
  store atomic i64 0, ptr %source monotonic, align 8
  store atomic i64 -1, ptr %source.upper.ptr monotonic, align 8
  store ptr null, ptr %source.data.ptr
  store ptr null, ptr %source.block.ptr
  call void @ube.block.drop(ptr %ctx, ptr %old)
  br label %unlock
unlock:
  %result = phi i1 [ false, %reject ], [ true, %commit ]
  br i1 %collision, label %unlock.first, label %unlock.second
unlock.second:
  call void @ube.array.unlock(ptr %program, ptr %second)
  br label %unlock.first
unlock.first:
  call void @ube.array.unlock(ptr %program, ptr %first)
  call void @ube.program.storage.unlock(ptr %program)
  ret i1 %result
success:
  ret i1 true
}
define internal i64 @ube.array.length(ptr %ctx, ptr %array) {
entry:
  %snapshot = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %array)
  %lower = extractvalue { i64, i64, ptr, ptr } %snapshot, 0
  %upper = extractvalue { i64, i64, ptr, ptr } %snapshot, 1
  %block = extractvalue { i64, i64, ptr, ptr } %snapshot, 3
  %distance = sub i64 %upper, %lower
  %length = add i64 %distance, 1
  call void @ube.block.drop(ptr %ctx, ptr %block)
  ret i64 %length
}
define internal i1 @ube.memory.collect(ptr %ctx) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  %pending = getelementptr %ube.program, ptr %program, i32 0, i32 12
  %retired = load atomic i64, ptr %pending acquire, align 8
  %needed = icmp ne i64 %retired, 0
  br i1 %needed, label %collect, label %idle
idle:
  ret i1 false
collect:
  call void @ube.program.storage.lock(ptr %program)
  %worked = call i1 @ube.memory.collect.locked(ptr %ctx)
  call void @ube.program.storage.unlock(ptr %program)
  ret i1 %worked
}
define internal ptr @ube.memory.new(ptr %ctx, i64 %count, i64 %stride) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  %block = call ptr @ube.memory.new.locked(ptr %ctx, i64 %count, i64 %stride)
  call void @ube.program.storage.unlock(ptr %program)
  %allocated = icmp ne ptr %block, null
  br i1 %allocated, label %done, label %recover
recover:
  %collected = call {i1,i64} @ube.managed.collect(ptr %ctx, i64 0)
  call void @ube.program.storage.lock(ptr %program)
  %retry = call ptr @ube.memory.new.locked(ptr %ctx, i64 %count, i64 %stride)
  call void @ube.program.storage.unlock(ptr %program)
  ret ptr %retry
done:
  ret ptr %block
}
define internal { i1, i64 } @ube.memory.copybytes(ptr %ctx, ptr %arg.0, i64 %arg.1, ptr %arg.2, i64 %arg.3, i64 %arg.4) {
entry:
  %program = call ptr @ube.thread.program(ptr %ctx)
  call void @ube.program.storage.lock(ptr %program)
  %source.lower = load atomic i64, ptr %arg.0 monotonic, align 8
  %source.upper.ptr = getelementptr i64, ptr %arg.0, i64 1
  %source.upper = load atomic i64, ptr %source.upper.ptr monotonic, align 8
  %source.distance = sub i64 %source.upper, %source.lower
  %source.length = add i64 %source.distance, 1
  %err = getelementptr %ube.thread, ptr %ctx, i32 0, i32 0
  %count.invalid = icmp slt i64 %arg.4, 0
  br i1 %count.invalid, label %argument.fail, label %span.starts
span.starts:
  %destination.lower = load atomic i64, ptr %arg.2 monotonic, align 8
  %destination.upper.ptr = getelementptr i64, ptr %arg.2, i64 1
  %destination.upper = load atomic i64, ptr %destination.upper.ptr monotonic, align 8
  %destination.distance = sub i64 %destination.upper, %destination.lower
  %destination.length = add i64 %destination.distance, 1
  %source.negative = icmp slt i64 %arg.1, 0
  %destination.negative = icmp slt i64 %arg.3, 0
  %source.past = icmp sgt i64 %arg.1, %source.length
  %destination.past = icmp sgt i64 %arg.3, %destination.length
  %negative = or i1 %source.negative, %destination.negative
  %past = or i1 %source.past, %destination.past
  %start.invalid = or i1 %negative, %past
  br i1 %start.invalid, label %span.fail, label %span.count
span.count:
  %source.remaining = sub i64 %source.length, %arg.1
  %destination.remaining = sub i64 %destination.length, %arg.3
  %source.short = icmp sgt i64 %arg.4, %source.remaining
  %destination.short = icmp sgt i64 %arg.4, %destination.remaining
  %span.invalid = or i1 %source.short, %destination.short
  br i1 %span.invalid, label %span.fail, label %copy.test
copy.test:
  %empty = icmp eq i64 %arg.4, 0
  br i1 %empty, label %copy.done, label %copy.choose
copy.choose:
  %source.data.ptr = getelementptr i64, ptr %arg.0, i64 2
  %source.data = load ptr, ptr %source.data.ptr
  %destination.data.ptr = getelementptr i64, ptr %arg.2, i64 2
  %destination.data = load ptr, ptr %destination.data.ptr
  %same = icmp eq ptr %arg.0, %arg.2
  %later = icmp sgt i64 %arg.3, %arg.1
  %backward = and i1 %same, %later
  br i1 %backward, label %copy.backward, label %copy.forward
copy.forward:
  %forward.index = phi i64 [ 0, %copy.choose ], [ %forward.next, %copy.forward ]
  %forward.source.index = add i64 %arg.1, %forward.index
  %forward.destination.index = add i64 %arg.3, %forward.index
  %forward.source = getelementptr i64, ptr %source.data, i64 %forward.source.index
  %forward.destination = getelementptr i64, ptr %destination.data, i64 %forward.destination.index
  %forward.value = load atomic volatile i64, ptr %forward.source monotonic, align 8
  store atomic volatile i64 %forward.value, ptr %forward.destination monotonic, align 8
  %forward.next = add i64 %forward.index, 1
  %forward.more = icmp slt i64 %forward.next, %arg.4
  br i1 %forward.more, label %copy.forward, label %copy.done
copy.backward:
  %backward.remaining = phi i64 [ %arg.4, %copy.choose ], [ %backward.index, %copy.backward ]
  %backward.index = sub i64 %backward.remaining, 1
  %backward.source.index = add i64 %arg.1, %backward.index
  %backward.destination.index = add i64 %arg.3, %backward.index
  %backward.source = getelementptr i64, ptr %source.data, i64 %backward.source.index
  %backward.destination = getelementptr i64, ptr %destination.data, i64 %backward.destination.index
  %backward.value = load atomic volatile i64, ptr %backward.source monotonic, align 8
  store atomic volatile i64 %backward.value, ptr %backward.destination monotonic, align 8
  %backward.more = icmp ne i64 %backward.index, 0
  br i1 %backward.more, label %copy.backward, label %copy.done
argument.fail:
  store atomic i64 5, ptr %err monotonic, align 8
  call void @ube.program.storage.unlock(ptr %program)
  ret { i1, i64 } { i1 true, i64 0 }
span.fail:
  store atomic i64 9, ptr %err monotonic, align 8
  call void @ube.program.storage.unlock(ptr %program)
  ret { i1, i64 } { i1 true, i64 0 }
copy.done:
  call void @ube.program.storage.unlock(ptr %program)
  ret { i1, i64 } { i1 true, i64 -1 }
}
