# make-unicode-tables.pl: writes compiler/modUnicode.bas, the Unicode tables the compiler uses for names: which
# characters beyond ASCII are letters (which may start a name) and marks (which may follow a letter), and each
# letter's simple case folding. Run from the repository's root with the Perl that comes with Git for Windows:
#   perl tools/make-unicode-tables.pl
# The data is Perl's own Unicode database (Unicode 16.0 in Perl 5.42), read through Perl's public \p{} classes,
# lc and fc only. The module it writes is plain VB6 (CR LF, ASCII), so the compiler needs no system's tables.
use strict;
use warnings;
use feature qw(fc unicode_strings);

my $out = 'compiler/modUnicode.bas';
die "Run from the repository's root ($out not found).\n" unless -e $out || -d 'compiler';
my $version = Unicode::UCD->can('UnicodeVersion') ? Unicode::UCD::UnicodeVersion() : '';
if ($version eq '') {
  # Unicode::UCD is not always installed; the header of Perl's own table says the version.
  for my $dir (@INC) {
    my $file = "$dir/unicore/To/Cf.pl";
    next unless -e $file;
    open my $in, '<', $file or next;
    while (<$in>) { if (/Version (\d+\.\d+\.\d+)/) { $version = $1; last } }
    last if $version ne '';
  }
}
die "The Unicode version of this Perl was not found.\n" if $version eq '';

# Classes: 1 a letter (Lu, Ll, Lt, Lm, Lo), 2 a mark (Mn, Mc), 0 anything else; from U+0080 up, as an
# inversion list: each entry is where a run of one class starts.
my @classes;
my $previous = -1;
for my $code (0x80 .. 0x10FFFF) {
  my $class = 0;
  if ($code < 0xD800 || $code > 0xDFFF) {
    my $char = chr($code);
    if ($char =~ /\p{L}/) { $class = 1 } elsif ($char =~ /[\p{Mn}\p{Mc}]/) { $class = 2 }
  }
  if ($class != $previous) { push @classes, [$code, $class]; $previous = $class }
}

# Simple case folding: fc when it gives one character; else (sharp s U+00DF, U+0130 and the like, whose full folding is
# longer) the lower case when that is one other character (U+1E9E to U+00DF, U+1F88 to U+1F80), else none. A
# character beyond ASCII never folds into ASCII (U+017F long s, U+212A Kelvin sign), so the keywords and A-Z
# keep their one spelling.
my %fold;
for my $code (0x80 .. 0x10FFFF) {
  next if $code >= 0xD800 && $code <= 0xDFFF;
  my $char = chr($code);
  my $folded = fc($char);
  my $target = $code;
  if (length($folded) == 1) { $target = ord($folded) }
  else { my $lower = lc($char); $target = ord($lower) if length($lower) == 1 }
  next if $target == $code || $target < 0x80;
  die sprintf("U+%04X folds across the 16-bit boundary\n", $code) if ($code < 0x10000) != ($target < 0x10000);
  $fold{$code} = $target;
}
for my $code (keys %fold) {
  my $target = $fold{$code};
  die sprintf("U+%04X folds twice\n", $code) if exists $fold{$target};
}
# Runs: from, to, the target of from, and the step (1 or 2) between the characters, all with the same distance.
my @runs;
for my $code (sort { $a <=> $b } keys %fold) {
  my $distance = $fold{$code} - $code;
  if (@runs) {
    my $run = $runs[-1];
    my $step = $code - $run->[1];
    if ($distance == ($run->[2] - $run->[0]) && ($step == 1 || $step == 2) && ($run->[3] == 0 || $step == $run->[3])) {
      $run->[1] = $code;
      $run->[3] = $step;
      next;
    }
  }
  push @runs, [$code, $code, $fold{$code}, 0];
}

sub lines {
  my ($text, $width) = @_;
  my @lines;
  while (length $text) { push @lines, substr($text, 0, $width, '') }
  return @lines;
}

my $classText = join '', map { sprintf '%06X%d', @$_ } @classes;
my $foldText = join '', map { sprintf '%06X%06X%06X%d', $_->[0], $_->[1], $_->[2], ($_->[3] || 1) } @runs;
my @b;
push @b, 'Attribute VB_Name = "modUnicode"';
push @b, "'The Unicode tables of names (Unicode $version), written by tools/make-unicode-tables.pl: do not edit; run it";
push @b, "'again instead. Beyond ASCII a name may hold letters (they may start it) and marks (after a letter), and its";
push @b, "'letters are compared without case through Unicode's simple case folding (LANGUAGE.md, \"Names and source";
push @b, "'text\"). Portable: the tables are the compiler's own, the same on every system (CLAUDE.md, \"Keep it portable\").";
push @b, 'Option Explicit';
push @b, '';
push @b, "'Where each run of one class starts (from U+0080, ascending), and its class: 0 other, 1 letter, 2 mark.";
push @b, 'Private ClassStarts() As Long';
push @b, 'Private ClassKinds() As Long';
push @b, 'Private ClassCount As Long';
push @b, "'The runs of case folding: from, to, the character from folds to, and the step between the characters.";
push @b, 'Private FoldFrom() As Long';
push @b, 'Private FoldTo() As Long';
push @b, 'Private FoldTarget() As Long';
push @b, 'Private FoldStep() As Long';
push @b, 'Private FoldCount As Long';
push @b, '';
push @b, 'Public Const UNICODE_OTHER As Long = 0';
push @b, 'Public Const UNICODE_LETTER As Long = 1';
push @b, 'Public Const UNICODE_MARK As Long = 2';
push @b, '';
push @b, "'Reads the tables; the compiler calls it once at its start, before any work (so threads only read them).";
push @b, 'Public Sub LoadUnicodeTables()';
push @b, '  Dim Text As String';
push @b, '  Dim Index As Long';
push @b, '';
push @b, '  If (ClassCount > 0) Then Exit Sub';
push @b, '  Text = ClassText()';
push @b, '  ClassCount = (Len(Text) \ 7)';
push @b, '  ReDim ClassStarts(0 To (ClassCount - 1)) As Long';
push @b, '  ReDim ClassKinds(0 To (ClassCount - 1)) As Long';
push @b, '  For Index = 0 To (ClassCount - 1)';
push @b, '    ClassStarts(Index) = HexAt(Text, ((Index * 7) + 1), 6)';
push @b, '    ClassKinds(Index) = HexAt(Text, ((Index * 7) + 7), 1)';
push @b, '  Next Index';
push @b, '  Text = FoldText()';
push @b, '  FoldCount = (Len(Text) \ 19)';
push @b, '  ReDim FoldFrom(0 To (FoldCount - 1)) As Long';
push @b, '  ReDim FoldTo(0 To (FoldCount - 1)) As Long';
push @b, '  ReDim FoldTarget(0 To (FoldCount - 1)) As Long';
push @b, '  ReDim FoldStep(0 To (FoldCount - 1)) As Long';
push @b, '  For Index = 0 To (FoldCount - 1)';
push @b, '    FoldFrom(Index) = HexAt(Text, ((Index * 19) + 1), 6)';
push @b, '    FoldTo(Index) = HexAt(Text, ((Index * 19) + 7), 6)';
push @b, '    FoldTarget(Index) = HexAt(Text, ((Index * 19) + 13), 6)';
push @b, '    FoldStep(Index) = HexAt(Text, ((Index * 19) + 19), 1)';
push @b, '  Next Index';
push @b, 'End Sub';
push @b, '';
push @b, "'Returns the class of a code point from U+0080 up: UNICODE_LETTER, UNICODE_MARK or UNICODE_OTHER.";
push @b, 'Public Function UnicodeClass(ByVal Code As Long) As Long';
push @b, '  Dim Low As Long';
push @b, '  Dim High As Long';
push @b, '  Dim Middle As Long';
push @b, '';
push @b, '  If ((ClassCount = 0) Or (Code < &H80&)) Then Exit Function';
push @b, "  'The last run that starts at or before Code.";
push @b, '  Low = 0';
push @b, '  High = (ClassCount - 1)';
push @b, '  Do While (Low < High)';
push @b, '    Middle = ((Low + High + 1) \ 2)';
push @b, '    If (ClassStarts(Middle) <= Code) Then Low = Middle Else High = (Middle - 1)';
push @b, '  Loop';
push @b, '  UnicodeClass = ClassKinds(Low)';
push @b, 'End Function';
push @b, '';
push @b, "'Returns the code point a code point from U+0080 up folds to (itself when it has no case, or is the folded one).";
push @b, 'Public Function FoldCode(ByVal Code As Long) As Long';
push @b, '  Dim Low As Long';
push @b, '  Dim High As Long';
push @b, '  Dim Middle As Long';
push @b, '';
push @b, '  FoldCode = Code';
push @b, '  If ((FoldCount = 0) Or (Code < &H80&)) Then Exit Function';
push @b, '  Low = 0';
push @b, '  High = (FoldCount - 1)';
push @b, '  Do While (Low < High)';
push @b, '    Middle = ((Low + High + 1) \ 2)';
push @b, '    If (FoldFrom(Middle) <= Code) Then Low = Middle Else High = (Middle - 1)';
push @b, '  Loop';
push @b, '  If ((Code < FoldFrom(Low)) Or (Code > FoldTo(Low))) Then Exit Function';
push @b, '  If (((Code - FoldFrom(Low)) Mod FoldStep(Low)) <> 0) Then Exit Function';
push @b, '  FoldCode = (FoldTarget(Low) + (Code - FoldFrom(Low)))';
push @b, 'End Function';
push @b, '';
push @b, "'Returns the number written in Digits hexadecimal digits of Text from Start.";
push @b, 'Private Function HexAt(ByVal Text As String, ByVal Start As Long, ByVal Digits As Long) As Long';
push @b, '  Dim Index As Long';
push @b, '  Dim Code As Long';
push @b, '  Dim Value As Long';
push @b, '';
push @b, '  For Index = Start To ((Start + Digits) - 1)';
push @b, '    Code = AscW(Mid$(Text, Index, 1))';
push @b, '    If (Code >= 65) Then Code = (Code - 55) Else Code = (Code - 48)';
push @b, '    Value = ((Value * 16) + Code)';
push @b, '  Next Index';
push @b, '  HexAt = Value';
push @b, 'End Function';
push @b, '';
push @b, sprintf("'The class runs: 6 hexadecimal digits where a run starts, then its class (%d runs).", scalar @classes);
push @b, 'Private Function ClassText() As String';
push @b, '  Dim Text As String';
push @b, '';
push @b, map { "  Text = Text & \"$_\"" } lines($classText, 7 * 120);
push @b, '  ClassText = Text';
push @b, 'End Function';
push @b, '';
push @b, sprintf("'The folding runs: from, to and the target of from (6 hexadecimal digits each), then the step (%d runs,", scalar @runs);
push @b, sprintf("'%d characters).", scalar keys %fold);
push @b, 'Private Function FoldText() As String';
push @b, '  Dim Text As String';
push @b, '';
push @b, map { "  Text = Text & \"$_\"" } lines($foldText, 19 * 44);
push @b, '  FoldText = Text';
push @b, 'End Function';

open my $file, '>:raw', $out or die "$out cannot be written: $!\n";
print $file join("\r\n", @b), "\r\n";
close $file;
printf "%s: Unicode %s, %d class runs, %d folding runs (%d characters).\n", $out, $version, scalar @classes, scalar @runs, scalar keys %fold;
