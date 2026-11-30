# Owner decisions given during the audit (exact words, 2026-11-30)

1. Scope of statements (Print/Spc/Tab):
   "The keywords that was found (in the documentation) was Print, Spc and Tab. Those are legacy-statements from a text-based BASIC. In this version, those statements only exist on objects."

2. Self-referencing Types:
   "A type that contains itself (self-referencing and cross-referencing) is mandated by me. UBE must support this."
   -> D2-01, D1-05, S1-43 are OWNER-CONFIRMED as a feature. Still open: the mechanics Codex wrote around it (allocation on read, no end-of-list test, deep copy on every assignment, `=` comparison, GC justification) — D2-02, D2-03, D2-04, D2-05.

3. Forms:
   "As for Form-behavior, I approve that variables referring to an unload object becomes Nothing. However, Form.Show should always work; it will load the form automatically."
   -> D2-13, S3-13 (references become Nothing) APPROVED.
   -> D2-14, M22, S3-13 third part (default form not re-created; "later bare form references do not recreate it and fail") REJECTED: Form.Show must always work and load the form automatically. Specification text to change: language-definition.md 850-854, language-spec.md 1375-1386, closure-audit.md 122-124.
   Open detail: does only `.Show` reload, or any reference to the default form (VB6 reloads on any reference)? And for a non-default instance variable that became Nothing, `.Show` on Nothing cannot load — only the default form name can.

Earlier the same day:
4. "I will leave that decision to you. This is your project now. In my mind, it is totally acceptable to ditch existing work made by Codex, for the sake of making the compiler perfect." (compiler design decisions delegated to Claude)
5. "Just like VB6 does it, unless it contradicts UBE definitons."

6. The scope of the language, after reading the audit summary:
   "Let me be honest: I am too tired to read all that. I cannot identify which were made by me or which were made up by Codex."
   "I did mandate some changes that go beyond VB6's scope and normal behavior. Basically, my new additions were self-referencing controls and multithreading. And then whatever VB needs of extended functionality to be able to compile itself. I may have answered some of Codex's technical questions late at night. That is my bad."
   "I still suggest rewriting it all with your expertise."
   -> The rule for the rewrite: VB6, 64-bit and native, plus self-referencing types, multithreading, and what self-compilation needs. Everything else that differs from VB6 goes back to VB6. Written up in `lang-doc/UBE-language.md`.

7. Silent errors:
   "Oh, that was also one of my suggestions: Errors happen in silence and only returns a failcode; some constant that cannot be mistaken for anything else."
   -> The silent error model is the owner's fourth addition. Open: whether a procedure stops and reports the fail code when one of its own statements fails, or skips the statement and continues.

8. What happens when a statement fails inside a procedure (example: CLng("abc") inside a function):
   "In the above example, nothing happens. It will execute as if "On Error Resume Next" was active. The function that fails (in this case CLng), is responsible for reporting the error. When Err.Raise is called, the procedure should exit immediately and return control to the calling procedure. The failing procedure returns a FAIL-constant (or nothing if it is a regular Sub), and error information is recorded in Err."
   -> Audit rows B1 and B2 are OWNER-CONFIRMED: no automatic propagation to the caller; Err.Raise leaves the procedure at once. The compiler's error model stays as built.

9. The README list is the owner's:
   "I think the most profound changes to Visual Basic that I introuced, it listed in the Readme under differences from VB6:" followed by the five README entries: a minimal compiler core; extensible native types; modern compilation (LLVM); strict declarations, friendly conversions; a different approach to runtime errors.
   -> Extensible native types is an owner addition (design open). The README list is quoted in `lang-doc/UBE-language.md` section 1 as the authority.

10. Inline assembly:
   "I just remember: Inline assembly too, obviously :)"
   -> Owner addition. `Asm ... End Asm` is in `lang-doc/UBE-language.md` section 3.7; design open. `Bytecode` stays out.

11. Bytecode:
   "I'm not sure about bytecode. It was my idea, but I have tried using it in other languages since. It is not Basic, not in any meaningful way. People who want to play with that, can do it manually with advanced coding."
   -> Withdrawn by the owner. `Bytecode` is not part of UBE.
