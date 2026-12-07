// The oracle of the gate soft-float (Target-Design 6.9, 9.3): it makes the cases, works out
// what each must give, and compares SoftFloat's results with that. It runs inside the gate's
// 64-bit PowerShell, so its double and float arithmetic is SSE2's (the gate refuses a
// 32-bit process, whose .NET would use the x87). What has no SSE2 instruction is worked
// out exactly with BigInteger: conversions to and from whole numbers, decimal text,
// Currency, Decimal, and the error of ^ against the exact power. CStr's text is the
// 64-bit oleaut32's VarBstrFromR8 and VarBstrFromR4, which the library's run-time CStr
// uses (Target-Design 8.4). ^ must equal its SSE2 twin, the same fixed sequence of IEEE
// operations run here in double, bit for bit, and lie within one unit in the last place of
// the exact power.
//
// The oracle never uses SoftFloat: the cases' expected results come only from SSE2,
// oleaut32 and exact arithmetic. Written for the C# 5 compiler of .NET Framework 4.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Numerics;
using System.Runtime.InteropServices;
using System.Text;

public static class SoftFloatOracle {
    static readonly BigInteger One = BigInteger.One;
    static readonly CultureInfo Invariant = CultureInfo.InvariantCulture;

    // ---- the cases ----------------------------------------------------------------
    // The cases go straight to cases.txt and what each must give to expected.txt (millions
    // of lines: they are never held in memory).
    static StreamWriter CaseWriter, ExpectedWriter;
    static int CaseCount;
    static Random Rng;

    // Starts a new set of cases with the given seed, written into the folder.
    public static void Reset(int seed, string folder) {
        Close();
        CaseWriter = new StreamWriter(Path.Combine(folder, "cases.txt"), false, new UTF8Encoding(false), 1 << 20);
        ExpectedWriter = new StreamWriter(Path.Combine(folder, "expected.txt"), false, new UTF8Encoding(false), 1 << 20);
        CaseWriter.NewLine = "\r\n"; ExpectedWriter.NewLine = "\r\n";
        CaseCount = 0; Rng = new Random(seed);
    }
    // Adds one case and the result it must give.
    public static void Add(string line, string expected) { CaseWriter.WriteLine(line); ExpectedWriter.WriteLine(expected); CaseCount++; }
    public static int Count { get { return CaseCount; } }
    // Finishes the files.
    public static void Close() {
        if (CaseWriter != null) { CaseWriter.Close(); CaseWriter = null; }
        if (ExpectedWriter != null) { ExpectedWriter.Close(); ExpectedWriter = null; }
    }

    // ---- bits and text ------------------------------------------------------------
    public static string Hex16(ulong bits) { return bits.ToString("X16"); }
    public static string Hex8(uint bits) { return bits.ToString("X8"); }
    public static ulong Bits(double d) { return (ulong)BitConverter.DoubleToInt64Bits(d); }
    public static uint Bits(float f) { return BitConverter.ToUInt32(BitConverter.GetBytes(f), 0); }
    public static double Double(ulong bits) { return BitConverter.Int64BitsToDouble((long)bits); }
    public static float Single(uint bits) { return BitConverter.ToSingle(BitConverter.GetBytes(bits), 0); }
    static string D(double d) { return Hex16(Bits(d)); }
    // A NaN made quiet, as SSE2 passes on an operand's NaN.
    public static double QuietDouble(ulong bits) { return Double(bits | 0x0008000000000000UL); }
    public static float QuietSingle(uint bits) { return Single(bits | 0x00400000u); }
    // SSE2's negation (xorps with the sign bit), as compiled .NET code does it; PowerShell's
    // own minus sign works out 0 - x, which gives +0 for 0 and quiets a NaN.
    public static string Negate(ulong bits) { double x = Double(bits); return D(-x); }
    public static string NegateSingle(uint bits) { float x = Single(bits); return F(-x); }
    static string F(float f) { return Hex8(Bits(f)); }

    // ---- exact arithmetic -----------------------------------------------------------
    public static long BitLength(BigInteger v) {
        if (v.Sign < 0) v = -v;
        long n = 0;
        while (v > ulong.MaxValue) { v >>= 64; n += 64; }
        ulong u = (ulong)v; while (u != 0) { u >>= 1; n++; }
        return n;
    }
    static BigInteger Pow2(long n) { return One << (int)n; }

    // The bits of the value nearest to q * 2^e (q >= 0; Sticky: the true value is a little
    // above), ties to even, subnormals kept, beyond the largest finite value infinity.
    public static ulong RoundToFormat(BigInteger q, long e, bool sticky, bool single, bool negative) {
        int p = single ? 24 : 53; long minLsb = single ? -149 : -1074; long emax = single ? 127 : 1023;
        int expBits = single ? 8 : 11; long bias = single ? 127 : 1023;
        ulong sign = negative ? (single ? 0x80000000UL : 0x8000000000000000UL) : 0;
        if (q.IsZero) return sign;
        long len = BitLength(q);
        long lsb = Math.Max(e + len - p, minLsb);
        long drop = lsb - e;
        BigInteger m;
        if (drop <= 0) m = q << (int)(-drop);
        else {
            m = q >> (int)drop;
            BigInteger rest = q - (m << (int)drop);
            BigInteger half = Pow2(drop - 1);
            int c = rest.CompareTo(half);
            if (c > 0 || (c == 0 && (sticky || !m.IsEven))) m += 1;
        }
        if (m == Pow2(p)) { m >>= 1; lsb++; }
        if (m.IsZero) return sign;
        long top = lsb + BitLength(m) - 1;
        ulong infinity = ((1UL << expBits) - 1) << (p - 1);
        if (top > emax) return sign | infinity;
        ulong mm = (ulong)m;
        if (BitLength(m) == p) return sign | ((ulong)(top + bias) << (p - 1)) | (mm - (1UL << (p - 1)));
        return sign | mm;
    }
    // The bits nearest to num / den (num >= 0, den > 0).
    public static ulong RoundRatio(BigInteger num, BigInteger den, bool single, bool negative) {
        if (num.IsZero) return RoundToFormat(0, 0, false, single, negative);
        long k = BitLength(den) - BitLength(num) + 70;
        BigInteger n2 = k >= 0 ? num << (int)k : num;
        BigInteger d2 = k >= 0 ? den : den << (int)(-k);
        BigInteger rem; BigInteger q = BigInteger.DivRem(n2, d2, out rem);
        return RoundToFormat(q, -k, !rem.IsZero, single, negative);
    }
    public static bool IsInfinityOrNaN(ulong bits, bool single) {
        return single ? ((bits & 0x7F800000UL) == 0x7F800000UL) : ((bits & 0x7FF0000000000000UL) == 0x7FF0000000000000UL);
    }
    // The exact value of finite bits: |value| = m * 2^e.
    public static void Exact(ulong bits, bool single, out BigInteger m, out long e, out bool negative) {
        if (single) {
            uint b = (uint)bits; int be = (int)((b >> 23) & 0xFF); m = b & 0x7FFFFF;
            if (be == 0) e = -149; else { m += 1 << 23; e = be - 150; }
            negative = (b >> 31) != 0;
        } else {
            int be = (int)((bits >> 52) & 0x7FF); m = bits & 0xFFFFFFFFFFFFFUL;
            if (be == 0) e = -1074; else { m += One << 52; e = be - 1075; }
            negative = (bits >> 63) != 0;
        }
    }
    // The magnitude rounded to a whole number, ties to even.
    static BigInteger RoundHalfEven(BigInteger m, long e) {
        if (e >= 0) return m << (int)e;
        BigInteger q = m >> (int)(-e); BigInteger rest = m - (q << (int)(-e)); BigInteger half = Pow2(-e - 1);
        int c = rest.CompareTo(half);
        if (c > 0 || (c == 0 && !q.IsEven)) q += 1;
        return q;
    }
    static BigInteger Two64 = One << 64;
    static string WholeHex(BigInteger v) { if (v.Sign < 0) v += Two64; return ((ulong)v).ToString("X16"); }
    static BigInteger Signed64(ulong bits) { return (long)bits; }

    // ---- decimal text -----------------------------------------------------------------
    // Reads text as SoftFloat's TextToDouble does: optional sign, digits with at most one
    // point, an optional exponent after E or D with an optional sign. Returns false for
    // other text. Value = (-1)^negative * digits * 10^power.
    static bool ParseDecimal(string text, out BigInteger digits, out long power, out bool negative) {
        digits = 0; power = 0; negative = false;
        int i = 0;
        if (i < text.Length && (text[i] == '-' || text[i] == '+')) { negative = text[i] == '-'; i++; }
        bool point = false, seen = false; StringBuilder sb = new StringBuilder();
        while (i < text.Length) {
            char c = text[i];
            if (c >= '0' && c <= '9') { seen = true; sb.Append(c); if (point) power--; }
            else if (c == '.' && !point) point = true;
            else break;
            i++;
        }
        if (!seen) return false;
        if (i < text.Length) {
            char c = text[i];
            if (c != 'E' && c != 'e' && c != 'D' && c != 'd') return false;
            i++;
            bool en = false;
            if (i < text.Length && (text[i] == '-' || text[i] == '+')) { en = text[i] == '-'; i++; }
            int start = i; long ex = 0;
            while (i < text.Length) {
                char d = text[i];
                if (d < '0' || d > '9') return false;
                if (ex < 1000000000L) ex = ex * 10 + (d - '0');
                i++;
            }
            if (i == start) return false;
            power += en ? -ex : ex;
        }
        digits = BigInteger.Parse(sb.ToString(), Invariant);
        return true;
    }
    // The status and bits SoftFloat's TextToDouble (TextToSingle) must give.
    public static string TextExpected(string text, bool single) {
        BigInteger digits; long power; bool negative;
        if (!ParseDecimal(text, out digits, out power, out negative)) return "13 " + (single ? "00000000" : "0000000000000000");
        ulong bits;
        long size = digits.IsZero ? 0 : digits.ToString().Length + power;
        if (digits.IsZero) bits = RoundToFormat(0, 0, false, single, negative);
        else if (size > 400) bits = RoundToFormat(1, 5000, false, single, negative);
        else if (size < -400) bits = RoundToFormat(0, 0, false, single, negative);
        else if (power >= 0) bits = RoundToFormat(digits * BigInteger.Pow(10, (int)power), 0, false, single, negative);
        else bits = RoundRatio(digits, BigInteger.Pow(10, (int)(-power)), single, negative);
        string status = IsInfinityOrNaN(bits, single) ? "6" : "0";
        return status + " " + (single ? Hex8((uint)bits) : Hex16(bits));
    }
    // The exact decimal digits of a finite non-zero value and the power of ten of the first.
    public static string ExactDigits(ulong bits, bool single, out long point) {
        BigInteger m; long e; bool negative; Exact(bits, single, out m, out e, out negative);
        string s;
        if (e >= 0) { s = (m << (int)e).ToString(); point = s.Length - 1; }
        else { s = (m * BigInteger.Pow(5, (int)(-e))).ToString(); point = s.Length - 1 + e; }
        return s;
    }
    // Rounds a digit string to count digits (half up, or ties to even); point grows on a carry.
    public static string RoundDigits(string d, int count, bool tiesToEven, ref long point) {
        if (d.Length <= count) return d;
        char[] k = d.Substring(0, count).ToCharArray();
        int next = d[count] - '0'; bool rest = false;
        for (int i = count + 1; i < d.Length; i++) if (d[i] != '0') { rest = true; break; }
        bool up = next > 5 || (next == 5 && (!tiesToEven || rest || (count > 0 && (k[count - 1] - '0') % 2 == 1)));
        if (!up) return count == 0 ? "0" : new string(k);
        int j = count - 1; while (j >= 0 && k[j] == '9') { k[j] = '0'; j--; }
        if (j < 0) { point++; return count == 0 ? "1" : ("1" + new string(k)).Substring(0, count); }
        k[j]++;
        return new string(k);
    }
    // CStr's form of a value for a digit count that oleaut32 does not offer (17 for a
    // Double): half up from the exact value, written by VarBstrFromR8's rule.
    public static string TextOf(ulong bits, bool single, int digits, string sign) {
        bool negative = single ? (bits >> 31) != 0 : (bits >> 63) != 0;
        string minus = negative ? "-" : "";
        if (single ? (bits & 0x7FFFFFFF) == 0 : (bits & 0x7FFFFFFFFFFFFFFFUL) == 0) return "0";
        long point; string d = ExactDigits(bits, single, out point); long unrounded = point;
        d = RoundDigits(d, digits, false, ref point).TrimEnd('0'); if (d.Length == 0) d = "0";
        if (unrounded < digits && d.Length - point - 1 <= digits) {
            if (point < 0) return minus + "0" + sign + new string('0', (int)(-point - 1)) + d;
            if (d.Length <= point + 1) return minus + d + new string('0', (int)(point + 1 - d.Length));
            return minus + d.Substring(0, (int)point + 1) + sign + d.Substring((int)point + 1);
        }
        string mant = d.Substring(0, 1) + (d.Length > 1 ? sign + d.Substring(1) : "");
        string p = Math.Abs(point).ToString(Invariant); if (p.Length < 2) p = "0" + p;
        return minus + mant + "E" + (point < 0 ? "-" : "+") + p;
    }
    [DllImport("oleaut32.dll")] static extern int VarBstrFromR8(double d, uint lcid, uint flags, [MarshalAs(UnmanagedType.BStr)] out string s);
    [DllImport("oleaut32.dll")] static extern int VarBstrFromR4(float f, uint lcid, uint flags, [MarshalAs(UnmanagedType.BStr)] out string s);
    [DllImport("oleaut32.dll")] static extern int VarCyFromR8(double d, out long cy);
    [DllImport("oleaut32.dll")] static extern int VarR8FromCy(long cy, out double d);
    [DllImport("oleaut32.dll")] static extern int VarDateFromR8(double d, out double date);
    // CStr through the 64-bit oleaut32, with the invariant locale (decimal sign "."), and a
    // negative zero written "0" as VB6 writes it (oleaut32 writes "-0"; Target-Design 8.4).
    public static string OleText(ulong bits, bool single) {
        if (single ? (bits & 0x7FFFFFFF) == 0 : (bits & 0x7FFFFFFFFFFFFFFFUL) == 0) return "0";
        string s; int hr = single ? VarBstrFromR4(Single((uint)bits), 0x7F, 0, out s) : VarBstrFromR8(Double(bits), 0x7F, 0, out s);
        return hr == 0 ? s : "hr " + hr.ToString("X");
    }

    // ---- Currency, Date, Decimal ----------------------------------------------------
    // Double to Currency: the exact value times 10,000, ties to even; error 6 beyond 64 bits.
    public static string CurrencyExpected(ulong bits) {
        if (IsInfinityOrNaN(bits, false)) return "6";
        BigInteger m; long e; bool negative; Exact(bits, false, out m, out e, out negative);
        BigInteger q = RoundHalfEven(m * 10000, e);
        if (negative) q = -q;
        if (q < -(One << 63) || q >= (One << 63)) return "6";
        return "0 " + WholeHex(q);
    }
    // The 64-bit oleaut32's VarCyFromR8, to show that the exact rule is its rule.
    // oleaut32 accepts a NaN (as the smallest Currency, and as a Date); SoftFloat's rule, like
    // VB6's for every value that is not a number, is error 6.
    public static string OleCurrency(ulong bits) {
        if (double.IsNaN(Double(bits))) return "6";
        long cy; int hr = VarCyFromR8(Double(bits), out cy);
        if (hr != 0) return "6";
        return "0 " + WholeHex(cy);
    }
    public static string OleCurrencyToDouble(long cy) { double d; VarR8FromCy(cy, out d); return D(d); }
    public static string OleDate(ulong bits) { if (double.IsNaN(Double(bits))) return "6"; double d; int hr = VarDateFromR8(Double(bits), out d); return hr == 0 ? "0 " + Hex16(bits) : "6"; }
    // Decimal (96-bit whole number, scale, sign) rounded once to a Double or a Single; error 5
    // for a record that is no Decimal (scale outside 0 to 28, a number of more than 96 bits),
    // as oleaut32's E_INVALIDARG.
    public static string DecimalToFloatExpected(BigInteger n, long scale, bool negative, bool single) {
        if (scale < 0 || scale > 28 || n >= (One << 96)) return "5";
        ulong bits = RoundRatio(n, BigInteger.Pow(10, (int)scale), single, negative);
        return "0 " + (single ? Hex8((uint)bits) : Hex16(bits));
    }
    // A Double (Single) as a Decimal: 15 (7) significant digits, then at most 28 decimal
    // places, ties to even each time, the smallest scale; error 6 beyond 96 bits.
    public static string FloatToDecimalExpected(ulong bits, bool single) {
        if (IsInfinityOrNaN(bits, single)) return "6";
        bool negative = single ? (bits >> 31) != 0 : (bits >> 63) != 0;
        if (single ? (bits & 0x7FFFFFFF) == 0 : (bits & 0x7FFFFFFFFFFFFFFFUL) == 0) return "0 " + Hex16(0) + " " + Hex16(0) + " 0 0";
        long point; string d = ExactDigits(bits, single, out point);
        d = RoundDigits(d, single ? 7 : 15, true, ref point).TrimEnd('0'); if (d.Length == 0) d = "0";
        long scale = d.Length - 1 - point;
        if (scale > 28) {
            long keep = d.Length - (scale - 28);
            if (keep < 0) return "0 " + Hex16(0) + " " + Hex16(0) + " 0 0";
            d = RoundDigits(d, (int)keep, true, ref point);
            if (d == "0") return "0 " + Hex16(0) + " " + Hex16(0) + " 0 0";
            d = d.TrimEnd('0'); scale = d.Length - 1 - point;
        }
        if (scale < 0) { d = d + new string('0', (int)(-scale)); scale = 0; }
        BigInteger n = BigInteger.Parse(d, Invariant);
        if (BitLength(n) > 96) return "6";
        return "0 " + Hex16((ulong)(n >> 64)) + " " + Hex16((ulong)(n & ulong.MaxValue)) + " " + scale.ToString(Invariant) + " " + (negative ? "1" : "0");
    }

    // ---- whole numbers ----------------------------------------------------------------
    // A double or float rounded to a whole number as 64 bits (d2w, s2w) or 128 bits (d2p, s2p).
    public static string ToWholeExpected(ulong bits, bool single, bool pair) {
        if (IsInfinityOrNaN(bits, single)) return "6";
        BigInteger m; long e; bool negative; Exact(bits, single, out m, out e, out negative);
        BigInteger q = RoundHalfEven(m, e); if (negative) q = -q;
        int width = pair ? 128 : 64;
        if (q < -(One << (width - 1)) || q >= (One << (width - 1))) return "6";
        if (!pair) return "0 " + WholeHex(q);
        BigInteger u = q.Sign < 0 ? q + (One << 128) : q;
        return "0 " + Hex16((ulong)(u >> 64)) + " " + Hex16((ulong)(u & ulong.MaxValue));
    }
    // VB6's \ and Mod on two Doubles of any size (DoubleWholeDivide, DoubleWholeModulo).
    public static string WholeDivisionExpected(ulong a, ulong b, bool remainder) {
        if (IsInfinityOrNaN(a, false) || IsInfinityOrNaN(b, false)) return "6 FFF8000000000000";
        BigInteger ma, mb; long ea, eb; bool na, nb;
        Exact(a, false, out ma, out ea, out na); Exact(b, false, out mb, out eb, out nb);
        BigInteger x = RoundHalfEven(ma, ea), y = RoundHalfEven(mb, eb);
        if (y.IsZero) return "11 FFF8000000000000";
        BigInteger r; BigInteger q = BigInteger.DivRem(x, y, out r);
        ulong bits = remainder ? RoundToFormat(r, 0, false, false, na && !r.IsZero) : RoundToFormat(q, 0, false, false, (na != nb) && !q.IsZero);
        return "0 " + Hex16(bits);
    }
    // A whole number (64 or 128 bits, two's complement) rounded once to a Double or Single.
    public static string WholeToFloatExpected(BigInteger v, bool single) {
        ulong bits = RoundToFormat(BigInteger.Abs(v), 0, false, single, v.Sign < 0);
        return single ? Hex8((uint)bits) : Hex16(bits);
    }

    // ---- ^ : the SSE2 twin of SoftFloat's algorithm ---------------------------------
    public struct DD { public double H, L; public DD(double h, double l) { H = h; L = l; } }
    static void TwoSum(double a, double b, out double s, out double e) { s = a + b; double bb = s - a; e = (a - (s - bb)) + (b - bb); }
    static void Split(double a, out double h, out double l) { double c = 134217729.0 * a; h = c - (c - a); l = a - h; }
    static void TwoProd(double a, double b, out double p, out double e) {
        p = a * b; double ah, al, bh, bl; Split(a, out ah, out al); Split(b, out bh, out bl);
        e = ((ah * bh - p) + ah * bl + al * bh) + al * bl;
    }
    static DD Mul(DD x, DD y) {
        double p, e; TwoProd(x.H, y.H, out p, out e);
        double t1 = x.H * y.L; double t2 = x.L * y.H; double t = t1 + t2; e = e + t;
        double h, l; TwoSum(p, e, out h, out l); return new DD(h, l);
    }
    static DD MulD(DD x, double d) {
        double p, e; TwoProd(x.H, d, out p, out e); double t = x.L * d; e = e + t;
        double h, l; TwoSum(p, e, out h, out l); return new DD(h, l);
    }
    static DD Add(DD x, DD y) {
        double s, e, t, f; TwoSum(x.H, y.H, out s, out e); TwoSum(x.L, y.L, out t, out f);
        e = e + t; TwoSum(s, e, out s, out e); e = e + f; double h, l; TwoSum(s, e, out h, out l); return new DD(h, l);
    }
    static DD AddD(DD x, double d) { double s, e; TwoSum(x.H, d, out s, out e); e = e + x.L; double h, l; TwoSum(s, e, out h, out l); return new DD(h, l); }
    static DD Neg(DD x) { return new DD(-x.H, -x.L); }
    static DD Div(DD x, DD y) {
        double q1 = x.H / y.H; DD r = Add(x, Neg(MulD(y, q1)));
        double q2 = r.H / y.H; r = Add(r, Neg(MulD(y, q2)));
        double q3 = r.H / y.H; double a, b; TwoSum(q1, q2, out a, out b);
        return AddD(new DD(a, b), q3);
    }
    static DD Hex(string text) { return new DD(Double(Convert.ToUInt64(text.Substring(0, 16), 16)), Double(Convert.ToUInt64(text.Substring(17, 16), 16))); }
    static string[] OddInverse = {
        "3FF0000000000000 0000000000000000", "3FD5555555555555 3C75555555555555", "3FC999999999999A BC6999999999999A",
        "3FC2492492492492 3C62492492492492", "3FBC71C71C71C71C 3C5C71C71C71C71C", "3FB745D1745D1746 BC4745D1745D1746",
        "3FB3B13B13B13B14 BC53B13B13B13B14", "3FB1111111111111 3C31111111111111", "3FAE1E1E1E1E1E1E 3C2E1E1E1E1E1E1E",
        "3FAAF286BCA1AF28 3C4AF286BCA1AF28", "3FA8618618618618 3C48618618618618", "3FA642C8590B2164 3C3642C8590B2164",
        "3FA47AE147AE147B BC2EB851EB851EB8", "3FA2F684BDA12F68 3C42F684BDA12F68", "3FA1A7B9611A7B96 3C21A7B9611A7B96",
        "3FA0842108421084 3C30842108421084", "3F9F07C1F07C1F08 BC2F07C1F07C1F08", "3F9D41D41D41D41D 3C30750750750750",
        "3F9BACF914C1BAD0 BC3BACF914C1BAD0", "3F9A41A41A41A41A 3C30690690690690", "3F98F9C18F9C18FA BC2F3831F3831F38",
        "3F97D05F417D05F4 3C17D05F417D05F4", "3F96C16C16C16C17 BC2F49F49F49F49F" };
    static string[] FactorialInverse = {
        "3FF0000000000000 0000000000000000", "3FF0000000000000 0000000000000000", "3FE0000000000000 0000000000000000",
        "3FC5555555555555 3C65555555555555", "3FA5555555555555 3C45555555555555", "3F81111111111111 3C01111111111111",
        "3F56C16C16C16C17 BBEF49F49F49F49F", "3F2A01A01A01A01A 3B6A01A01A01A01A", "3EFA01A01A01A01A 3B3A01A01A01A01A",
        "3EC71DE3A556C734 BB6C154F8DDC6C00", "3E927E4FB7789F5C 3B3CBBC05B4FA99A", "3E5AE64567F544E4 BAFC062E06D1F209" };
    const string Ln2Hex = "3FE62E42FEFA39EF 3C7ABC9E3B39803F";
    // The exact (h + l) * 2^k rounded once to a Double.
    static ulong RoundDD(DD x, long k) {
        BigInteger mh, ml; long eh, el; bool nh, nl;
        if (x.H == 0) return Bits(x.H);
        Exact(Bits(x.H), false, out mh, out eh, out nh); if (nh) mh = -mh;
        if (x.L == 0) { ml = 0; el = eh; } else { Exact(Bits(x.L), false, out ml, out el, out nl); if (nl) ml = -ml; }
        long e = Math.Min(eh, el);
        BigInteger sum = (mh << (int)(eh - e)) + (ml << (int)(el - e));
        return RoundToFormat(BigInteger.Abs(sum), e + k, false, false, sum.Sign < 0);
    }
    static ulong DefaultNaN = 0xFFF8000000000000UL;
    // x ^ y as SoftFloat's DoublePower works it out, here in SSE2 double arithmetic.
    public static string PowerTwin(ulong xb, ulong yb) {
        double x = Double(xb), y = Double(yb);
        if (double.IsNaN(x) || double.IsNaN(y) || double.IsInfinity(x) || double.IsInfinity(y)) return "6 " + Hex16(DefaultNaN);
        if (y == 0) return "0 " + D(1.0);
        bool whole = Math.Floor(y) == y; bool odd = whole && Math.Abs(y) < 9007199254740992.0 && Math.Abs(y) % 2 == 1;
        if (x == 0) {
            if (y < 0) return "5 " + D(double.PositiveInfinity);
            return "0 " + D((odd && (xb >> 63) != 0) ? -0.0 : 0.0);
        }
        bool negative = false;
        if (x < 0) { if (!whole) return "5 " + Hex16(DefaultNaN); negative = odd; }
        if (Math.Abs(y) < Double(0x20B0000000000000UL)) return "0 " + D(negative ? -1.0 : 1.0);   // |y| < 2^-500
        BigInteger mm; long me; bool mn; Exact(xb & 0x7FFFFFFFFFFFFFFFUL, false, out mm, out me, out mn);
        long len = BitLength(mm); long e = me + len - 1;
        double m = Double(((ulong)(mm << (int)(53 - len)) & 0xFFFFFFFFFFFFFUL) | 0x3FF0000000000000UL);
        ulong r; int status;
        if (whole && Math.Abs(y) < 2147483648.0) r = WholePower(m, e, (long)y, out status);
        else r = GeneralPower(m, e, y, out status);
        if (negative) r |= 0x8000000000000000UL;
        return status.ToString(Invariant) + " " + Hex16(r);
    }
    static ulong WholePower(double m, long e, long n, out int status) {
        status = 0; DD b; long eb;
        if (n < 0) { b = Div(new DD(1.0, 0.0), new DD(m, 0.0)); if (b.H < 1.0) { b = new DD(b.H * 2, b.L * 2); eb = -e - 1; } else eb = -e; }
        else { b = new DD(m, 0.0); eb = e; }
        long count = Math.Abs(n); DD r = new DD(1.0, 0.0); long er = 0;
        while (true) {
            if ((count & 1) != 0) { r = Mul(r, b); er += eb; if (r.H >= 2.0) { r = new DD(r.H * 0.5, r.L * 0.5); er += 1; } }
            count >>= 1;
            if (count == 0) break;
            b = Mul(b, b); eb = 2 * eb;
            if (b.H >= 2.0) { b = new DD(b.H * 0.5, b.L * 0.5); eb += 1; }
            if (eb > 4096 || eb < -4096) { er = eb > 0 ? 4097 : -4097; break; }
        }
        if (er > 4096) { status = 6; return Bits(double.PositiveInfinity); }
        if (er < -4096) return 0;
        ulong res = RoundDD(r, er); if (IsInfinityOrNaN(res, false)) status = 6; return res;
    }
    static ulong GeneralPower(double m, long e, double y, out int status) {
        status = 0;
        if (m > Double(0x3FF6A09E667F3BCDUL)) { m = m * 0.5; e = e + 1; }
        double num = m - 1.0; double dh, dl; TwoSum(m, 1.0, out dh, out dl);
        DD s = Div(new DD(num, 0.0), new DD(dh, dl)); DD z = Mul(s, s);
        DD p = Hex(OddInverse[22]);
        for (int k = 21; k >= 0; k--) p = Add(Mul(p, z), Hex(OddInverse[k]));
        DD lnm = Mul(s, p); lnm = new DD(lnm.H * 2, lnm.L * 2);
        DD ln2 = Hex(Ln2Hex);
        DD l = Add(MulD(ln2, (double)e), lnm);
        if (Math.Abs(y) >= 18446744073709551616.0) {   // |y| >= 2^64: decided without splitting y
            if (l.H == 0) return Bits(1.0);
            if ((l.H < 0) != (y < 0)) return 0;
            status = 6; return Bits(double.PositiveInfinity);
        }
        DD t = MulD(l, y);
        if (t.H > 1000.0) { status = 6; return Bits(double.PositiveInfinity); }
        if (t.H < -1000.0) return 0;
        double kk = t.H * Double(0x3FF71547652B82FEUL); kk = kk + 6755399441055744.0; kk = kk - 6755399441055744.0;
        DD r = Add(t, Neg(MulD(ln2, kk)));
        r = new DD(r.H * 0.00390625, r.L * 0.00390625);
        DD q = Hex(FactorialInverse[11]);
        for (int k = 10; k >= 0; k--) q = Add(Mul(q, r), Hex(FactorialInverse[k]));
        for (int i = 0; i < 8; i++) q = Mul(q, q);
        ulong res = RoundDD(q, (long)kk); if (IsInfinityOrNaN(res, false)) status = 6; return res;
    }

    // ---- ^ : exact error -------------------------------------------------------------
    const int FB = 320;
    static BigInteger FOne = One << FB;
    static BigInteger FLn2 = Ln2Fixed(FB);
    static BigInteger Ln2Fixed(int bits) {
        BigInteger sum = 0; BigInteger scale = One << (bits + 20);
        for (int k = 1; k < bits + 40; k++) sum += scale / (new BigInteger(k) << k);
        return sum >> 20;
    }
    // ln|x| in fixed point (FB bits) for a finite non-zero Double.
    static BigInteger LnFixed(ulong xb) {
        BigInteger m; long e; bool n; Exact(xb & 0x7FFFFFFFFFFFFFFFUL, false, out m, out e, out n);
        long len = BitLength(m); e = e + len - 1;                 // |x| = (m / 2^(len-1)) * 2^e
        BigInteger mf = (m << FB) >> (int)(len - 1);
        BigInteger s = ((mf - FOne) << FB) / (mf + FOne);
        BigInteger z = (s * s) >> FB; BigInteger term = s; BigInteger sum = 0;
        for (int k = 0; ; k++) { BigInteger add = term / (2 * k + 1); if (add.IsZero) break; sum += add; term = (term * z) >> FB; }
        return 2 * sum + FLn2 * e;
    }
    // |result - x^y| in units of the last place of the exact power (a double), or -1 when
    // the result's overflow status disagrees with the exact power.
    public static double PowerError(ulong xb, ulong yb, ulong rb, int status) {
        double x = Double(xb), y = Double(yb);
        BigInteger vn, vd;
        // 0 ^ y and x ^ 0 are exact: 0 or 1.
        if (x == 0 || y == 0) { double exact = y == 0 ? 1.0 : 0.0; return Math.Abs(Double(rb)) == exact && status == 0 ? 0 : 1e9; }
        bool whole = Math.Floor(y) == y;
        if (whole && Math.Abs(y) <= 4000) {
            BigInteger m; long e; bool n; Exact(xb & 0x7FFFFFFFFFFFFFFFUL, false, out m, out e, out n);
            long an = (long)Math.Abs(y); BigInteger pm = BigInteger.Pow(m, (int)an); long pe = e * an;
            if (y >= 0) { if (pe >= 0) { vn = pm << (int)pe; vd = 1; } else { vn = pm; vd = One << (int)(-pe); } }
            else { if (pe >= 0) { vn = 1; vd = pm << (int)pe; } else { vn = One << (int)(-pe); vd = pm; } }
        } else {
            BigInteger lnx = LnFixed(xb);
            BigInteger my; long ey; bool yn; Exact(yb, false, out my, out ey, out yn); if (yn) my = -my;
            BigInteger t = lnx * my; t = ey >= 0 ? t << (int)ey : t >> (int)(-ey);
            if (t > FLn2 * 1100) return status == 6 ? 0 : -1;
            if (t < -FLn2 * 1200) return BitConverter.Int64BitsToDouble((long)(rb & 0x7FFFFFFFFFFFFFFFUL)) == 0 ? 0 : 1e9;
            BigInteger half = FLn2 >> 1;
            BigInteger k = BigInteger.Divide(t + half, FLn2); if ((t + half).Sign < 0 && !((t + half) % FLn2).IsZero) k -= 1;
            BigInteger rr = t - k * FLn2;
            BigInteger term = FOne, sum = 0;
            for (int i = 1; !term.IsZero; i++) { sum += term; term = ((term * rr) >> FB) / i; }
            long kk = (long)k; vn = sum; vd = FOne;
            if (kk >= 0) vn <<= (int)kk; else vd <<= (int)(-kk);
        }
        // Overflow: the exact power at or above 2^1024 - 2^970 (the rounding boundary).
        bool overflows = vn * Pow2(54) >= vd * ((One << 1078) - Pow2(1024));
        if (status == 6) return overflows ? 0 : -1;
        if (overflows) return -1;
        long top = BitLength(vn) - BitLength(vd);
        if (vn < (vd << (int)Math.Max(0, top)) && top >= 0) top--;
        else if (top < 0 && (vn << (int)(-top)) < vd) top--;
        long ulpExp = Math.Max(top - 52, -1074);
        BigInteger rm; long re; bool rn; Exact(rb & 0x7FFFFFFFFFFFFFFFUL, false, out rm, out re, out rn);
        long sh = Math.Min(Math.Min(re, ulpExp), 0);
        BigInteger diff = BigInteger.Abs(((rm << (int)(re - sh)) * vd) - (vn << (int)(-sh)));
        BigInteger unit = vd << (int)(ulpExp - sh);
        return (double)(diff * 1000000 / unit) / 1000000.0;
    }

    // ---- random values ------------------------------------------------------------------
    static ulong RandomBits() { byte[] b = new byte[8]; Rng.NextBytes(b); return BitConverter.ToUInt64(b, 0); }
    // A finite Double: random bits, or random bits with an exponent near 1, or near another.
    public static ulong RandomDouble(int spread) {
        while (true) {
            ulong b = RandomBits();
            if (spread > 0) b = (b & 0x800FFFFFFFFFFFFFUL) | ((ulong)(1023 - spread + Rng.Next(2 * spread + 1)) << 52);
            if (!IsInfinityOrNaN(b, false)) return b;
        }
    }
    public static uint RandomSingle(int spread) {
        while (true) {
            uint b = (uint)RandomBits();
            if (spread > 0) b = (b & 0x807FFFFFu) | ((uint)(127 - spread + Rng.Next(2 * spread + 1)) << 23);
            if (!IsInfinityOrNaN(b, true)) return b;
        }
    }
    // A pair for addition: the second near the first in size, or anywhere.
    static void RandomPair(out ulong a, out ulong b) {
        int kind = Rng.Next(4);
        a = RandomDouble(kind == 0 ? 0 : 60);
        if (kind == 2) { long ea = (long)((a >> 52) & 0x7FF); long eb = Math.Max(1, Math.Min(2046, ea - Rng.Next(-60, 61))); b = (RandomBits() & 0x800FFFFFFFFFFFFFUL) | ((ulong)eb << 52); }
        else if (kind == 3) { b = (a ^ (RandomBits() & 0x8000000000003FFFUL)); }   // near cancellation
        else b = RandomDouble(kind == 0 ? 0 : 60);
    }
    static void RandomSinglePair(out uint a, out uint b) {
        int kind = Rng.Next(4);
        a = RandomSingle(kind == 0 ? 0 : 30);
        if (kind == 2) { int ea = (int)((a >> 23) & 0xFF); int eb = Math.Max(1, Math.Min(254, ea - Rng.Next(-30, 31))); b = ((uint)RandomBits() & 0x807FFFFFu) | ((uint)eb << 23); }
        else if (kind == 3) { b = a ^ ((uint)RandomBits() & 0x800000FFu); }
        else b = RandomSingle(kind == 0 ? 0 : 30);
    }

    // ---- generating the random cases ---------------------------------------------------
    // Random pairs for the four operations and compare, Double and Single.
    public static void AddArithmetic(int count) {
        string[] dops = { "dadd", "dsub", "dmul", "ddiv", "dcmp" };
        foreach (string op in dops) {
            for (int i = 0; i < count; i++) {
                ulong a, b; RandomPair(out a, out b);
                double x = Double(a), y = Double(b);
                if (op == "dcmp") { Add(op + " " + Hex16(a) + " " + Hex16(b), (x < y ? -1 : x > y ? 1 : 0).ToString(Invariant)); continue; }
                double r = op == "dadd" ? x + y : op == "dsub" ? x - y : op == "dmul" ? x * y : x / y;
                Add(op + " " + Hex16(a) + " " + Hex16(b), DoubleStatus(op, x, y, r) + " " + D(r));
            }
        }
        string[] sops = { "sadd", "ssub", "smul", "sdiv", "scmp" };
        foreach (string op in sops) {
            for (int i = 0; i < count; i++) {
                uint a, b; RandomSinglePair(out a, out b);
                float x = Single(a), y = Single(b);
                if (op == "scmp") { Add(op + " " + Hex8(a) + " " + Hex8(b), (x < y ? -1 : x > y ? 1 : 0).ToString(Invariant)); continue; }
                Add(op + " " + Hex8(a) + " " + Hex8(b), SingleExpected(op, x, y));
            }
        }
    }
    // VB6's status for a Double operation's SSE2 result.
    public static string DoubleStatus(string op, double x, double y, double r) {
        if (op == "ddiv" && y == 0 && x != 0 && !double.IsNaN(x)) return "11";
        return (double.IsNaN(r) || double.IsInfinity(r)) ? "6" : "0";
    }
    // A Single operation's expected line: the float result, or the double result when the
    // float overflows from finite operands (FloatWidened).
    public static string SingleExpected(string op, float x, float y) {
        float r = op == "sadd" ? (float)(x + y) : op == "ssub" ? (float)(x - y) : op == "smul" ? (float)(x * y) : (float)(x / y);
        if (op == "sdiv" && y == 0 && x != 0 && !float.IsNaN(x)) return "11 " + F(r);
        if (float.IsInfinity(r) && !float.IsInfinity(x) && !float.IsInfinity(y) && !float.IsNaN(x) && !float.IsNaN(y)) {
            double dx = x, dy = y;
            double w = op == "sadd" ? dx + dy : op == "ssub" ? dx - dy : op == "smul" ? dx * dy : dx / dy;
            return (double.IsInfinity(w) ? "6 " : "1 ") + D(w);
        }
        return ((float.IsNaN(r) || float.IsInfinity(r)) ? "6 " : "0 ") + F(r);
    }
    // Random conversions between the kinds.
    public static void AddConversions(int count) {
        for (int i = 0; i < count; i++) { ulong a = RandomDouble(i % 2 == 0 ? 0 : 140); float f = (float)Double(a); Add("d2s " + Hex16(a), ((float.IsInfinity(f) ? "6 " : "0 ") + F(f))); }
        for (int i = 0; i < count; i++) { uint a = RandomSingle(0); Add("s2d " + Hex8(a), D((double)Single(a))); }
        for (int i = 0; i < count; i++) {
            ulong w = RandomBits() >> Rng.Next(64); if (Rng.Next(2) == 0) w = (ulong)(-(long)w);
            BigInteger v = (long)w; double sse = (double)(long)w;
            string exact = WholeToFloatExpected(v, false);
            Add("w2d " + Hex16(w), exact == D(sse) ? exact : "oracle disagrees: exact " + exact + " SSE2 " + D(sse));
            float sse32 = (float)(long)w; string exact32 = WholeToFloatExpected(v, true);
            Add("w2s " + Hex16(w), exact32 == F(sse32) ? exact32 : "oracle disagrees: exact " + exact32 + " SSE2 " + F(sse32));
        }
        for (int i = 0; i < count; i++) {
            ulong hi = RandomBits() >> Rng.Next(64), lo = RandomBits(); if (Rng.Next(2) == 0) hi = ~hi;
            BigInteger v = ((BigInteger)(long)hi << 64) + lo;
            Add("p2d " + Hex16(hi) + " " + Hex16(lo), WholeToFloatExpected(v, false));
            Add("p2s " + Hex16(hi) + " " + Hex16(lo), WholeToFloatExpected(v, true));
        }
        for (int i = 0; i < count; i++) {
            ulong a = RandomDouble(Rng.Next(2) == 0 ? 70 : 140); uint s = RandomSingle(Rng.Next(2) == 0 ? 40 : 80);
            Add("d2w " + Hex16(a), ToWholeExpected(a, false, false));
            Add("d2p " + Hex16(a), ToWholeExpected(a, false, true));
            Add("s2w " + Hex8(s), ToWholeExpected(s, true, false));
            Add("s2p " + Hex8(s), ToWholeExpected(s, true, true));
        }
        for (int i = 0; i < count; i++) {
            ulong a = Rng.Next(3) == 0 ? Bits((Math.Floor((Rng.NextDouble() - 0.5) * 2e12) + 0.5) / 10000.0) : RandomDouble(55);
            string exact = CurrencyExpected(a), ole = OleCurrency(a);
            Add("d2c " + Hex16(a), exact == ole ? exact : "oracle disagrees: exact " + exact + " oleaut32 " + ole);
            long c = (long)(RandomBits() >> Rng.Next(64)); if (Rng.Next(2) == 0) c = -c;
            double back = (double)c / 10000.0; string oleBack = OleCurrencyToDouble(c);
            Add("c2d " + WholeHex(c), D(back) == oleBack ? D(back) : "oracle disagrees: SSE2 " + D(back) + " oleaut32 " + oleBack);
        }
        for (int i = 0; i < count; i++) {
            double d = (Rng.NextDouble() - 0.4) * 5e6; ulong a = Bits(d);
            Add("d2date " + Hex16(a), OleDate(a));
        }
    }
    // Random \ and Mod of Doubles of any size.
    public static void AddWholeDivision(int count) {
        for (int i = 0; i < count; i++) {
            ulong a = RandomDouble(Rng.Next(2) == 0 ? 300 : 1000); ulong b = Rng.Next(3) == 0 ? Bits((double)Rng.Next(1, 100)) : RandomDouble(Rng.Next(2) == 0 ? 100 : 1000);
            Add("dwdiv " + Hex16(a) + " " + Hex16(b), WholeDivisionExpected(a, b, false));
            Add("dwmod " + Hex16(a) + " " + Hex16(b), WholeDivisionExpected(a, b, true));
        }
    }
    // Random Decimal conversions both ways.
    public static void AddDecimal(int count) {
        for (int i = 0; i < count; i++) {
            byte[] b = new byte[13]; Rng.NextBytes(b); b[12] = 0;
            BigInteger n = new BigInteger(b) >> Rng.Next(96); int scale = Rng.Next(29); bool negative = Rng.Next(2) == 0;
            string line = " " + Hex16((ulong)(n >> 64)) + " " + Hex16((ulong)(n & ulong.MaxValue)) + " " + scale.ToString(Invariant) + " " + (negative ? "1" : "0");
            Add("dec2d" + line, DecimalToFloatExpected(n, scale, negative, false));
            Add("dec2s" + line, DecimalToFloatExpected(n, scale, negative, true));
            ulong a = Bits((Rng.NextDouble() - 0.5) * Math.Pow(10, Rng.Next(-32, 30)));
            Add("d2dec " + Hex16(a), FloatToDecimalExpected(a, false));
            uint s = Bits((float)((Rng.NextDouble() - 0.5) * Math.Pow(10, Rng.Next(-32, 30))));
            Add("s2dec " + Hex8(s), FloatToDecimalExpected(s, true));
        }
    }
    // Decimal text both ways: round trips, random texts, exact halfway texts and their
    // neighbours, and CStr's text against oleaut32.
    public static void AddText(int count) {
        for (int i = 0; i < count; i++) {
            ulong a = RandomDouble(i % 3 == 0 ? 0 : 200);
            // Round trip: 17 significant digits always name the Double.
            string t17 = Double(a).ToString("E16", Invariant);
            Add("t2d " + t17, TextExpected(t17, false));
            string ole = OleText(a, false);
            Add("d2t " + Hex16(a) + " 15 .", ole);
            Add("d2t " + Hex16(a) + " 17 .", TextOf(a, false, 17, "."));
            uint s = RandomSingle(i % 3 == 0 ? 0 : 50);
            string t9 = ((double)Single(s)).ToString("E8", Invariant);
            Add("t2s " + t9, TextExpected(t9, true));
            Add("s2t " + Hex8(s) + " 7 .", OleText(s, true));
            // Random decimal text.
            StringBuilder sb = new StringBuilder();
            int digits = Rng.Next(1, 30);
            for (int k = 0; k < digits; k++) sb.Append((char)('0' + Rng.Next(10)));
            if (Rng.Next(2) == 0) sb.Insert(Rng.Next(sb.Length + 1), '.');
            string rt = sb.ToString() + "E" + (Rng.Next(-340, 320)).ToString(Invariant);
            if (rt.StartsWith(".E")) rt = "0" + rt;
            Add("t2d " + rt, TextExpected(rt, false));
            Add("t2s " + rt, TextExpected(rt, true));
            // Exactly halfway between two neighbours, and just above and below.
            ulong lo = RandomDouble(i % 2 == 0 ? 0 : 200) & 0x7FFFFFFFFFFFFFFFUL;
            if (lo == 0x7FEFFFFFFFFFFFFFUL) continue;
            string half = Halfway(lo, false);
            Add("t2d " + half, TextExpected(half, false));
            Add("t2d " + half + "0000001", TextExpected(half + "0000001", false));
            string below = JustBelow(half);
            Add("t2d " + below, TextExpected(below, false));
            uint ls = RandomSingle(i % 2 == 0 ? 0 : 60) & 0x7FFFFFFFu;
            if (ls == 0x7F7FFFFFu) continue;
            string halfs = Halfway(ls, true);
            Add("t2s " + halfs, TextExpected(halfs, true));
            Add("t2s " + JustBelow(halfs), TextExpected(JustBelow(halfs), true));
        }
    }
    // The exact decimal text of the point halfway between a positive value and the next.
    public static string Halfway(ulong bits, bool single) {
        BigInteger m; long e; bool n; Exact(bits, single, out m, out e, out n);
        BigInteger mid = 2 * m + 1; long me = e - 1;     // mid * 2^me
        string s; long point;
        if (me >= 0) { s = (mid << (int)me).ToString(); return s; }
        s = (mid * BigInteger.Pow(5, (int)(-me))).ToString();
        point = -me;  // the value is s * 10^-point
        if (s.Length > point) return s.Substring(0, s.Length - (int)point) + "." + s.Substring(s.Length - (int)point);
        return "0." + new string('0', (int)(point - s.Length)) + s;
    }
    // The decimal text one unit of its last digit below (the text has a non-zero last digit).
    public static string JustBelow(string text) {
        char[] c = text.ToCharArray(); int i = c.Length - 1;
        while (i >= 0) { if (c[i] == '.') { i--; continue; } if (c[i] > '0') { c[i]--; break; } c[i] = '9'; i--; }
        return new string(c);
    }
    // Random and special powers: whole exponents up to +-1,100 and beyond, bases near 2^996
    // and above, subnormal results, fractional exponents.
    public static void AddPower(int count) {
        for (int i = 0; i < count; i++) {
            double x, y;
            switch (i % 9) {
                case 0: x = Math.Exp((Rng.NextDouble() - 0.5) * 4); y = Rng.Next(-1100, 1101); break;
                case 1: x = 1 + (Rng.NextDouble() - 0.5) * 1e-6; y = Rng.Next(-2000000000, 2000000000); break;
                case 2: x = Math.Pow(2, 996 + Rng.Next(0, 28)) * (1 + Rng.NextDouble()); y = Rng.Next(-3, 4); break;
                case 3: x = Rng.Next(2, 20); y = -Rng.Next(250, 1100); break;
                case 4: x = Rng.NextDouble() * 100; y = (Rng.NextDouble() - 0.5) * 40; break;
                case 5: x = 1 + (Rng.NextDouble() - 0.5) * 1e-10; y = (Rng.NextDouble() - 0.5) * 1e12; break;
                case 6: x = Math.Pow(10, (Rng.NextDouble() - 0.5) * 600); y = (Rng.NextDouble() - 0.5) * 2.2; break;
                case 7: x = -(1 + Rng.NextDouble()); y = Rng.Next(-1500, 1500) * (Rng.Next(4) == 0 ? 1e6 : 1); break;
                // x within about 2^-40 of 1 and |y| from 2^31 to 2^63, whole or not: the
                // range rules for exponents of 2^31 and more meet results in range.
                default:
                    x = 1 + (Rng.NextDouble() - 0.5) * Math.Pow(2, -39 - Rng.Next(0, 16));
                    y = Math.Pow(2, 31 + 32 * Rng.NextDouble()) * (Rng.Next(2) == 0 ? -1 : 1);
                    if (Rng.Next(2) == 0) y = Math.Floor(y);
                    break;
            }
            Add("dpow " + D(x) + " " + D(y), PowerTwin(Bits(x), Bits(y)));
        }
    }
    // A Whole operation timing case: its result is shown, not compared.
    public static void AddMeasure(int count) { Add("measure " + count.ToString(Invariant), "*"); }

    // ---- comparing -----------------------------------------------------------------------
    public class Group { public string Operation; public int Cases; public List<string> Failures = new List<string>(); public int FailureCount; }
    // The count of result lines after the last case in the last Compare.
    public static int ExtraResults;
    // Compares results.txt with expected.txt, line by line with cases.txt; one group per
    // operation. A "*" line is not compared. The power groups also check the error against
    // the exact power. With Flip, the first result of each operation has one bit changed
    // first (the negative control; the exact power is then not checked).
    public static List<Group> Compare(string folder, bool flip, out string notes, out int resultCount) {
        Dictionary<string, Group> groups = new Dictionary<string, Group>(); List<Group> order = new List<Group>();
        StringBuilder sb = new StringBuilder(); double worst = 0; string worstCase = ""; int notNearest = 0, powerChecked = 0;
        resultCount = 0;
        using (StreamReader cases = new StreamReader(Path.Combine(folder, "cases.txt")))
        using (StreamReader expectedLines = new StreamReader(Path.Combine(folder, "expected.txt")))
        using (StreamReader results = new StreamReader(Path.Combine(folder, "results.txt"), Encoding.Default)) {
            while (true) {
                string line = cases.ReadLine(); if (line == null) break;
                string expected = expectedLines.ReadLine();
                string got = results.ReadLine();
                if (got == null) got = "(no result)"; else resultCount++;
                string op = line.Substring(0, line.IndexOf(' '));
                Group g; bool firstOfGroup = false;
                if (!groups.TryGetValue(op, out g)) { g = new Group(); g.Operation = op; groups[op] = g; order.Add(g); firstOfGroup = true; }
                g.Cases++;
                if (expected == "*") { if (!flip) sb.AppendLine(op + ": " + got); continue; }
                if (flip && firstOfGroup) got = FlipBit(got);
                if (got != expected) {
                    g.FailureCount++;
                    if (g.Failures.Count < 20) g.Failures.Add(line + ": got '" + got + "', expected '" + expected + "'");
                    continue;
                }
                if (op != "dpow" || flip) continue;
                string[] c = line.Split(' '); string[] r = got.Split(' ');
                int status = int.Parse(r[0], Invariant);
                if (status == 5) continue;
                if (IsInfinityOrNaN(Convert.ToUInt64(c[1], 16), false) || IsInfinityOrNaN(Convert.ToUInt64(c[2], 16), false)) continue;
                double err = PowerError(Convert.ToUInt64(c[1], 16), Convert.ToUInt64(c[2], 16), Convert.ToUInt64(r[1], 16), status);
                powerChecked++;
                if (err < 0 || err > 1.0) { g.FailureCount++; if (g.Failures.Count < 20) g.Failures.Add(line + ": " + got + " is " + (err < 0 ? "wrong about overflow" : err.ToString("R", Invariant) + " units from the exact power")); }
                if (err > 0.5) notNearest++;
                if (err > worst) { worst = err; worstCase = line + " -> " + got; }
            }
            // Result lines beyond the last case: the program wrote more than one per case.
            int extra = 0; while (results.ReadLine() != null) extra++;
            ExtraResults = extra;
        }
        if (powerChecked > 0) sb.AppendLine("^ against the exact power: " + powerChecked + " results, largest error " + worst.ToString("0.000000", Invariant) + " units in the last place (" + worstCase + "), " + notNearest + " not the nearest Double");
        notes = sb.ToString();
        return order;
    }
    // Negative control: one bit of the first result of each operation is changed; returns
    // the operations whose change was not caught.
    public static List<string> NegativeControl(string folder) {
        string notes; int count; List<string> missed = new List<string>();
        foreach (Group g in Compare(folder, true, out notes, out count)) if (g.Operation != "measure" && g.FailureCount == 0) missed.Add(g.Operation);
        return missed;
    }
    // A result line with its last hex digit's lowest bit changed (or a changed status).
    static string FlipBit(string line) {
        char[] c = line.ToCharArray();
        for (int i = c.Length - 1; i >= 0; i--) {
            if (Uri.IsHexDigit(c[i])) { c[i] = "0123456789ABCDEF"[Convert.ToInt32(c[i].ToString(), 16) ^ 1]; return new string(c); }
        }
        return line + "x";
    }
}
