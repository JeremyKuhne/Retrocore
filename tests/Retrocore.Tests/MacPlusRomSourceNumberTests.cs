// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Macintosh;
using System.Buffers.Binary;
using System.Globalization;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the packages for numbers in the Macintosh Plus's ROM, as its native source has them: arithmetic against
///  .NET's, which follows the same standard, elementary functions, and numbers as text. Each routine keeps the registers
///  its <c>Keeps:</c> lists all the while. The ROM is the source's own build without a dump.
/// </summary>
[TestClass]
public sealed class MacPlusRomSourceNumberTests
{
    private const int Arithmetic = 0xA9EB;
    private const int Elementary = 0xA9EC;
    private const int Text = 0xA9EE;

    // The operations' numbers, and the forms' that are added to them (INSIDEMAC2's appendix on the packages).
    private const int Add = 0;
    private const int Subtract = 2;
    private const int Multiply = 4;
    private const int Divide = 6;
    private const int Compare = 8;
    private const int CompareOrdered = 10;
    private const int Remainder = 12;
    private const int ToExtended = 14;
    private const int FromExtended = 16;
    private const int SquareRoot = 18;
    private const int RoundToWhole = 20;
    private const int DropFraction = 22;
    private const int Scale = 24;
    private const int GetExponent = 26;
    private const int Classify = 28;
    private const int SetState = 1;
    private const int GetState = 3;
    private const int FromDecimal = 9;
    private const int ToDecimal = 11;
    private const int Negate = 13;
    private const int Absolute = 15;
    private const int CopySign = 17;
    private const int NextNumber = 19;
    private const int Raise = 21;
    private const int Enter = 23;
    private const int Leave = 25;
    private const int TestFlag = 27;
    private const int DoubleForm = 0x0800;
    private const int SingleForm = 0x1000;
    private const int WordForm = 0x2000;
    private const int LongForm = 0x2800;
    private const int LongLongForm = 0x3000;

    // The state that has results rounded as double numbers are.
    private const int DoubleResults = 0x20;

    private static readonly double[] s_numbers =
    [
        0, -0.0, 1, -1, 0.5, 2, 3, -7, 0.1, 10, 1e10, -1e-10, 123456789.125, 4503599627370497, 1e200, 1e-200, -3e100,
        double.PositiveInfinity, double.NegativeInfinity, double.NaN, double.MaxValue
    ];

    private readonly MacintoshMachine _machine;
    private readonly MacRomContractChecker _checker;
    private readonly MacDrawingCalls _calls;

    // Where the operands are.
    private readonly uint _x;
    private readonly uint _y;

    /// <summary>
    ///  Starts a machine, without a disk, and puts the three packages' addresses where the ROM keeps them.
    /// </summary>
    public MacPlusRomSourceNumberTests()
    {
        AssemblyResult assembled = MacPlusRomSourceTests.Assemble();
        string[] names =
        [
            .. ((string[])["DecimalPackage", "ElementaryPackage", "FloatingPointPackage"])
                .SelectMany(MacPlusRomSourceTests.EntriesWithKeeps)
        ];

        _machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        _checker = new(_machine, assembled, names.ToDictionary(name => name, _ => 7));
        _checker.RunTo("FindStartupDisk");
        _checker.Forget();
        _calls = new(_machine, _checker);
        uint packages = (uint)assembled.Symbols["PackageHandles"];
        foreach ((uint number, string routine) in ((uint, string)[])
        [
            (4, "FloatingPointPackage"), (5, "ElementaryPackage"), (7, "DecimalPackage")
        ])
        {
            uint handle = _calls.Bytes(new byte[4]);
            _calls.SetLong(handle, (uint)assembled.Symbols[routine]);
            _calls.SetLong(packages + 4 * number, handle);
        }

        _x = _calls.Bytes(new byte[10]);
        _y = _calls.Bytes(new byte[10]);

        // Memory has all bits set at the start, and with those every flag would call a program's routine.
        _calls.Call(Arithmetic, _calls.Words(0), SetState);
    }

    /// <summary>
    ///  Arithmetic with double numbers gives, bit for bit, what .NET's gives.
    /// </summary>
    [TestMethod]
    public void ArithmeticIsAsTheStandardSays()
    {
        _calls.Call(Arithmetic, _calls.Words(DoubleResults), SetState);
        Random random = new(4);
        List<(double X, double Y)> pairs = [];
        foreach (double x in s_numbers)
        {
            foreach (double y in s_numbers) { pairs.Add((x, y)); }
        }

        for (int count = 0; count < 300; count++) { pairs.Add((Next(random), Next(random))); }
        foreach ((double x, double y) in pairs)
        {
            Check(Operate(Add, x, y), x + y, $"{x} + {y}");
            Check(Operate(Subtract, x, y), x - y, $"{x} - {y}");
            Check(Operate(Multiply, x, y), x * y, $"{x} * {y}");
            Check(Operate(Divide, x, y), x / y, $"{x} / {y}");

            // Carry and negative are set for less, zero for equal, and overflow when there is no order.
            int flags = x < y ? 0x19 : x > y ? 0 : x == y ? 4 : 2;
            Operate(Compare, x, y);
            (_machine.Processor.Registers.StatusRegister & 0x1F).Should().Be(flags, $"{x} is compared with {y}");
            Operate(CompareOrdered, x, y);
            (_machine.Processor.Registers.StatusRegister & 0x1F).Should().Be(flags);
        }

        foreach (double x in pairs.Select(pair => pair.X))
        {
            Check(Operate(SquareRoot, x), Math.Sqrt(x), $"the root of {x}");
            Check(Operate(RoundToWhole, x), Math.Round(x, MidpointRounding.ToEven), $"{x} as a whole number");
            Check(Operate(DropFraction, x), Math.Truncate(x), $"{x} without its fraction");
            Check(Operate(Negate, x), -x, $"minus {x}");
            Check(Operate(Absolute, x), Math.Abs(x), $"{x} without its sign");
        }

        // The remainder's quotient is in D0: 23 = 4 x 6 - 1.
        Check(Operate(Remainder, 23, 6), -1, "the nearest whole quotient is taken");
        ((short)_machine.Processor.Registers.D0).Should().Be(4);
        for (int count = 0; count < 100; count++)
        {
            double x = random.Next(-1_000_000, 1_000_000) / 8.0;
            double y = random.Next(1, 1000) / 4.0;
            Check(Operate(Remainder, x, y), Math.IEEERemainder(x, y), $"the remainder of {x} by {y}");
        }
    }

    /// <summary>
    ///  Numbers convert between all forms, and the package's other calls do what the source says.
    /// </summary>
    [TestMethod]
    public void FormsAndFlagsAreAsTheSourceSays()
    {
        // The single number has fewer digits, and a tie goes to the even one.
        foreach (double x in s_numbers)
        {
            Write(_y, x);
            _calls.Call(Arithmetic, _y, _x, ToExtended | DoubleForm);
            _calls.Call(Arithmetic, _x, _y, FromExtended | SingleForm);
            float single = BitConverter.UInt32BitsToSingle(_calls.LongAt(_y));
            Check(single, (float)x, $"{x} as a single number");
            _calls.Call(Arithmetic, _y, _x, ToExtended | SingleForm);
            Check(Read(), (float)x, $"{x} from a single number");
        }

        foreach ((double x, long whole) in ((double, long)[])
        [
            (2.5, 2), (3.5, 4), (-2.5, -2), (-32768, -32768), (32767.4, 32767), (0, 0), (0.49, 0)
        ])
        {
            Load(x);
            _calls.Call(Arithmetic, _x, _y, FromExtended | WordForm);
            _calls.At(_y).Should().Be((short)whole, $"{x} is {whole} as a word");
            _calls.Call(Arithmetic, _x, _y, FromExtended | LongForm);
            ((int)_calls.LongAt(_y)).Should().Be((int)whole);
            _calls.Call(Arithmetic, _x, _y, FromExtended | LongLongForm);
            ReadLongLong(_y).Should().Be(whole);
            _calls.Call(Arithmetic, _y, _x, ToExtended | LongLongForm);
            Check(Read(), whole, "a whole number converts back");
        }

        // One that doesn't fit gives the lowest.
        Load(32768);
        _calls.Call(Arithmetic, _x, _y, FromExtended | WordForm);
        _calls.At(_y).Should().Be(short.MinValue);
        Load(3e9);
        _calls.Call(Arithmetic, _x, _y, FromExtended | LongForm);
        _calls.LongAt(_y).Should().Be(0x8000_0000);
        Load(double.NaN);
        _calls.Call(Arithmetic, _x, _y, FromExtended | LongLongForm);
        ReadLongLong(_y).Should().Be(long.MinValue);

        // A class is negative for a number with a minus, as .NET's NaN has.
        foreach ((double x, short kind) in ((double, short)[])
        [
            (double.NaN, -2), (double.PositiveInfinity, 3), (0, 4), (1, 5), (double.Epsilon, 6), (-1, -5), (-0.0, -4),
            (double.NegativeInfinity, -3)
        ])
        {
            uint kinds = _calls.Words(0);
            Write(_y, x);
            _calls.Call(Arithmetic, _y, kinds, Classify | DoubleForm);
            _calls.At(kinds).Should().Be(kind, $"of {x}");
        }

        Load(3);
        _calls.Call(Arithmetic, _calls.Words(-5), _x, Scale);
        Check(Read(), 3.0 / 32, "3 is scaled by -5");
        Check(Operate(GetExponent, 1000), 9, "1000 is between 2^9 and 2^10");
        Load(-3);
        uint positive = _calls.Bytes(Extended(5));
        _calls.Call(Arithmetic, positive, _x, CopySign);
        Check(Double(_calls.BytesAt(positive, 10)), -5, "the source gets the destination's sign");
        Write(_x, 1);
        Write(_y, 2);
        _calls.Call(Arithmetic, _x, _y, NextNumber | DoubleForm);
        Check(ReadDouble(_x), Math.BitIncrement(1.0), "the next number is one bit away");

        // The flags: 0 for what is not allowed, 1 and 2 for what is too small and too large, 3 for a division by zero,
        // and 4 for what isn't exact. The high byte of the state has them.
        uint state = _calls.Words(0);
        _calls.Call(Arithmetic, state, SetState);
        Operate(Divide, 1, 0);
        State().Should().Be(0x0800);
        Operate(SquareRoot, -1);
        State().Should().Be(0x0900);
        Operate(Divide, 1, 3);
        State().Should().Be(0x1900 | 0x80 * ((State() >> 7) & 1), "bit 7 says how the last result was rounded");
        _calls.Call(Arithmetic, state, Enter);
        (State() & 0xFF60).Should().Be(0, "a procedure starts without flags");
        _calls.Call(Arithmetic, _calls.Words(2), Raise);
        _calls.Call(Arithmetic, state, Leave);
        (State() & 0x1F00).Should().Be(0x1D00, "the caller's flags and the one that was raised");
        uint asked = _calls.Words(2);
        _calls.Call(Arithmetic, asked, TestFlag);
        (_calls.At(asked) >> 8).Should().Be(1);
        asked = _calls.Words(1);
        _calls.Call(Arithmetic, asked, TestFlag);
        (_calls.At(asked) >> 8).Should().Be(0);

        // The other ways to round, as singles: 1/3 is below its nearest single number.
        foreach ((int way, bool isUp) in ((int, bool)[])[(0x2000, true), (0x4000, false), (0x6000, false), (0, true)])
        {
            _calls.Call(Arithmetic, _calls.Words(way | 0x40), SetState);
            double third = Operate(Divide, 1, 3);
            (third > 1.0 / 3).Should().Be(isUp, $"${way:X4} rounds 1/3");
            ((float)third).Should().Be((float)third).And.Be((float)third);
            third.Should().Be((double)(float)third, "results are rounded as singles");
        }

        int State()
        {
            uint word = _calls.Words(0);
            _calls.Call(Arithmetic, word, GetState);
            return (ushort)_calls.At(word);
        }
    }

    /// <summary>
    ///  Logarithms, powers, the functions of angles and those for interest are right to more digits than a double number
    ///  has, all but its last few bits.
    /// </summary>
    [TestMethod]
    public void ElementaryFunctionsAreRight()
    {
        Random random = new(5);
        for (int count = 0; count < 60; count++)
        {
            double x = random.NextDouble() * Math.Pow(10, random.Next(-4, 3));
            Near(One(0, x), Math.Log(x), $"ln {x}");
            Near(One(2, x), Math.Log2(x), $"log2 {x}");
            Near(One(4, x), 2 * Math.Atanh(x / (2 + x)), $"ln (1 + {x})");
            Near(One(6, x), 2 * Math.Atanh(x / (2 + x)) / Math.Log(2), $"log2 (1 + {x})");
            x = (random.NextDouble() - 0.5) * Math.Pow(10, random.Next(-4, 3));
            Near(One(8, x), Math.Exp(x), $"e^{x}");
            Near(One(10, x), Math.Pow(2, x), $"2^{x}");
            Near(One(12, x), 2 * Math.Sinh(x / 2) * Math.Exp(x / 2), $"e^{x} - 1");
            Near(One(14, x), 2 * Math.Sinh(x * Math.Log(2) / 2) * Math.Pow(2, x / 2), $"2^{x} - 1");
            Near(One(0x18, x), Math.Sin(x), $"sin {x}");
            Near(One(0x1A, x), Math.Cos(x), $"cos {x}");
            Near(One(0x1C, x), Math.Tan(x), $"tan {x}");
            Near(One(0x1E, x), Math.Atan(x), $"atan {x}");
        }

        // A number to the power of a word, and of a number.
        Load(1.5);
        _calls.Call(Elementary, _calls.Words(-7), _x, 0x8010);
        Near(Read(), Math.Pow(1.5, -7), "1.5^-7");
        Near(Two(0x8012, 2.25, 0.3), Math.Pow(2.25, 0.3), "2.25^0.3");
        Near(Two(0x8012, -2, 3), -8, "a negative number has whole powers");
        double.IsNaN(Two(0x8012, -2, 0.5)).Should().BeTrue();
        Near(Three(0xC014, 0.05, 10), Math.Pow(1.05, 10), "5% for 10 years");
        Near(Three(0xC016, 0.05, 10), (1 - Math.Pow(1.05, -10)) / 0.05, "what 10 payments are worth");

        // The next number is 7^5 times the last, less as many times 2^31 - 1 as there are.
        One(0x20, 1).Should().Be(16807);
        One(0x20, 16807).Should().Be(16807L * 16807 % int.MaxValue);
        One(0, 0).Should().Be(double.NegativeInfinity);
        double.IsNaN(One(0, -1)).Should().BeTrue();
        One(8, double.NegativeInfinity).Should().Be(0);
        Near(One(0x1E, double.PositiveInfinity), Math.PI / 2, "atan of infinity");
    }

    /// <summary>
    ///  Numbers are written as text and read from it as .NET does.
    /// </summary>
    [TestMethod]
    public void NumbersAreWrittenAndRead()
    {
        uint text = _calls.Bytes(new byte[82]);
        foreach (int number in (int[])[0, 1, -1, 10, 1234567890, int.MaxValue, int.MinValue, -90])
        {
            _calls.Registers(Text, text, (uint)number, 0, 0).D0.Should().Be((uint)number);
            String(text).Should().Be(number.ToString(CultureInfo.InvariantCulture));
            ((int)_calls.Registers(Text, text, 0, 0, 1).D0).Should().Be(number);
        }

        // Any character is a digit, by its low four bits.
        _calls.Registers(Text, _calls.Text("+1A"), 0, 0, 1).D0.Should().Be(11);

        // Digits before and after the point: 17 say all that a double number has.
        Random random = new(6);
        for (int count = 0; count < 100; count++)
        {
            double x = (random.NextDouble() - 0.5) * Math.Pow(10, random.Next(-3, 15));
            string expected = x.ToString("E16", CultureInfo.InvariantCulture);
            string written = Write(x, style: 0, digits: 17);
            double.Parse(written, CultureInfo.InvariantCulture).Should().Be(x);
            written.Trim()[..18].Should().Be(expected.TrimStart('-')[..18].Insert(0, x < 0 ? "-" : "")[..18]);
            ReadText(written).Should().Be((x, written.Length + 1, true));
        }

        Write(1500, style: 1, digits: 2).Should().Be("1500.00");
        Write(-0.125, style: 1, digits: 3).Should().Be("-0.125");
        Write(1500, style: 0, digits: 3).Should().Be(" 1.50e+3");
        Write(double.PositiveInfinity, style: 1, digits: 2).Should().Be("INF");
        ReadText("  12.5e-1x").Should().Be((1.25, 10, false));
        ReadText("-.5").Should().Be((-0.5, 4, true));
        ReadText("1E").Should().Be((1, 2, true), "an exponent could follow");
        ReadText("INF").X.Should().Be(double.PositiveInfinity);
        double.IsNaN(ReadText("NAN(017)").X).Should().BeTrue();
        double.IsNaN(ReadText("hello").X).Should().BeTrue();
        ReadText("1E4000").X.Should().Be(double.PositiveInfinity, "a double number has no such exponent");
        ReadText("1E65540").X.Should().Be(1e4, "an exponent of five digits can lose its high bits");
    }

    // A number of any size that keeps products and quotients normal.
    private static double Next(Random random) =>
        (random.NextDouble() + 0.5) * Math.ScaleB(random.Next(2) == 0 ? 1 : -1, random.Next(-400, 400));

    private static void Check(double actual, double expected, string because)
    {
        // Signs count for zeros, but not for what is not a number.
        if (double.IsNaN(expected)) { double.IsNaN(actual).Should().BeTrue(because); }
        else { BitConverter.DoubleToInt64Bits(actual).Should().Be(BitConverter.DoubleToInt64Bits(expected), because); }
    }

    private static void Near(double actual, double expected, string because) =>
        Math.Abs(actual - expected).Should().BeLessThanOrEqualTo(Math.Abs(expected) * 4e-15, because);

    private double Operate(int operation, double x, double? y = null)
    {
        Load(x);
        if (y is { } second)
        {
            Write(_y, second);
            _calls.Call(Arithmetic, _y, _x, operation | DoubleForm);
        }
        else
        {
            _calls.Call(Arithmetic, _x, operation);
        }

        return Read();
    }

    private double One(int function, double x)
    {
        Load(x);
        _calls.Call(Elementary, _x, function);
        return Read();
    }

    private double Two(int function, double x, double y)
    {
        Load(x);
        _calls.Call(Elementary, _calls.Bytes(Extended(y)), _x, function);
        return Read();
    }

    private double Three(int function, double rate, double periods)
    {
        _calls.Call(Elementary, _calls.Bytes(Extended(rate)), _calls.Bytes(Extended(periods)), _x, function);
        return Read();
    }

    private string Write(double x, int style, int digits)
    {
        uint form = _calls.Words(style << 8, digits);
        uint number = _calls.Bytes(new byte[26]);
        uint text = _calls.Bytes(new byte[82]);
        Write(_y, x);
        _calls.Call(Arithmetic, form, _y, number, ToDecimal | DoubleForm);
        _calls.Call(Text, form, number, text, 3);
        return String(text);
    }

    // What a text is, the index of the first character that isn't part of it, and whether more could follow.
    private (double X, int Index, bool CouldGoOn) ReadText(string value)
    {
        uint index = _calls.Words(1);
        uint number = _calls.Bytes(new byte[26]);
        uint valid = _calls.Words(0);
        _calls.Call(Text, _calls.Text(value), index, number, valid, 2);
        _calls.Call(Arithmetic, number, _y, FromDecimal | DoubleForm);
        return (ReadDouble(_y), _calls.At(index), _calls.BytesAt(valid, 1)[0] != 0);
    }

    private string String(uint address) =>
        System.Text.Encoding.ASCII.GetString(_calls.BytesAt(address + 1, _calls.BytesAt(address, 1)[0]));

    private void Load(double x) => Extended(x).CopyTo(_machine.Bus.Ram[(int)_x..]);

    private double Read() => Double(_calls.BytesAt(_x, 10));

    private void Write(uint address, double x) =>
        BinaryPrimitives.WriteDoubleBigEndian(_machine.Bus.Ram[(int)address..], x);

    private double ReadDouble(uint address) =>
        BinaryPrimitives.ReadDoubleBigEndian(_machine.Bus.Ram[(int)address..]);

    private long ReadLongLong(uint address) =>
        BinaryPrimitives.ReadInt64BigEndian(_machine.Bus.Ram[(int)address..]);

    // A double number as an 80-bit one: a sign and 15 bits of exponent, then 64 bits whose first is the whole part.
    private static byte[] Extended(double x)
    {
        long bits = BitConverter.DoubleToInt64Bits(x);
        int sign = (int)((bits >> 48) & 0x8000);
        int exponent = (int)((bits >> 52) & 0x7FF);
        ulong digits = (ulong)bits << 11;
        if (exponent == 0x7FF) { exponent = 0x7FFF; }
        else if (exponent != 0) { exponent += 0x3FFF - 1023; digits |= 1UL << 63; }
        byte[] number = new byte[10];
        BinaryPrimitives.WriteUInt16BigEndian(number, (ushort)(sign | exponent));
        BinaryPrimitives.WriteUInt64BigEndian(number.AsSpan(2), digits);
        return number;
    }

    // An 80-bit number, rounded to a double one.
    private static double Double(ReadOnlySpan<byte> number)
    {
        int first = BinaryPrimitives.ReadUInt16BigEndian(number);
        ulong digits = BinaryPrimitives.ReadUInt64BigEndian(number[2..]);
        int exponent = first & 0x7FFF;
        double special = digits << 1 == 0 ? double.PositiveInfinity : double.NaN;
        double value = exponent == 0x7FFF ? special : Math.ScaleB((double)digits, exponent - 0x3FFF - 63);
        return (first & 0x8000) != 0 ? -value : value;
    }
}
