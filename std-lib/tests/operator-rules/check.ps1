# Gate "operator rules" (Target-Design 6.9), VB6 build: the one rule table of
# std-lib\src\portable\OperatorRules.bas gives VB6's answers as measured in
# compiler\vb6-measurements\ (EXPRESSIONS.md, NUMBERS.md and the probe records), with the
# differences lang-doc\language-spec.md states (3.10, 3.11); where VB6 shows nothing
# (LongLong, LongPtr, methods, the kind a comparison converts to) the expected files mark
# the row "design" or "unmeasured".
#
# VB6 builds OperatorRulesTest.vbp (OperatorRules.bas, the VB6 host's Whole.bas and the test
# module) into a temporary folder. The program writes the whole table: every operator with
# every pair of kinds, forms and compare modes (operators.txt), every conversion
# (conversions.txt), and the kind a result takes for the values of the edge cases
# (edges.txt). The gate compares the operator table with the VB6 record of the probe
# operators\kinds (result kind and error, line by line), and all three with the expected
# rows in expected-operators.txt, expected-conversions.txt and expected-edges.txt, each of
# which names its source. Every row must get an expected result kind, method and allowed;
# every expected line must match a row and name only known kinds. Negative controls show
# that a changed probe result and a deliberately wrong expectation are caught.
# Gate sources: std-lib/src/portable/OperatorRules.bas bootstrap/host/Whole.bas compiler/vb6-measurements/probes/operators/kinds/vb6-native.txt
. (Join-Path $PSScriptRoot '..\..\..\compiler\tests\support\gate-support.ps1')
$folder = New-GateFolder 'operator-rules'

# The matcher: for each row of a table and each field, the last expected line that matches
# the row and names the field gives the expected value (the format is described at the top
# of expected-operators.txt). Written in C# because the table has about 123,000 rows.
if (-not ('OperatorRulesExpectation' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;

public class ExpectationMismatch {
    public string Group;
    public int Line;
    public string Text;
}

public class ExpectationResult {
    public int Rows;
    public List<ExpectationMismatch> Mismatches = new List<ExpectationMismatch>();
    public List<string> Uncovered = new List<string>();
    public List<string> Problems = new List<string>();
}

public static class OperatorRulesExpectation {
    private class Selector {
        public HashSet<string> Include;
        public HashSet<string> Exclude = new HashSet<string>();
        public bool Matches(string token) {
            if (Include != null && !Include.Contains(token)) return false;
            return !Exclude.Contains(token);
        }
    }

    private class Expectation {
        public int Line;
        public string Source;
        public Selector[] Columns;
        public Dictionary<string, string> Fields = new Dictionary<string, string>();
        public int Used;
    }

    // Splits "a=1 b=2" into a dictionary; returns null when a token has no "=".
    private static Dictionary<string, string> ParseFields(string text) {
        Dictionary<string, string> fields = new Dictionary<string, string>();
        foreach (string token in text.Split(new char[] { ' ' }, StringSplitOptions.RemoveEmptyEntries)) {
            int equals = token.IndexOf('=');
            if (equals <= 0) return null;
            fields[token.Substring(0, equals)] = token.Substring(equals + 1);
        }
        return fields;
    }

    // The names of a list, with @groups expanded; adds a problem for an unknown group.
    private static List<string> Expand(string item, Dictionary<string, List<string>> groups, List<string> problems, int line) {
        List<string> names = new List<string>();
        if (item.StartsWith("@")) {
            List<string> group;
            if (groups.TryGetValue(item.Substring(1), out group)) names.AddRange(group);
            else problems.Add(string.Format("line {0}: unknown group {1}", line, item));
        } else {
            names.Add(item);
        }
        return names;
    }

    // Compares the rows of a table with the expected lines. keyCount is the number of key
    // columns at the start of each row; required are the fields every row must be given.
    public static ExpectationResult Compare(string[] rows, string[] lines, int keyCount, string[] required) {
        ExpectationResult result = new ExpectationResult();
        List<string[]> keys = new List<string[]>();
        List<Dictionary<string, string>> actual = new List<Dictionary<string, string>>();
        List<HashSet<string>> known = new List<HashSet<string>>();
        for (int column = 0; column < keyCount; column++) known.Add(new HashSet<string>());
        HashSet<string> seen = new HashSet<string>();
        foreach (string row in rows) {
            if (row.Trim().Length == 0) continue;
            string[] tokens = row.Split(' ');
            if (tokens.Length < keyCount) { result.Problems.Add("row too short: " + row); continue; }
            string[] key = new string[keyCount];
            Array.Copy(tokens, key, keyCount);
            string keyText = string.Join(" ", key);
            if (!seen.Add(keyText)) result.Problems.Add("row given twice: " + keyText);
            Dictionary<string, string> fields = ParseFields(string.Join(" ", tokens, keyCount, tokens.Length - keyCount));
            if (fields == null) { result.Problems.Add("row not readable: " + row); fields = new Dictionary<string, string>(); }
            for (int column = 0; column < keyCount; column++) known[column].Add(key[column]);
            keys.Add(key);
            actual.Add(fields);
        }
        result.Rows = keys.Count;

        Dictionary<string, List<string>> groups = new Dictionary<string, List<string>>();
        List<Expectation> expectations = new List<Expectation>();
        for (int index = 0; index < lines.Length; index++) {
            int line = index + 1;
            string text = lines[index].Trim();
            if (text.Length == 0 || text.StartsWith("#")) continue;
            if (text.StartsWith("group ")) {
                int equals = text.IndexOf('=');
                if (equals < 0) { result.Problems.Add(string.Format("line {0}: group without =", line)); continue; }
                List<string> members = new List<string>();
                foreach (string item in text.Substring(equals + 1).Split(',')) {
                    if (item.Trim().Length > 0) members.AddRange(Expand(item.Trim(), groups, result.Problems, line));
                }
                groups[text.Substring(6, equals - 6).Trim()] = members;
                continue;
            }
            string[] parts = text.Split('|');
            if (parts.Length != keyCount + 2) { result.Problems.Add(string.Format("line {0}: {1} columns, expected {2}", line, parts.Length, keyCount + 2)); continue; }
            Expectation expectation = new Expectation();
            expectation.Line = line;
            expectation.Source = parts[keyCount + 1].Trim();
            if (expectation.Source.Length == 0) result.Problems.Add(string.Format("line {0}: no source", line));
            expectation.Columns = new Selector[keyCount];
            for (int column = 0; column < keyCount; column++) {
                Selector selector = new Selector();
                bool any = false;
                foreach (string raw in parts[column].Split(',')) {
                    string item = raw.Trim();
                    if (item.Length == 0) continue;
                    if (item == "*") { any = true; continue; }
                    bool exclude = item.StartsWith("!");
                    if (exclude) item = item.Substring(1);
                    foreach (string name in Expand(item, groups, result.Problems, line)) {
                        if (!known[column].Contains(name)) result.Problems.Add(string.Format("line {0}: {1} is not a name of column {2}", line, name, column + 1));
                        if (exclude) selector.Exclude.Add(name);
                        else {
                            if (selector.Include == null) selector.Include = new HashSet<string>();
                            selector.Include.Add(name);
                        }
                    }
                }
                if (any) selector.Include = null;
                expectation.Columns[column] = selector;
            }
            Dictionary<string, string> fields = ParseFields(parts[keyCount].Trim());
            if (fields == null || fields.Count == 0) { result.Problems.Add(string.Format("line {0}: fields not readable", line)); continue; }
            expectation.Fields = fields;
            expectations.Add(expectation);
        }

        for (int index = 0; index < keys.Count; index++) {
            string[] key = keys[index];
            Dictionary<string, string> want = new Dictionary<string, string>();
            Dictionary<string, Expectation> from = new Dictionary<string, Expectation>();
            foreach (Expectation expectation in expectations) {
                bool matches = true;
                for (int column = 0; column < keyCount && matches; column++) matches = expectation.Columns[column].Matches(key[column]);
                if (!matches) continue;
                expectation.Used++;
                foreach (KeyValuePair<string, string> field in expectation.Fields) {
                    want[field.Key] = field.Value;
                    from[field.Key] = expectation;
                }
            }
            string keyText = string.Join(" ", key);
            foreach (string field in required) {
                if (!want.ContainsKey(field)) result.Uncovered.Add(keyText + ": no expected " + field);
            }
            foreach (KeyValuePair<string, string> field in want) {
                string got;
                if (!actual[index].TryGetValue(field.Key, out got)) got = "(missing)";
                if (got != field.Value) {
                    ExpectationMismatch mismatch = new ExpectationMismatch();
                    mismatch.Group = key[0];
                    mismatch.Line = from[field.Key].Line;
                    mismatch.Text = string.Format("{0}: {1} is {2}, expected {3} (line {4}: {5})", keyText, field.Key, got, field.Value, mismatch.Line, from[field.Key].Source);
                    result.Mismatches.Add(mismatch);
                }
            }
        }
        foreach (Expectation expectation in expectations) {
            if (expectation.Used == 0) result.Problems.Add(string.Format("line {0}: matches no row", expectation.Line));
        }
        return result;
    }
}
'@
}

# Reads an expected file as lines.
function Read-Expected([string]$Name) { return [IO.File]::ReadAllLines((Join-Path $PSScriptRoot $Name)) }

# The checks of one comparison: the expected file is readable and every line is used, every
# row is covered, and each group of rows (an operator, or the conversions) agrees.
function Test-Table([string]$What, [string[]]$Rows, [string[]]$Expected, [int]$KeyCount, [string[]]$Required, [int]$RowCount, [string[]]$Groups) {
    $result = [OperatorRulesExpectation]::Compare($Rows, $Expected, $KeyCount, $Required)
    Test-Check ($result.Rows -eq $RowCount) "$What`: the table has all $RowCount rows ($($result.Rows))"
    Test-Check ($result.Problems.Count -eq 0) "$What`: every row is readable and given once, every expected line is readable, names known kinds and matches a row" (($result.Problems | Select-Object -First 20) -join "`n")
    Test-Check ($result.Uncovered.Count -eq 0) "$What`: every row has an expected $($Required -join ', ') ($($result.Uncovered.Count) missing)" (($result.Uncovered | Select-Object -First 20) -join "`n")
    foreach ($group in $Groups) {
        $failures = @($result.Mismatches | Where-Object { $Groups.Count -eq 1 -or $_.Group -eq $group })
        Test-Check ($failures.Count -eq 0) "$What`: $group agrees with the expected rows" (($failures | Select-Object -First 20 | ForEach-Object { $_.Text }) -join "`n")
    }
}

# The edge cases: the program reads "operator left form right form value" lines.
$edgeLines = @(Read-Expected 'expected-edges.txt' | Where-Object { $_.Trim() -and -not $_.TrimStart().StartsWith('#') })
$edges = @($edgeLines | ForEach-Object {
    $parts = $_.Split('|')
    [pscustomobject]@{ Case = $parts[0].Trim(); Expected = $parts[1].Trim(); Source = $parts[2].Trim() }
})
[IO.File]::WriteAllLines((Join-Path $folder 'edges-in.txt'), [string[]]@($edges | ForEach-Object { $_.Case }))

$build = Invoke-Vb6Make -Project (Join-Path $PSScriptRoot 'OperatorRulesTest.vbp') -OutDir $folder
Test-Check ($build.ExitCode -eq 0 -and -not $build.TimedOut) 'VB6 builds the operator-rules test program' $build.Log
if ($build.ExitCode -ne 0) { Complete-Gate }
$run = Invoke-Program -Path (Join-Path $folder 'OperatorRulesTest.exe') -Arguments @($folder) -TimeoutSeconds 300
Test-Check ($run.ExitCode -eq 0 -and -not $run.TimedOut) 'the test program runs to its end' (Format-Run $run)
Write-Output "The test program took $($run.Milliseconds) ms."
$tables = @{}
foreach ($name in 'operators.txt', 'conversions.txt', 'edges.txt') {
    $path = Join-Path $folder $name
    $tables[$name] = @()
    if (Test-Path -LiteralPath $path) { $tables[$name] = [IO.File]::ReadAllLines($path) }
    Test-Check ($tables[$name].Count -gt 0) "the program wrote $name"
}

# Operators: 21 binary operators x 18 x 18 kinds x 9 form pairs x 2 modes, and Not and the
# minus sign x 18 kinds x 3 forms x 2 modes.
$operatorNames = 'Add', 'Subtract', 'Multiply', 'Divide', 'IntegerDivide', 'Modulo', 'Power', 'Join', 'Equal', 'NotEqual',
    'Less', 'Greater', 'LessEqual', 'GreaterEqual', 'Like', 'Is', 'And', 'Or', 'Xor', 'Eqv', 'Imp', 'Not', 'Negate'
$operatorExpected = Read-Expected 'expected-operators.txt'
Test-Table 'operators' $tables['operators.txt'] $operatorExpected 5 @('result', 'method', 'allowed') (21 * 18 * 18 * 9 * 2 + 2 * 18 * 3 * 2) $operatorNames
$conversionExpected = Read-Expected 'expected-conversions.txt'
Test-Table 'conversions' $tables['conversions.txt'] $conversionExpected 2 @('allowed', 'method', 'errors') (18 * 18) @('every pair of kinds')

# The table against VB6 itself: every line of the record of probe operators\kinds that
# names an operator and two kinds (VV, TT, TV, VT, and the Is lines) is compared with the
# table's row for the same operator, kinds and forms (Option Compare Binary). A probe
# result kind must be the table's ResultKind; a probe error must be the table's
# AlwaysFails. An object whose default member is a Long is compared as that Long; for
# Nothing and an object without a default member, a row with the method DefaultMember
# accepts the errors of reading it (13, 91, 438); NullLogical accepts Null or its kind;
# ^ accepts error 5, which depends on the values ((-1) ^ 2.5, 0 ^ -1).
$probeRecord = [IO.File]::ReadAllLines((Join-Path (Get-UbeRoot) 'compiler\vb6-measurements\probes\operators\kinds\vb6-native.txt'))
$probeKindNames = @{ Nothing = 'Object'; Error = 'ErrorValue'; DefaultObject = 'Object' }
$tableRows = @{}
foreach ($line in $tables['operators.txt']) {
    $parts = $line.Split(' ')
    if ($parts.Count -lt 6 -or $parts[4] -ne 'B') { continue }
    $fields = @{}
    for ($i = 5; $i -lt $parts.Count; $i++) { $pair = $parts[$i].Split('=', 2); if ($pair.Count -eq 2) { $fields[$pair[0]] = $pair[1] } }
    $tableRows[$parts[0] + ' ' + $parts[1] + ' ' + $parts[2] + ' ' + $parts[3]] = $fields
}

# The table kind of a probe's operand or result name.
function ConvertTo-TableKind([string]$Name) {
    if ($probeKindNames.ContainsKey($Name)) { return $probeKindNames[$Name] }
    return $Name
}

# Tells whether a probe result agrees with a table row.
function Test-ProbeResult($Row, [string]$Result) {
    if ($Row['method'] -eq 'DefaultMember') { return ($Result -match '^E(13|91|438)$') }
    if ($Result -match '^E(\d+)$') {
        if ($Row['fails'] -eq $Matches[1]) { return $true }
        return ($Row['method'] -eq 'Power' -and $Matches[1] -eq '5')
    }
    if ($Row['fails'] -ne '0') { return $false }
    $kind = ConvertTo-TableKind $Result.Split('/')[0]
    if ($Row['method'] -eq 'NullLogical' -and $kind -eq 'Null') { return $true }
    return ($kind -eq $Row['result'])
}

# Compares the record with the table; returns the number of lines compared and the lines
# that disagree.
function Compare-WithProbe([string[]]$Record) {
    $compared = 0
    $disagree = New-Object 'System.Collections.Generic.List[string]'
    foreach ($line in $Record) {
        if ($line -match '^(VV|TT|TV|VT|VC|CV|TC|CT|CC) (\w+) (\w+) (\w+)=(.+)$') {
            $operation = $Matches[2]; $left = $Matches[3]; $right = $Matches[4]; $forms = $Matches[1]; $result = $Matches[5]
        } elseif ($line -match '^(T|V) (Not|Negate) (\w+)=(.+)$') {
            $operation = $Matches[2]; $left = 'None'; $right = $Matches[3]; $forms = $Matches[1]; $result = $Matches[4]
        } else { continue }
        # An object whose default member is the Long 4 acts as that Long held in a Variant,
        # except for Is, which compares the reference.
        if ($operation -ne 'Is') {
            if ($left -eq 'DefaultObject') { $left = 'Long' }
            if ($right -eq 'DefaultObject') { $right = 'Long' }
        }
        $key = $operation + ' ' + (ConvertTo-TableKind $left) + ' ' + (ConvertTo-TableKind $right) + ' ' + $forms
        if (-not $tableRows.ContainsKey($key)) { continue }
        $compared++
        $row = $tableRows[$key]
        if (-not (Test-ProbeResult $row $result)) {
            $disagree.Add("$line; the table: result $($row['result']), method $($row['method']), fails $($row['fails'])")
        }
    }
    return [pscustomobject]@{ Compared = $compared; Disagree = $disagree }
}
$probe = Compare-WithProbe $probeRecord
Test-Check ($probe.Compared -gt 12000) "the probe record of operators\kinds is compared line by line ($($probe.Compared) lines)"
Test-Check ($probe.Disagree.Count -eq 0) "the table agrees with VB6 on every compared line of probe operators\kinds ($($probe.Disagree.Count) disagree)" (($probe.Disagree | Select-Object -First 30) -join "`n")
# Negative control: one result of the record changed must be the one disagreement.
$tampered = @($probeRecord | ForEach-Object { if ($_ -eq 'TT Add Byte Byte=Byte/17/14') { 'TT Add Byte Byte=Integer/2/14' } else { $_ } })
$control = Compare-WithProbe $tampered
Test-Check ($control.Disagree.Count -eq $probe.Disagree.Count + 1) "negative control: a changed probe result (TT Byte + Byte as Integer) is caught"

# Edge cases, one check each.
$edgeResults = $tables['edges.txt']
Test-Check ($edgeResults.Count -eq $edges.Count) "one edge result per edge case ($($edgeResults.Count) of $($edges.Count))"
for ($index = 0; $index -lt [Math]::Min($edges.Count, $edgeResults.Count); $index++) {
    $edge = $edges[$index]
    Test-Check ($edgeResults[$index] -eq $edge.Expected) "edge $($edge.Case) gives $($edge.Expected) ($($edge.Source))" "got '$($edgeResults[$index])'"
}

# Negative controls: one wrong expected line appended to each file must be caught, on that
# line and nowhere else.
$wrongOperator = 'Negate | None | Byte | * | * | result=Byte | negative control: VB6 gives Integer (NUMBERS.md E9)'
$control = [OperatorRulesExpectation]::Compare($tables['operators.txt'], [string[]]($operatorExpected + $wrongOperator), 5, @('result', 'method', 'allowed'))
$controlLine = $operatorExpected.Count + 1
$onLine = @($control.Mismatches | Where-Object { $_.Line -eq $controlLine })
Test-Check ($onLine.Count -eq 6 -and $control.Mismatches.Count -eq 6) "negative control: a wrong result for the minus sign before a Byte is caught in all 6 rows ($($control.Mismatches.Count) mismatches)"
$wrongConversion = 'Double | Single | errors=none | negative control: Double to Single can overflow (NUMBERS.md N4)'
$control = [OperatorRulesExpectation]::Compare($tables['conversions.txt'], [string[]]($conversionExpected + $wrongConversion), 2, @('allowed', 'method', 'errors'))
$controlLine = $conversionExpected.Count + 1
$onLine = @($control.Mismatches | Where-Object { $_.Line -eq $controlLine })
Test-Check ($onLine.Count -eq 1 -and $control.Mismatches.Count -eq 1) "negative control: a wrong error list for Double to Single is caught ($($control.Mismatches.Count) mismatches)"
$control = [OperatorRulesExpectation]::Compare($tables['operators.txt'], [string[]]($operatorExpected | Where-Object { $_ -notmatch '^Negate \| None \| Byte, Integer, Boolean, Empty' }), 5, @('result', 'method', 'allowed'))
Test-Check ($control.Uncovered.Count -gt 0) "negative control: rows left without an expected result are reported ($($control.Uncovered.Count) missing)"
Complete-Gate
