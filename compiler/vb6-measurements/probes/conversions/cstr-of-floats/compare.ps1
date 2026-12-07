# Reproduces NUMBERS.md, "CStr of a Double and a Single, and the conversions of oleaut32":
#
# 1. VB6's CStr (the probe's record, vb6-native.txt by default) against the exact value
#    rounded half up to 15 (7) significant digits in VarBstrFromR8's layout, and against
#    the 64-bit oleaut32's VarBstrFromR8 and VarBstrFromR4 on the same bits.
# 2. The 64-bit oleaut32's VarCyFromR8 against the exact value times 10,000 rounded with ties
#    to even, and VarR8FromCy against the whole number rounded to a Double divided by 10,000.
# 3. VarR8FromDec against the nearest Double, and VarDecFromR8 against the exact value
#    rounded to 15 significant digits (half up, as CStr; and ties to even, as SoftFloat).
# 4. VarDateFromR8 at the ends of VB6's range of dates.
#
# Runs in a 64-bit PowerShell on any Windows machine (no VB6 needed); the record comes from
# run-probes.ps1 -Record on the VB6 machine.
param([string]$Record = (Join-Path $PSScriptRoot 'vb6-native.txt'))

if (-not [Environment]::Is64BitProcess) {
    Write-Output 'compare.ps1 measures the 64-bit oleaut32: run it in a 64-bit PowerShell'
    exit 1
}
Add-Type -ReferencedAssemblies System.Numerics -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Numerics;
using System.Runtime.InteropServices;
using System.Text;
public static class CStrCompare {
    [DllImport("oleaut32.dll")] static extern int VarBstrFromR8(double d, uint lcid, uint flags, [MarshalAs(UnmanagedType.BStr)] out string s);
    [DllImport("oleaut32.dll")] static extern int VarBstrFromR4(float f, uint lcid, uint flags, [MarshalAs(UnmanagedType.BStr)] out string s);
    [DllImport("oleaut32.dll")] static extern int VarCyFromR8(double d, out long cy);
    [DllImport("oleaut32.dll")] static extern int VarR8FromCy(long cy, out double d);
    [DllImport("oleaut32.dll")] static extern int VarDecFromR8(double d, out decimal dec);
    [DllImport("oleaut32.dll")] static extern int VarR8FromDec(ref decimal dec, out double d);
    [DllImport("oleaut32.dll")] static extern int VarDateFromR8(double d, out double date);
    static readonly CultureInfo Invariant = CultureInfo.InvariantCulture;

    // The exact decimal digits of a finite non-zero value and the power of ten of the first.
    static void Exact(ulong bits, bool single, out string digits, out int exp10) {
        BigInteger m; int e;
        if (single) { uint b = (uint)bits; int be = (int)((b >> 23) & 0xFF); m = b & 0x7FFFFF; if (be == 0) e = -149; else { m += (1 << 23); e = be - 150; } }
        else { int be = (int)((bits >> 52) & 0x7FF); m = bits & 0xFFFFFFFFFFFFFUL; if (be == 0) e = -1074; else { m += (BigInteger.One << 52); e = be - 1075; } }
        BigInteger num; int shift10;
        if (e >= 0) { num = m << e; shift10 = 0; } else { num = m * BigInteger.Pow(5, -e); shift10 = -e; }
        digits = num.ToString(); exp10 = digits.Length - 1 - shift10;
    }
    // Rounds a digit string to p digits, half up or ties to even; exp10 grows on a carry.
    static string Round(string d, int p, bool tiesToEven, ref int exp10) {
        if (d.Length <= p) return d;
        char[] k = d.Substring(0, p).ToCharArray();
        int next = d[p] - '0'; bool rest = false;
        for (int i = p + 1; i < d.Length; i++) if (d[i] != '0') { rest = true; break; }
        bool up = next > 5 || (next == 5 && (rest || !tiesToEven || (k[p - 1] - '0') % 2 == 1));
        if (up) {
            int i = p - 1; while (i >= 0 && k[i] == '9') { k[i] = '0'; i--; }
            if (i < 0) { exp10++; return "1" + new string(k).Substring(0, p - 1); }
            k[i]++;
        }
        return new string(k);
    }
    // VarBstrFromR8's layout: the exponent form when the unrounded value has more than p whole
    // digits (unrounded >= p) or the plain form would need more than p decimal places.
    static string Layout(string digits, int unrounded, int exp10, bool negative, int p, string sign) {
        digits = digits.TrimEnd('0'); if (digits.Length == 0) return "0";
        string minus = negative ? "-" : "";
        if (unrounded < p && digits.Length - exp10 - 1 <= p) {
            if (exp10 < 0) return minus + "0" + sign + new string('0', -exp10 - 1) + digits;
            if (digits.Length <= exp10 + 1) return minus + digits + new string('0', exp10 + 1 - digits.Length);
            return minus + digits.Substring(0, exp10 + 1) + sign + digits.Substring(exp10 + 1);
        }
        string mantissa = digits.Length == 1 ? digits : digits.Substring(0, 1) + sign + digits.Substring(1);
        string power = Math.Abs(exp10).ToString(Invariant); if (power.Length < 2) power = "0" + power;
        return minus + mantissa + "E" + (exp10 < 0 ? "-" : "+") + power;
    }
    static string ExactText(ulong bits, bool single, string sign) {
        bool negative = single ? (bits >> 31) != 0 : (bits >> 63) != 0;
        if (single ? (bits & 0x7FFFFFFF) == 0 : (bits & 0x7FFFFFFFFFFFFFFFUL) == 0) return (negative ? "-" : "") + "0";
        string d; int x; Exact(bits, single, out d, out x);
        int p = single ? 7 : 15; int unrounded = x;
        d = Round(d, p, false, ref x);
        return Layout(d, unrounded, x, negative, p, sign);
    }
    static string OleText(ulong bits, bool single, string sign) {
        string s; int hr;
        if (single) hr = VarBstrFromR4(BitConverter.ToSingle(BitConverter.GetBytes((uint)bits), 0), 0x7F, 0, out s);
        else hr = VarBstrFromR8(BitConverter.Int64BitsToDouble((long)bits), 0x7F, 0, out s);
        return hr == 0 ? s.Replace(".", sign) : "hr " + hr.ToString("X");
    }
    static bool IsSpecial(ulong bits, bool single) { return single ? (bits & 0x7F800000) == 0x7F800000 : (bits & 0x7FF0000000000000UL) == 0x7FF0000000000000UL; }
    static void Count(Dictionary<string, int> c, string key) { int n; c.TryGetValue(key, out n); c[key] = n + 1; }

    // Part 1: the probe's record.
    public static string CompareRecord(string[] lines) {
        StringBuilder o = new StringBuilder(); string sign = ".";
        Dictionary<string, int> c = new Dictionary<string, int>(); List<string> shown = new List<string>(); List<string> special = new List<string>();
        foreach (string line in lines) {
            int eq = line.IndexOf('='); if (eq < 0) continue;
            string name = line.Substring(0, eq), vb = line.Substring(eq + 1);
            if (name == "sign") { sign = vb.Substring(1, 1); continue; }
            string[] parts = name.Split(' '); if (parts.Length != 2) continue;
            bool single = parts[0] == "s"; ulong bits = Convert.ToUInt64(parts[1], 16);
            string kind = single ? "Singles" : "Doubles";
            Count(c, kind);
            string ole = OleText(bits, single, sign);
            bool zero = single ? (bits & 0x7FFFFFFF) == 0 : (bits & 0x7FFFFFFFFFFFFFFFUL) == 0;
            if (IsSpecial(bits, single) || zero) {
                string entry = parts[1] + ": VB6 " + vb + ", 64-bit oleaut32 " + ole;
                if (!special.Contains(entry)) special.Add(entry);
                Count(c, kind + " zero, infinity or NaN" + (vb == ole ? ", VB6 = 64-bit oleaut32" : ", VB6 <> 64-bit oleaut32"));
                continue;
            }
            Count(c, kind + " finite");
            string exact = ExactText(bits, single, sign);
            if (ole == exact) Count(c, kind + ": 64-bit oleaut32 = exact half up");
            else { Count(c, kind + ": 64-bit oleaut32 <> exact half up"); if (shown.Count < 30) shown.Add("oleaut32 " + parts[1] + ": " + ole + ", exact " + exact); }
            if (vb == ole) Count(c, kind + ": VB6 = 64-bit oleaut32");
            else { Count(c, kind + ": VB6 <> 64-bit oleaut32"); if (shown.Count < 30) shown.Add("VB6 " + parts[1] + ": " + vb + ", 64-bit oleaut32 " + ole + ", exact " + exact); }
        }
        o.AppendLine("Decimal sign of the record: " + sign);
        foreach (KeyValuePair<string, int> e in c) o.AppendLine("  " + e.Key + ": " + e.Value);
        o.AppendLine("Zeros, infinities and NaNs:"); foreach (string s in special) o.AppendLine("  " + s);
        o.AppendLine("Examples of differences:"); foreach (string s in shown) o.AppendLine("  " + s);
        return o.ToString();
    }

    static void Signed(double d, out BigInteger m, out int e) {
        long bits = BitConverter.DoubleToInt64Bits(d); int be = (int)((bits >> 52) & 0x7FF); long f = bits & 0xFFFFFFFFFFFFFL;
        if (be == 0) { m = f; e = -1074; } else { m = f + (1L << 52); e = be - 1075; }
        if (bits < 0) m = -m;
    }
    // Part 2: Currency.
    public static string Currency() {
        Random r = new Random(7); int same = 0, diff = 0, backSame = 0, backDiff = 0; StringBuilder ex = new StringBuilder();
        for (int i = 0; i < 300000; i++) {
            double d; int k = i % 3;
            if (k == 0) d = (r.NextDouble() - 0.5) * Math.Pow(10, r.Next(-6, 16));
            else if (k == 1) d = Math.Round((r.NextDouble() - 0.5) * 2e9) / 10000.0 + (r.Next(2) == 0 ? 0.00005 : -0.00005);
            else d = (Math.Floor((r.NextDouble() - 0.5) * 1e12) + 0.5) / 10000.0;
            long cy; if (VarCyFromR8(d, out cy) != 0) continue;
            BigInteger m; int e; Signed(d, out m, out e);
            BigInteger num = m * 10000; BigInteger q;
            if (e >= 0) q = num << e;
            else {
                BigInteger den = BigInteger.One << -e; q = BigInteger.Divide(num, den); BigInteger rem = num - q * den;
                int cmp = BigInteger.Abs(rem * 2).CompareTo(den);
                if (cmp > 0 || (cmp == 0 && !q.IsEven)) q += rem.Sign;
            }
            if (cy == (long)q) same++; else { diff++; if (ex.Length < 600) ex.AppendLine("  d=" + d.ToString("R", Invariant) + " VarCyFromR8 " + cy + ", exact " + q); }
            double back; VarR8FromCy(cy, out back);
            if (back == (double)cy / 10000.0) backSame++; else backDiff++;
        }
        StringBuilder o = new StringBuilder();
        o.AppendLine("VarCyFromR8 against the exact value times 10,000, ties to even: " + same + " agree, " + diff + " differ");
        o.Append(ex);
        o.AppendLine("VarR8FromCy against (double)cy / 10,000: " + backSame + " agree, " + backDiff + " differ");
        foreach (double d in new double[] { 0.03125, 0.09375, double.NaN }) { long cy; int hr = VarCyFromR8(d, out cy); o.AppendLine("  VarCyFromR8(" + d.ToString("R", Invariant) + ") = " + (hr == 0 ? cy.ToString(Invariant) : "hr " + hr.ToString("X"))); }
        return o.ToString();
    }

    static int BitLength(BigInteger q) { int n = 0; while ((BigInteger.One << n) <= q) n++; return n; }
    // The nearest Double (ties to even) to n / 10^scale, n >= 0.
    static double Nearest(BigInteger n, int scale) {
        if (n.IsZero) return 0.0;
        BigInteger den = BigInteger.Pow(10, scale);
        int k = 0; while ((n << k) / den < (BigInteger.One << 64)) k++;
        BigInteger num = n << k; BigInteger q = num / den; bool sticky = q * den != num;
        int drop = BitLength(q) - 53;
        BigInteger top = q >> drop; BigInteger rem = q - (top << drop); BigInteger half = BigInteger.One << (drop - 1);
        int c = rem.CompareTo(half);
        if (c > 0 || (c == 0 && (sticky || !top.IsEven))) top += 1;
        return (double)top * Math.Pow(2, drop - k);
    }
    // The exact value of a Double rounded to 15 significant digits, as a decimal (null when
    // it does not fit one).
    static decimal? Rounded15(double v, bool tiesToEven) {
        ulong bits = (ulong)BitConverter.DoubleToInt64Bits(v);
        if ((bits & 0x7FFFFFFFFFFFFFFFUL) == 0) return 0m;
        string d; int x; Exact(bits, false, out d, out x);
        d = Round(d, 15, tiesToEven, ref x).TrimEnd('0'); if (d.Length == 0) d = "0";
        string text = (v < 0 ? "-" : "") + "0." + d + "E" + (x + 1).ToString(Invariant);
        try { return decimal.Parse(text, NumberStyles.Float, Invariant); } catch { return null; }
    }
    // Part 3: Decimal.
    public static string Decimals() {
        Random r = new Random(11); int same = 0, diff = 0; StringBuilder o = new StringBuilder(); StringBuilder ex = new StringBuilder();
        for (int i = 0; i < 200000; i++) {
            byte[] b = new byte[12]; r.NextBytes(b); int bits = r.Next(1, 97);
            BigInteger n = new BigInteger(new byte[] { b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], 0 });
            n = n >> (96 - bits); int scale = r.Next(0, 29);
            byte[] nb = n.ToByteArray(); byte[] f = new byte[13]; Array.Copy(nb, f, Math.Min(nb.Length, 13));
            decimal dec = new decimal(BitConverter.ToInt32(f, 0), BitConverter.ToInt32(f, 4), BitConverter.ToInt32(f, 8), false, (byte)scale);
            double d; VarR8FromDec(ref dec, out d);
            if (d == Nearest(n, scale)) same++; else { diff++; if (ex.Length < 600) ex.AppendLine("  n=" + n + " scale " + scale + ": VarR8FromDec " + d.ToString("R", Invariant) + ", nearest " + Nearest(n, scale).ToString("R", Invariant)); }
        }
        o.AppendLine("VarR8FromDec against the nearest Double: " + same + " agree, " + diff + " differ"); o.Append(ex);
        int up = 0, even = 0, neither = 0, tried = 0; ex.Length = 0;
        for (int i = 0; i < 200000; i++) {
            double v = (r.NextDouble() - 0.5) * Math.Pow(10, r.Next(-32, 30));
            decimal dec; if (VarDecFromR8(v, out dec) != 0) continue;
            tried++;
            decimal? a = Rounded15(v, false), e = Rounded15(v, true);
            if (a.HasValue && a.Value == dec) up++;
            if (e.HasValue && e.Value == dec) even++;
            if (!(a.HasValue && a.Value == dec) && !(e.HasValue && e.Value == dec)) { neither++; if (ex.Length < 800) ex.AppendLine("  v=" + v.ToString("R", Invariant) + ": VarDecFromR8 " + dec.ToString(Invariant) + ", exact to 15 digits " + (a.HasValue ? a.Value.ToString(Invariant) : "-")); }
        }
        o.AppendLine("VarDecFromR8 on " + tried + " values: equal to the exact value rounded to 15 digits half up " + up + ", ties to even " + even + ", to neither " + neither);
        o.Append(ex);
        return o.ToString();
    }
    // Part 4: Date.
    public static string Dates() {
        StringBuilder o = new StringBuilder();
        foreach (double d in new double[] { -657435.0, -657434.99999, -657434.0, 2958465.99999, 2958466.0, 2958465.9999999991, double.NaN }) {
            double dt; int hr = VarDateFromR8(d, out dt); o.AppendLine("  VarDateFromR8(" + d.ToString("R", Invariant) + "): " + (hr == 0 ? "accepted" : "hr " + hr.ToString("X")));
        }
        return o.ToString();
    }
}
'@

Write-Output "== 1. CStr: the record $Record"
if (Test-Path -LiteralPath $Record) {
    Write-Output ([CStrCompare]::CompareRecord([IO.File]::ReadAllLines($Record)))
} else {
    Write-Output 'No record: run run-probes.ps1 -Record -Filter cstr-of-floats on the VB6 machine first.'
}
Write-Output '== 2. Currency (64-bit oleaut32)'
Write-Output ([CStrCompare]::Currency())
Write-Output '== 3. Decimal (64-bit oleaut32)'
Write-Output ([CStrCompare]::Decimals())
Write-Output '== 4. Date (64-bit oleaut32)'
Write-Output ([CStrCompare]::Dates())
