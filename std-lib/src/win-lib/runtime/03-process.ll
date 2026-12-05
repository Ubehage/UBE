%ube.process = type { ptr, ptr, ptr, ptr, ptr, i64, i64, i64, i64 }
@ube.process.nullname = private constant [4 x i16] [i16 78, i16 85, i16 76, i16 0]
declare dllimport ptr @GetCurrentProcess()
declare dllimport i32 @DuplicateHandle(ptr, ptr, ptr, ptr, i32, i32, i32)
declare dllimport i32 @CreateProcessW(ptr, ptr, ptr, ptr, i32, i32, ptr, ptr, ptr, ptr)
declare dllimport i32 @InitializeProcThreadAttributeList(ptr, i32, i32, ptr)
declare dllimport i32 @UpdateProcThreadAttribute(ptr, i32, i64, ptr, i64, ptr, ptr)
declare dllimport void @DeleteProcThreadAttributeList(ptr)
declare dllimport ptr @CreateJobObjectW(ptr, ptr)
declare dllimport i32 @SetInformationJobObject(ptr, i32, ptr, i32)
declare dllimport i32 @AssignProcessToJobObject(ptr, ptr)
declare dllimport i32 @ResumeThread(ptr)
declare dllimport i32 @WaitForSingleObject(ptr, i32)
declare dllimport i32 @GetExitCodeProcess(ptr, ptr)
declare dllimport i32 @QueryInformationJobObject(ptr, i32, ptr, i32, ptr)
declare dllimport i32 @TerminateJobObject(ptr, i32)
declare dllimport i32 @TerminateProcess(ptr, i32)
declare dllimport void @Sleep(i32)
define i1 @ube.target.process.duplicate(ptr %source, ptr %output) {
entry:
  %self = call ptr @GetCurrentProcess()
  %result = call i32 @DuplicateHandle(ptr %self, ptr %source, ptr %self, ptr %output, i32 0, i32 1, i32 2)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define ptr @ube.target.process.nullinput() {
entry:
  %security = alloca { i32, ptr, i32 }, align 8
  %descriptor = getelementptr { i32, ptr, i32 }, ptr %security, i32 0, i32 1
  %inherit = getelementptr { i32, ptr, i32 }, ptr %security, i32 0, i32 2
  store i32 24, ptr %security
  store ptr null, ptr %descriptor
  store i32 1, ptr %inherit
  %result = call ptr @CreateFileW(ptr @ube.process.nullname, i32 -2147483648, i32 3, ptr %security, i32 3, i32 128, ptr null)
  ret ptr %result
}
define ptr @ube.target.process.job() {
entry:
  %result = call ptr @CreateJobObjectW(ptr null, ptr null)
  ret ptr %result
}
define i1 @ube.target.process.limit(ptr %job, ptr %information) {
entry:
  %result = call i32 @SetInformationJobObject(ptr %job, i32 9, ptr %information, i32 144)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define i1 @ube.target.process.attributes(ptr %list, ptr %size) {
entry:
  %result = call i32 @InitializeProcThreadAttributeList(ptr %list, i32 1, i32 0, ptr %size)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define i1 @ube.target.process.handles(ptr %list, ptr %handles) {
entry:
  %result = call i32 @UpdateProcThreadAttribute(ptr %list, i32 0, i64 131074, ptr %handles, i64 16, ptr null, ptr null)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define void @ube.target.process.deleteattributes(ptr %list) {
entry:
  call void @DeleteProcThreadAttributeList(ptr %list)
  ret void
}
define i1 @ube.target.process.create(ptr %app, ptr %command, ptr %directory, ptr %startup, ptr %information) {
entry:
  %result = call i32 @CreateProcessW(ptr %app, ptr %command, ptr null, ptr null, i32 1, i32 134742020, ptr null, ptr %directory, ptr %startup, ptr %information)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define i1 @ube.target.process.assign(ptr %job, ptr %process) {
entry:
  %result = call i32 @AssignProcessToJobObject(ptr %job, ptr %process)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define i1 @ube.target.process.resume(ptr %thread) {
entry:
  %result = call i32 @ResumeThread(ptr %thread)
  %ok = icmp ne i32 %result, -1
  ret i1 %ok
}
define i32 @ube.target.process.wait(ptr %process, i32 %milliseconds) {
entry:
  %result = call i32 @WaitForSingleObject(ptr %process, i32 %milliseconds)
  ret i32 %result
}
define i1 @ube.target.process.exit(ptr %process, ptr %code) {
entry:
  %result = call i32 @GetExitCodeProcess(ptr %process, ptr %code)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define i1 @ube.target.process.accounting(ptr %job, ptr %information) {
entry:
  %result = call i32 @QueryInformationJobObject(ptr %job, i32 1, ptr %information, i32 48, ptr null)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define i1 @ube.target.process.terminatejob(ptr %job) {
entry:
  %result = call i32 @TerminateJobObject(ptr %job, i32 1)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define i1 @ube.target.process.terminate(ptr %process) {
entry:
  %result = call i32 @TerminateProcess(ptr %process, i32 1)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define i1 @ube.target.process.close(ptr %handle) {
entry:
  %result = call i32 @CloseHandle(ptr %handle)
  %ok = icmp ne i32 %result, 0
  ret i1 %ok
}
define void @ube.target.process.sleep(i32 %milliseconds) {
entry:
  call void @Sleep(i32 %milliseconds)
  ret void
}
define internal void @ube.process.zero(ptr %storage, i64 %length) {
entry:
  br label %clear
clear:
  %index = phi i64 [0, %entry], [%next, %clear]
  %cell = getelementptr i8, ptr %storage, i64 %index
  store volatile i8 0, ptr %cell
  %next = add i64 %index, 1
  %more = icmp ult i64 %next, %length
  br i1 %more, label %clear, label %done
done:
  ret void
}
define internal ptr @ube.process.acquire(ptr %ctx, i64 %token, ptr %failure) {
entry:
  %slot = call ptr @ube.resource.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %slot, null
  br i1 %missing, label %failed, label %kind
kind:
  %kind.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 3
  %actual = load atomic i64, ptr %kind.ptr monotonic, align 8
  %correct = icmp eq i64 %actual, 4
  br i1 %correct, label %done, label %wrong
wrong:
  call void @ube.resource.unlock(ptr %slot)
  %status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 9, i64 5)
  ret ptr null
done:
  ret ptr %slot
failed:
  ret ptr null
}
define internal ptr @ube.process.state(ptr %slot) {
entry:
  %scratch.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 2
  %block = load ptr, ptr %scratch.ptr
  %state = getelementptr %ube.block, ptr %block, i64 1
  ret ptr %state
}
define internal i32 @ube.process.command(ptr %array, ptr %packed, ptr %wide) {
entry:
  %lower = load atomic i64, ptr %array monotonic, align 8
  %upper.ptr = getelementptr i64, ptr %array, i64 1
  %upper = load atomic i64, ptr %upper.ptr monotonic, align 8
  %distance = sub i64 %upper, %lower
  %length = add i64 %distance, 1
  %empty = icmp eq i64 %length, 0
  %large = icmp ugt i64 %length, 131072
  %invalid = or i1 %empty, %large
  br i1 %invalid, label %failed, label %prepare
prepare:
  %data.ptr = getelementptr i64, ptr %array, i64 2
  %data = load ptr, ptr %data.ptr
  br label %copy
copy:
  %index = phi i64 [0, %prepare], [%next, %more]
  %source = getelementptr i64, ptr %data, i64 %index
  %value = load atomic i64, ptr %source monotonic, align 8
  %nul = icmp eq i64 %value, 0
  br i1 %nul, label %failed, label %pack
pack:
  %byte = trunc i64 %value to i8
  %destination = getelementptr i8, ptr %packed, i64 %index
  store volatile i8 %byte, ptr %destination
  br label %more
more:
  %next = add i64 %index, 1
  %remaining = icmp ult i64 %next, %length
  br i1 %remaining, label %copy, label %convert
convert:
  %bytes = trunc i64 %length to i32
  %units = call i32 @ube.target.file.utf8(ptr %packed, i32 %bytes, ptr %wide, i32 32766)
  %valid = icmp sgt i32 %units, 0
  br i1 %valid, label %finish, label %failed
finish:
  %units64 = zext i32 %units to i64
  %end = getelementptr i16, ptr %wide, i64 %units64
  store i16 0, ptr %end
  ret i32 %units
failed:
  ret i32 -1
}
define internal i64 @ube.process.active(ptr %state) {
entry:
  %information = alloca [48 x i8], align 8
  %attached.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 8
  %attached = load atomic i64, ptr %attached.ptr monotonic, align 8
  %contained = icmp ne i64 %attached, 0
  br i1 %contained, label %query, label %unattached
query:
  %job = load ptr, ptr %state
  %ok = call i1 @ube.target.process.accounting(ptr %job, ptr %information)
  br i1 %ok, label %count, label %failed
count:
  %active.ptr = getelementptr i8, ptr %information, i64 40
  %active32 = load i32, ptr %active.ptr
  %active = zext i32 %active32 to i64
  ret i64 %active
unattached:
  %process.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 1
  %process = load ptr, ptr %process.ptr
  %exists = icmp ne ptr %process, null
  %exited.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 6
  %exited = load atomic i64, ptr %exited.ptr monotonic, align 8
  %live = icmp eq i64 %exited, 0
  %running = and i1 %exists, %live
  %result = zext i1 %running to i64
  ret i64 %result
failed:
  ret i64 -1
}
define internal i32 @ube.process.observe(ptr %state, i32 %milliseconds) {
entry:
  %native.exit = alloca i32, align 4
  %exit.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 5
  %exited.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 6
  %exited = load atomic i64, ptr %exited.ptr monotonic, align 8
  %cached = icmp ne i64 %exited, 0
  br i1 %cached, label %query, label %process
process:
  %process.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 1
  %handle = load ptr, ptr %process.ptr
  %missing = icmp eq ptr %handle, null
  br i1 %missing, label %not.created, label %wait
not.created:
  store atomic i64 1, ptr %exit.ptr monotonic, align 8
  store atomic i64 1, ptr %exited.ptr monotonic, align 8
  br label %query
wait:
  %result = call i32 @ube.target.process.wait(ptr %handle, i32 %milliseconds)
  %done = icmp eq i32 %result, 0
  br i1 %done, label %read.exit, label %timeout
timeout:
  %pending = icmp eq i32 %result, 258
  br i1 %pending, label %query, label %failed
read.exit:
  %read = call i1 @ube.target.process.exit(ptr %handle, ptr %native.exit)
  br i1 %read, label %cache, label %failed
cache:
  %code32 = load i32, ptr %native.exit
  %code = sext i32 %code32 to i64
  store atomic i64 %code, ptr %exit.ptr monotonic, align 8
  store atomic i64 1, ptr %exited.ptr monotonic, align 8
  br label %query
query:
  %active = call i64 @ube.process.active(ptr %state)
  %bad.query = icmp slt i64 %active, 0
  br i1 %bad.query, label %failed, label %pause.check
pause.check:
  %nonempty = icmp ne i64 %active, 0
  %positive.wait = icmp ugt i32 %milliseconds, 0
  %wait.descendants = and i1 %cached, %nonempty
  %pause = and i1 %wait.descendants, %positive.wait
  br i1 %pause, label %sleep, label %finish
sleep:
  call void @ube.target.process.sleep(i32 %milliseconds)
  %after = call i64 @ube.process.active(ptr %state)
  %bad.after = icmp slt i64 %after, 0
  br i1 %bad.after, label %failed, label %finish
finish:
  %current = phi i64 [%active, %pause.check], [%after, %sleep]
  %root.state = load atomic i64, ptr %exited.ptr monotonic, align 8
  %root.done = icmp ne i64 %root.state, 0
  %empty = icmp eq i64 %current, 0
  %complete = and i1 %root.done, %empty
  %value = zext i1 %complete to i32
  ret i32 %value
failed:
  ret i32 -1
}
define internal i1 @ube.process.start.pinned(ptr %ctx, ptr %app, ptr %command, ptr %directory, i64 %log.token, ptr %token.out, ptr %failure) {
entry:
  %attribute.size = alloca i64, align 8
  %attribute.live = alloca i1, align 1
  %inherited = alloca [2 x ptr], align 8
  store i1 false, ptr %attribute.live
  %same = icmp eq ptr %token.out, %failure
  %null.token = icmp eq ptr %token.out, null
  %null.failure = icmp eq ptr %failure, null
  %a = call i1 @ube.file.overlaps(ptr %app, ptr %token.out)
  %b = call i1 @ube.file.overlaps(ptr %app, ptr %failure)
  %c = call i1 @ube.file.overlaps(ptr %command, ptr %token.out)
  %d = call i1 @ube.file.overlaps(ptr %command, ptr %failure)
  %e = call i1 @ube.file.overlaps(ptr %directory, ptr %token.out)
  %f = call i1 @ube.file.overlaps(ptr %directory, ptr %failure)
  %ab = or i1 %a, %b
  %cd = or i1 %c, %d
  %ef = or i1 %e, %f
  %abcd = or i1 %ab, %cd
  %overlap = or i1 %abcd, %ef
  %nulls = or i1 %null.token, %null.failure
  %bad.scalar = or i1 %same, %nulls
  %bad = or i1 %bad.scalar, %overlap
  br i1 %bad, label %alias.fail, label %validate
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
validate:
  store atomic i64 0, ptr %failure monotonic, align 8
  %old = load atomic i64, ptr %token.out monotonic, align 8
  %available = icmp eq i64 %old, 0
  br i1 %available, label %reserve, label %request.fail
reserve:
  %slot = call ptr @ube.resource.reserve(ptr %ctx)
  %no.slot = icmp eq ptr %slot, null
  br i1 %no.slot, label %memory.fail, label %allocate
allocate:
  %block = call ptr @ube.memory.new(ptr %ctx, i64 27280, i64 1)
  %no.block = icmp eq ptr %block, null
  br i1 %no.block, label %empty.release, label %prepare
empty.release:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  br label %memory.fail
prepare:
  %scratch.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 2
  store ptr %block, ptr %scratch.ptr
  %state = getelementptr %ube.block, ptr %block, i64 1
  call void @ube.process.zero(ptr %state, i64 72)
  %wide.app = getelementptr i8, ptr %state, i64 128
  %wide.directory = getelementptr i8, ptr %state, i64 8448
  %wide.command = getelementptr i8, ptr %state, i64 16896
  %packed = getelementptr i8, ptr %state, i64 82688
  %startup = getelementptr i8, ptr %state, i64 213760
  %information = getelementptr i8, ptr %state, i64 213872
  %job.information = getelementptr i8, ptr %state, i64 213896
  %attributes = getelementptr i8, ptr %state, i64 214144
  %app.length = call i32 @ube.path.decode(ptr %app, ptr %packed, ptr %wide.app)
  %app.valid = icmp sgt i32 %app.length, 0
  br i1 %app.valid, label %directory.decode, label %invalid.private
directory.decode:
  %directory.length = call i32 @ube.path.decode(ptr %directory, ptr %packed, ptr %wide.directory)
  %directory.valid = icmp sgt i32 %directory.length, 0
  br i1 %directory.valid, label %command.decode, label %invalid.private
command.decode:
  %command.length = call i32 @ube.process.command(ptr %command, ptr %packed, ptr %wide.command)
  %command.valid = icmp sgt i32 %command.length, 0
  br i1 %command.valid, label %identity, label %invalid.private
identity:
  %token = call i64 @ube.resource.token()
  %valid.token = icmp ne i64 %token, 0
  br i1 %valid.token, label %publish, label %exhausted.private
publish:
  %kind.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 3
  %handle.ptr = getelementptr %ube.resource, ptr %slot, i32 0, i32 1
  store ptr null, ptr %handle.ptr
  store atomic i64 4, ptr %kind.ptr monotonic, align 8
  store atomic i64 %token, ptr %slot release, align 8
  store atomic i64 %token, ptr %token.out monotonic, align 8
  %process.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 1
  %thread.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 2
  %input.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 3
  %log.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 4
  %started.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 7
  %attached.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 8
  call void @ube.managed.safe(ptr %ctx)
  %job = call ptr @ube.target.process.job()
  call void @ube.managed.enter(ptr %ctx)
  store ptr %job, ptr %state
  %job.failed = icmp eq ptr %job, null
  br i1 %job.failed, label %io.fail, label %job.limit
job.limit:
  call void @ube.process.zero(ptr %job.information, i64 144)
  %limit.flags = getelementptr i8, ptr %job.information, i64 16
  store i32 8192, ptr %limit.flags
  call void @ube.managed.safe(ptr %ctx)
  %limited = call i1 @ube.target.process.limit(ptr %job, ptr %job.information)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %limited, label %input, label %io.fail
input:
  call void @ube.managed.safe(ptr %ctx)
  %input.handle = call ptr @ube.target.process.nullinput()
  call void @ube.managed.enter(ptr %ctx)
  %invalid.input = icmp eq ptr %input.handle, inttoptr (i64 -1 to ptr)
  %null.input = icmp eq ptr %input.handle, null
  %bad.input = or i1 %invalid.input, %null.input
  br i1 %bad.input, label %io.fail, label %input.owned
input.owned:
  store ptr %input.handle, ptr %input.ptr
  %log.slot = call ptr @ube.resource.acquire(ptr %ctx, i64 %log.token, ptr %failure)
  %no.log = icmp eq ptr %log.slot, null
  br i1 %no.log, label %retain.failure, label %log.kind
log.kind:
  %log.kind.ptr = getelementptr %ube.resource, ptr %log.slot, i32 0, i32 3
  %log.mode = load atomic i64, ptr %log.kind.ptr monotonic, align 8
  %writable = icmp eq i64 %log.mode, 2
  br i1 %writable, label %duplicate, label %wrong.log
wrong.log:
  call void @ube.resource.unlock(ptr %log.slot)
  %wrong.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 9, i64 5)
  br label %retain.failure
duplicate:
  %log.handle.ptr = getelementptr %ube.resource, ptr %log.slot, i32 0, i32 1
  %log.handle = load ptr, ptr %log.handle.ptr
  call void @ube.managed.safe(ptr %ctx)
  %duplicated = call i1 @ube.target.process.duplicate(ptr %log.handle, ptr %log.ptr)
  call void @ube.managed.enter(ptr %ctx)
  call void @ube.resource.unlock(ptr %log.slot)
  br i1 %duplicated, label %attribute.measure, label %io.fail
attribute.measure:
  store atomic i64 0, ptr %attribute.size monotonic, align 8
  call void @ube.managed.safe(ptr %ctx)
  %measurement = call i1 @ube.target.process.attributes(ptr null, ptr %attribute.size)
  call void @ube.managed.enter(ptr %ctx)
  %size = load atomic i64, ptr %attribute.size monotonic, align 8
  %positive = icmp ugt i64 %size, 0
  %bounded = icmp ule i64 %size, 4096
  %valid.size = and i1 %positive, %bounded
  %expected.failure = xor i1 %measurement, true
  %measured = and i1 %valid.size, %expected.failure
  br i1 %measured, label %attribute.initialize, label %io.fail
attribute.initialize:
  call void @ube.managed.safe(ptr %ctx)
  %initialized = call i1 @ube.target.process.attributes(ptr %attributes, ptr %attribute.size)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %initialized, label %attribute.values, label %io.fail
attribute.values:
  store i1 true, ptr %attribute.live
  %private.log = load ptr, ptr %log.ptr
  %second.handle = getelementptr ptr, ptr %inherited, i64 1
  store ptr %input.handle, ptr %inherited
  store ptr %private.log, ptr %second.handle
  call void @ube.managed.safe(ptr %ctx)
  %listed = call i1 @ube.target.process.handles(ptr %attributes, ptr %inherited)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %listed, label %startup.prepare, label %io.fail
startup.prepare:
  call void @ube.process.zero(ptr %startup, i64 112)
  call void @ube.process.zero(ptr %information, i64 24)
  store i32 112, ptr %startup
  %flags = getelementptr i8, ptr %startup, i64 60
  %stdin = getelementptr i8, ptr %startup, i64 80
  %stdout = getelementptr i8, ptr %startup, i64 88
  %stderr = getelementptr i8, ptr %startup, i64 96
  %list = getelementptr i8, ptr %startup, i64 104
  store i32 257, ptr %flags
  store ptr %input.handle, ptr %stdin
  store ptr %private.log, ptr %stdout
  store ptr %private.log, ptr %stderr
  store ptr %attributes, ptr %list
  call void @ube.managed.safe(ptr %ctx)
  %created = call i1 @ube.target.process.create(ptr %wide.app, ptr %wide.command, ptr %wide.directory, ptr %startup, ptr %information)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %created, label %created.owned, label %io.fail
created.owned:
  %native.process = load ptr, ptr %information
  %native.thread.ptr = getelementptr i8, ptr %information, i64 8
  %native.thread = load ptr, ptr %native.thread.ptr
  store ptr %native.process, ptr %process.ptr
  store ptr %native.thread, ptr %thread.ptr
  call void @ube.managed.safe(ptr %ctx)
  %assigned = call i1 @ube.target.process.assign(ptr %job, ptr %native.process)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %assigned, label %contained, label %io.fail
contained:
  store atomic i64 1, ptr %attached.ptr monotonic, align 8
  call void @ube.managed.safe(ptr %ctx)
  %resumed = call i1 @ube.target.process.resume(ptr %native.thread)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %resumed, label %started, label %io.fail
started:
  store atomic i64 1, ptr %started.ptr monotonic, align 8
  call void @ube.managed.safe(ptr %ctx)
  call void @ube.target.process.deleteattributes(ptr %attributes)
  call void @ube.managed.enter(ptr %ctx)
  store i1 false, ptr %attribute.live
  call void @ube.resource.unlock(ptr %slot)
  ret i1 true
io.fail:
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  br label %retain.failure
retain.failure:
  %live = load i1, ptr %attribute.live
  br i1 %live, label %delete.attributes, label %unlock
delete.attributes:
  call void @ube.managed.safe(ptr %ctx)
  call void @ube.target.process.deleteattributes(ptr %attributes)
  call void @ube.managed.enter(ptr %ctx)
  br label %unlock
unlock:
  call void @ube.resource.unlock(ptr %slot)
  ret i1 false
invalid.private:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  br label %request.fail
exhausted.private:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  br label %memory.fail
request.fail:
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
memory.fail:
  %memory.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 3, i64 7)
  ret i1 false
}
define internal i1 @ube.process.start(ptr %ctx, ptr %app, ptr %command, ptr %directory, i64 %log.token, ptr %token.out, ptr %failure) {
entry:
  %descriptor.app = alloca { i64, i64, ptr, ptr }, align 8
  %descriptor.command = alloca { i64, i64, ptr, ptr }, align 8
  %descriptor.directory = alloca { i64, i64, ptr, ptr }, align 8
  %alias.0 = call i1 @ube.array.descriptor.overlaps(ptr %app, ptr %token.out)
  %alias.1 = call i1 @ube.array.descriptor.overlaps(ptr %app, ptr %failure)
  %alias.2 = call i1 @ube.array.descriptor.overlaps(ptr %command, ptr %token.out)
  %alias.3 = call i1 @ube.array.descriptor.overlaps(ptr %command, ptr %failure)
  %alias.4 = call i1 @ube.array.descriptor.overlaps(ptr %directory, ptr %token.out)
  %alias.5 = call i1 @ube.array.descriptor.overlaps(ptr %directory, ptr %failure)
  %aliases.1 = or i1 %alias.0, %alias.1
  %aliases.2 = or i1 %aliases.1, %alias.2
  %aliases.3 = or i1 %aliases.2, %alias.3
  %aliases.4 = or i1 %aliases.3, %alias.4
  %aliases.5 = or i1 %aliases.4, %alias.5
  br i1 %aliases.5, label %alias.fail, label %pin
alias.fail:
  %rejected = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
pin:
  %snapshot.app = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %app)
  store { i64, i64, ptr, ptr } %snapshot.app, ptr %descriptor.app
  %pin.app = extractvalue { i64, i64, ptr, ptr } %snapshot.app, 3
  %snapshot.command = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %command)
  store { i64, i64, ptr, ptr } %snapshot.command, ptr %descriptor.command
  %pin.command = extractvalue { i64, i64, ptr, ptr } %snapshot.command, 3
  %same.command.app = icmp eq ptr %command, %app
  %selected.command.app = select i1 %same.command.app, ptr %descriptor.app, ptr %descriptor.command
  %snapshot.directory = call { i64, i64, ptr, ptr } @ube.array.snapshot(ptr %ctx, ptr %directory)
  store { i64, i64, ptr, ptr } %snapshot.directory, ptr %descriptor.directory
  %pin.directory = extractvalue { i64, i64, ptr, ptr } %snapshot.directory, 3
  %same.directory.app = icmp eq ptr %directory, %app
  %selected.directory.app = select i1 %same.directory.app, ptr %descriptor.app, ptr %descriptor.directory
  %same.directory.command = icmp eq ptr %directory, %command
  %selected.directory.command = select i1 %same.directory.command, ptr %selected.command.app, ptr %selected.directory.app
  %accepted = call i1 @ube.process.start.pinned(ptr %ctx, ptr %descriptor.app, ptr %selected.command.app, ptr %selected.directory.command, i64 %log.token, ptr %token.out, ptr %failure)
  call void @ube.block.drop(ptr %ctx, ptr %pin.app)
  call void @ube.block.drop(ptr %ctx, ptr %pin.command)
  call void @ube.block.drop(ptr %ctx, ptr %pin.directory)
  ret i1 %accepted
}
define internal i1 @ube.process.wait(ptr %ctx, i64 %token, i64 %milliseconds, ptr %state.out, ptr %exit.out, ptr %failure) {
entry:
  %same.a = icmp eq ptr %state.out, %exit.out
  %same.b = icmp eq ptr %state.out, %failure
  %same.c = icmp eq ptr %exit.out, %failure
  %null.a = icmp eq ptr %state.out, null
  %null.b = icmp eq ptr %exit.out, null
  %null.c = icmp eq ptr %failure, null
  %same.ab = or i1 %same.a, %same.b
  %same = or i1 %same.ab, %same.c
  %null.ab = or i1 %null.a, %null.b
  %nulls = or i1 %null.ab, %null.c
  %bad = or i1 %same, %nulls
  br i1 %bad, label %alias.fail, label %validate
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
validate:
  store atomic i64 0, ptr %failure monotonic, align 8
  %excessive = icmp ugt i64 %milliseconds, 5000
  br i1 %excessive, label %request.fail, label %lookup
lookup:
  %slot = call ptr @ube.process.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %slot, null
  br i1 %missing, label %failed, label %observe
observe:
  %state = call ptr @ube.process.state(ptr %slot)
  %timeout = trunc i64 %milliseconds to i32
  call void @ube.managed.safe(ptr %ctx)
  %observation = call i32 @ube.process.observe(ptr %state, i32 %timeout)
  call void @ube.managed.enter(ptr %ctx)
  %bad.observation = icmp slt i32 %observation, 0
  br i1 %bad.observation, label %io.fail, label %publish
publish:
  %value = zext i32 %observation to i64
  store atomic i64 %value, ptr %state.out monotonic, align 8
  %finished = icmp eq i32 %observation, 1
  br i1 %finished, label %publish.exit, label %success
publish.exit:
  %exit.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 5
  %code = load atomic i64, ptr %exit.ptr monotonic, align 8
  store atomic i64 %code, ptr %exit.out monotonic, align 8
  br label %success
success:
  call void @ube.resource.unlock(ptr %slot)
  ret i1 true
io.fail:
  call void @ube.resource.unlock(ptr %slot)
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
request.fail:
  %request.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 1, i64 5)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.process.terminate(ptr %ctx, i64 %token, ptr %failure) {
entry:
  %null = icmp eq ptr %failure, null
  br i1 %null, label %alias.fail, label %lookup
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
lookup:
  store atomic i64 0, ptr %failure monotonic, align 8
  %slot = call ptr @ube.process.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %slot, null
  br i1 %missing, label %failed, label %inspect
inspect:
  %state = call ptr @ube.process.state(ptr %slot)
  call void @ube.managed.safe(ptr %ctx)
  %observation = call i32 @ube.process.observe(ptr %state, i32 0)
  call void @ube.managed.enter(ptr %ctx)
  %complete = icmp eq i32 %observation, 1
  br i1 %complete, label %success, label %kind
kind:
  %attached.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 8
  %attached = load atomic i64, ptr %attached.ptr monotonic, align 8
  %contained = icmp ne i64 %attached, 0
  br i1 %contained, label %job, label %process
job:
  %job.handle = load ptr, ptr %state
  call void @ube.managed.safe(ptr %ctx)
  %job.stopped = call i1 @ube.target.process.terminatejob(ptr %job.handle)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %job.stopped, label %success, label %io.fail
process:
  %process.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 1
  %process.handle = load ptr, ptr %process.ptr
  %exists = icmp ne ptr %process.handle, null
  br i1 %exists, label %stop, label %success
stop:
  call void @ube.managed.safe(ptr %ctx)
  %stopped = call i1 @ube.target.process.terminate(ptr %process.handle)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %stopped, label %success, label %io.fail
success:
  call void @ube.resource.unlock(ptr %slot)
  ret i1 true
io.fail:
  call void @ube.resource.unlock(ptr %slot)
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
failed:
  ret i1 false
}
define internal i1 @ube.process.close(ptr %ctx, ptr %token.out, ptr %failure) {
entry:
  %same = icmp eq ptr %token.out, %failure
  %null.token = icmp eq ptr %token.out, null
  %null.failure = icmp eq ptr %failure, null
  %nulls = or i1 %null.token, %null.failure
  %bad = or i1 %same, %nulls
  br i1 %bad, label %alias.fail, label %lookup
alias.fail:
  %alias.status = call i1 @ube.file.aliasfail(ptr %ctx)
  ret i1 false
lookup:
  store atomic i64 0, ptr %failure monotonic, align 8
  %token = load atomic i64, ptr %token.out monotonic, align 8
  %empty = icmp eq i64 %token, 0
  br i1 %empty, label %success, label %acquire
acquire:
  %slot = call ptr @ube.process.acquire(ptr %ctx, i64 %token, ptr %failure)
  %missing = icmp eq ptr %slot, null
  br i1 %missing, label %failed, label %observe
observe:
  %state = call ptr @ube.process.state(ptr %slot)
  call void @ube.managed.safe(ptr %ctx)
  %observation = call i32 @ube.process.observe(ptr %state, i32 0)
  call void @ube.managed.enter(ptr %ctx)
  %bad.observation = icmp slt i32 %observation, 0
  br i1 %bad.observation, label %io.fail, label %ready
ready:
  %complete = icmp eq i32 %observation, 1
  br i1 %complete, label %release, label %busy
release:
  br label %handles
handles:
  %index = phi i64 [0, %release], [%next, %advance]
  %all = phi i1 [true, %release], [%accepted, %advance]
  %handle.ptr = getelementptr ptr, ptr %state, i64 %index
  %handle = load ptr, ptr %handle.ptr
  %present = icmp ne ptr %handle, null
  br i1 %present, label %close, label %advance
close:
  call void @ube.managed.safe(ptr %ctx)
  %closed = call i1 @ube.target.process.close(ptr %handle)
  call void @ube.managed.enter(ptr %ctx)
  br i1 %closed, label %clear, label %advance
clear:
  store ptr null, ptr %handle.ptr
  %is.job = icmp eq i64 %index, 0
  br i1 %is.job, label %detach, label %advance
detach:
  %attached.ptr = getelementptr %ube.process, ptr %state, i32 0, i32 8
  store atomic i64 0, ptr %attached.ptr monotonic, align 8
  br label %advance
advance:
  %current = phi i1 [true, %handles], [false, %close], [true, %clear], [true, %detach]
  %accepted = and i1 %all, %current
  %next = add i64 %index, 1
  %more = icmp ult i64 %next, 5
  br i1 %more, label %handles, label %finish
finish:
  br i1 %accepted, label %forget, label %close.fail
forget:
  call void @ube.resource.forget(ptr %ctx, ptr %slot)
  store atomic i64 0, ptr %token.out monotonic, align 8
  br label %success
busy:
  call void @ube.resource.unlock(ptr %slot)
  %busy.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 12, i64 5)
  ret i1 false
io.fail:
  call void @ube.resource.unlock(ptr %slot)
  %io.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 5, i64 57)
  ret i1 false
close.fail:
  call void @ube.resource.unlock(ptr %slot)
  %close.status = call i1 @ube.file.fail(ptr %ctx, ptr %failure, i64 7, i64 57)
  ret i1 false
success:
  ret i1 true
failed:
  ret i1 false
}
; Hosted startup validates a live named job before any UBE source initialization.
declare dllimport i32 @GetEnvironmentVariableW(ptr, ptr, i32)
declare dllimport ptr @OpenJobObjectW(i32, i32, ptr)
declare dllimport i32 @IsProcessInJob(ptr, ptr, ptr)
@ube.ide.session.variable = private constant [16 x i16] [i16 85, i16 66, i16 69, i16 95, i16 73, i16 68, i16 69, i16 95, i16 83, i16 69, i16 83, i16 83, i16 73, i16 79, i16 78, i16 0]
@ube.ide.session.prefix = private constant [14 x i16] [i16 76, i16 111, i16 99, i16 97, i16 108, i16 92, i16 85, i16 66, i16 69, i16 46, i16 73, i16 68, i16 69, i16 46]
@ube.ide.session.diagnostic = private constant [112 x i8] c"UBE: E_IDE_CONTEXT: this IDE-run executable requires a live UBE IDE session; rebuild for standalone execution.\0D\0A"
define i1 @ube.ide.session.check() {
entry:
  %name = alloca [47 x i16], align 2
  %member = alloca i32, align 4
  %limit.info = alloca [144 x i8], align 8
  %written = alloca i32, align 4
  %length = call i32 @GetEnvironmentVariableW(ptr @ube.ide.session.variable, ptr %name, i32 47)
  %exact = icmp eq i32 %length, 46
  br i1 %exact, label %character, label %failed
character:
  %index = phi i64 [ 0, %entry ], [ %next, %advance ]
  %address = getelementptr i16, ptr %name, i64 %index
  %value = load i16, ptr %address, align 2
  %is.prefix = icmp ult i64 %index, 14
  br i1 %is.prefix, label %prefix, label %hex
prefix:
  %expected.address = getelementptr i16, ptr @ube.ide.session.prefix, i64 %index
  %expected = load i16, ptr %expected.address, align 2
  %matches = icmp eq i16 %value, %expected
  br i1 %matches, label %advance, label %failed
hex:
  %digit.low = icmp uge i16 %value, 48
  %digit.high = icmp ule i16 %value, 57
  %digit = and i1 %digit.low, %digit.high
  %lower.low = icmp uge i16 %value, 97
  %lower.high = icmp ule i16 %value, 102
  %lower = and i1 %lower.low, %lower.high
  %upper.low = icmp uge i16 %value, 65
  %upper.high = icmp ule i16 %value, 70
  %upper = and i1 %upper.low, %upper.high
  %letter = or i1 %lower, %upper
  %valid = or i1 %digit, %letter
  br i1 %valid, label %advance, label %failed
advance:
  %next = add i64 %index, 1
  %done = icmp eq i64 %next, 46
  br i1 %done, label %open, label %character
open:
  %job = call ptr @OpenJobObjectW(i32 4, i32 0, ptr %name)
  %opened = icmp ne ptr %job, null
  br i1 %opened, label %membership, label %failed
membership:
  store i32 0, ptr %member, align 4
  %self = call ptr @GetCurrentProcess()
  %queried.member = call i32 @IsProcessInJob(ptr %self, ptr %job, ptr %member)
  %member.value = load i32, ptr %member, align 4
  %member.api.ok = icmp ne i32 %queried.member, 0
  %member.yes = icmp ne i32 %member.value, 0
  %member.ok = and i1 %member.api.ok, %member.yes
  br i1 %member.ok, label %limits, label %close
limits:
  %queried.limits = call i32 @QueryInformationJobObject(ptr %job, i32 9, ptr %limit.info, i32 144, ptr null)
  %limits.ok = icmp ne i32 %queried.limits, 0
  br i1 %limits.ok, label %flags, label %close
flags:
  %flags.address = getelementptr i8, ptr %limit.info, i64 16
  %flags.value = load i32, ptr %flags.address, align 4
  %kill.bit = and i32 %flags.value, 8192
  %kill = icmp ne i32 %kill.bit, 0
  %breakaway.bits = and i32 %flags.value, 6144
  %contained = icmp eq i32 %breakaway.bits, 0
  %flags.ok = and i1 %kill, %contained
  br label %close
close:
  %allowed = phi i1 [ false, %membership ], [ false, %limits ], [ %flags.ok, %flags ]
  %closed = call i32 @CloseHandle(ptr %job)
  %close.ok = icmp ne i32 %closed, 0
  %accepted = and i1 %allowed, %close.ok
  br i1 %accepted, label %success, label %failed
success:
  ret i1 true
failed:
  store i32 0, ptr %written, align 4
  %stderr = call ptr @GetStdHandle(i32 -12)
  %reported = call i32 @WriteFile(ptr %stderr, ptr @ube.ide.session.diagnostic, i32 112, ptr %written, ptr null)
  ret i1 false
}
; A procedure of a library is found at its first call and kept by its caller.
declare dllimport ptr @LoadLibraryW(ptr)
declare dllimport ptr @GetProcAddress(ptr, ptr)
define ptr @ube.target.library.entry(ptr %ctx, ptr %slot, ptr %library, ptr %name) {
entry:
  %known = load atomic ptr, ptr %slot monotonic, align 8
  %have = icmp ne ptr %known, null
  br i1 %have, label %done, label %load
load:
  %module = call ptr @LoadLibraryW(ptr %library)
  %loaded = icmp ne ptr %module, null
  br i1 %loaded, label %find, label %no.library
find:
  %found = call ptr @GetProcAddress(ptr %module, ptr %name)
  %exists = icmp ne ptr %found, null
  br i1 %exists, label %keep, label %no.entry
keep:
  store atomic ptr %found, ptr %slot monotonic, align 8
  br label %done
no.library:
  store atomic i64 53, ptr %ctx monotonic, align 8
  br label %done
no.entry:
  store atomic i64 453, ptr %ctx monotonic, align 8
  br label %done
done:
  %result = phi ptr [ %known, %entry ], [ %found, %keep ], [ null, %no.library ], [ null, %no.entry ]
  ret ptr %result
}
