// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  Tests MSX BASIC's tokens and listings, against what the SVI-728's own ROM makes of the same lines.
/// </summary>
[TestClass]
public class MsxBasicDialectTests
{
    // The ROM's CRUNCH, LIST's expansion of a line, where an error goes, and the buffers both fill.
    private const ushort Crunch = 0x42B2;
    private const ushort Expand = 0x5284;
    private const ushort Error = 0x406F;
    private const ushort Crunched = 0xF41F;
    private const ushort Expanded = 0xF55E;

    // The byte a tape file's header repeats for a program saved with SAVE"CAS:" and with CSAVE.
    private const byte SavedAsText = 0xEA;
    private const byte SavedWithTokens = 0xD3;

    private const ushort Text = 0xD000;
    private const ushort Stack = 0xE000;
    private const ushort Return = 0xCFFF;

    private static readonly string[] s_lines =
    [
        "PRINT \"HELLO\":GOTO 10",
        "print a$;b%,c!,d#:?x",
        "FORI=1TO10STEP2:NEXTI",
        "IFA=1THEN100ELSEPRINT\"NO\"",
        "IF A=1 THEN 100 ELSE 200",
        "IFA=1THENGOSUB 1000:GO TO 20 ELSE RETURN 30",
        "ON X GOTO 10,20 , 30 :ON ERROR GOTO 0",
        "DATA a,B , \"c:d\",?:PRINT",
        "REM GOTO 10 print",
        "A=1'a remark",
        "X=&HFF+&O17+&B1010+&hff+& H 1A+&Q",
        "A=.5:B=1.5:C=100000:D=1234567:E=32767:F=32768:G=40000",
        "A=1E5:B=1D5:C=1.5E-10:D=1.23456789D+20:E=1E+38",
        "A=1!:B=1#:C=1.5%:D=1234567!:E=9999999!:F=255:G=256:H=9:I=10:J=0:K=0.0:L=00012",
        "A=123456789012345:B=0.000123456789012345:C=99999999999999.9:D=1 2 3",
        "A=.05:B=.005:C=.0005:D=1000000!:E=999999!:F=10E+3",
        "A=1ELSE2:B=1EQV2:C=1E:D=1D:E=5E2ELSE",
        "CALL FORMAT:_format:CALL MUSIC(1,0,a):_a!b#c$(\"x\")",
        "IFATHEN_FOO(10):GOTO 10:ON A GOTO 10,20:CALL FOO(10),20",
        "TOTAL=SCORE+FORT:NAME1$=\"x\":A1B2=3:X.Y=2",
        "WIDTH 40:SCREEN 1,2:COLOR 15,4,4:KEY OFF:CLOSE#1",
        "OPEN\"A:TEST.TXT\"FOR OUTPUT AS#1:PRINT#1,USING\"###\";A",
        "DEFFNA(X)=X*X:DEFUSR0=&HC000:A=USR0(1)+FNA(2)",
        "SPRITE$(0)=\"a\":PUT SPRITE 0,(10,10),15,0:TIME=0:VDP(1)=2:BASE(0)=1",
        "RESTORE 100:RESUME NEXT:RESUME 0:RUN 10:LIST 10-20:RENUM 100,10,5:AUTO 10,10:DELETE 10",
        "A=B\\C MOD D AND E OR F XOR G EQV H IMP I:A=B<>C:A=B>=C",
        "PRINT TAB(5)SPC(3)LEFT$(A$,1)STRING$(3,\"*\"):A=ERL:B=ERR",
        "INTERVAL ON:ON INTERVAL=60 GOSUB 100:STRIG(0) ON:ON KEY GOSUB 10,20",
        "PRINT \"open",
        "  A=1  :B = 2",
        "PLAY\"CDE\":DRAW\"U10\":CIRCLE(1,2),3:LINE(1,1)-(2,2),1,BF:PAINT(1,1):PSET(1,1)",
        "",
        " ",
        ":::",
        "ELSE",
        "GOTO",
        "GOTO10.5:GOTO 1E3:THEN .5"
    ];

    /// <summary>
    ///  Lines get the bytes the ROM stores when they are typed, and list as they were.
    /// </summary>
    [TestMethod]
    public void LinesAreTheRoms()
    {
        MsxMachine machine = Start();
        List<string> wrong = [];
        foreach (string line in s_lines.Concat(Made(count: 4000))) { Compare(machine, line, wrong); }
        wrong.Should().BeEmpty();
    }

    /// <summary>
    ///  The lines of the BASIC programs on the tapes of MAME's software list are stored and listed as the ROM does, and a
    ///  program saved with CSAVE makes the same one from its listing.
    /// </summary>
    [TestMethod]
    public void TapeProgramsAreTheRoms()
    {
        MsxMachine machine = Start();
        List<string> wrong = [];
        int lines = 0;
        int saved = 0;
        foreach (byte[] tape in MsxMameTraces.TapesOrSkip())
        {
            List<byte[]> blocks = Blocks(tape);
            for (int index = 0; index < blocks.Count - 1; index++)
            {
                byte[] header = blocks[index];
                if (header.AsSpan(0, 10).IndexOfAnyExcept(SavedAsText) < 0)
                {
                    // The text goes on in blocks of 256 bytes, up to $1A.
                    string text = Encoding.Latin1.GetString([.. blocks.Skip(index + 1).SelectMany(block => block[..256]).TakeWhile(value => value != 0x1A)]);
                    foreach (string line in text.Split("\r\n").Where(line => line.Length != 0 && line.All(char.IsAscii)))
                    {
                        lines++;
                        Compare(machine, BasicDialect.Msx.AfterLineNumber(line, line.TakeWhile(char.IsAsciiDigit).Count()), wrong);
                    }
                }
                else if (header.AsSpan(0, 10).IndexOfAnyExcept(SavedWithTokens) < 0)
                {
                    saved++;
                    BasicProgram program = BasicProgram.FromImage(BasicDialect.Msx, blocks[index + 1]);
                    BasicProgram again = BasicProgram.Parse(program.ToText(), BasicDialect.Msx).Program ?? throw new AssertFailedException();
                    again.ToImage().Should().Equal(program.ToImage());
                }
            }
        }

        string.Join('\n', wrong).Should().BeEmpty();
        lines.Should().BeGreaterThan(100);
        saved.Should().BePositive();
    }

    // A .cas tape's blocks, each after the eight bytes that stand for a header's tone.
    private static List<byte[]> Blocks(byte[] tape)
    {
        ReadOnlySpan<byte> tone = [0x1F, 0xA6, 0xDE, 0xBA, 0xCC, 0x13, 0x7D, 0x74];
        List<byte[]> blocks = [];
        int start = tape.AsSpan().IndexOf(tone);
        while (start >= 0)
        {
            int at = start + tone.Length;
            int length = tape.AsSpan(at).IndexOf(tone);
            blocks.Add(length < 0 ? tape[at..] : tape[at..(at + length)]);
            start = length < 0 ? -1 : at + length;
        }

        return blocks;
    }

    // Compares a line's bytes with the ROM's, and their listing with LIST's.
    private static void Compare(MsxMachine machine, string line, List<string> wrong)
    {
        byte[]? stored = Call(machine, Crunch, Encoding.Latin1.GetBytes(line), Crunched);
        byte[]? made = Stored(line);

        // The ROM's buffer ends with three zeros, and a constant's value can have one.
        bool same = stored is null || made is null
            ? stored is null && made is null
            : stored.AsSpan(0, made.Length + 1).SequenceEqual((byte[])[.. made, 0]);

        if (!same)
        {
            wrong.Add($"{line}\n  ROM  {Hex(stored)}\n  here {Hex(made)}");
            return;
        }

        if (made is null || stored is null) { return; }
        string listed = BasicDialect.Msx.Detokenize(made);
        string rom = Encoding.Latin1.GetString(Until(Call(machine, Expand, made, Expanded) ?? []));
        if (listed == rom || (Stored(listed) is { } again && again.AsSpan().SequenceEqual(made) && rom.Contains('E', StringComparison.Ordinal)))
        {
            return;
        }

        // What LIST writes of some lines, such as those with two numbers side by side, is another line typed again. Those
        // list with escapes here.
        byte[]? typed = Call(machine, Crunch, Encoding.Latin1.GetBytes(rom), Crunched);
        if (typed is null || !typed.AsSpan(0, made.Length).SequenceEqual(made))
        {
            if (listed.Contains('{', StringComparison.Ordinal)) { return; }
        }

        wrong.Add($"{line}\n  LIST {rom}\n  here {listed}");
    }

    private static byte[]? Stored(string line)
    {
        try
        {
            return BasicDialect.Msx.Tokenize(line);
        }
        catch (FormatException)
        {
            return null;
        }
    }

    private static string Hex(byte[]? bytes) => bytes is null ? "error" : Convert.ToHexString(bytes.AsSpan(0, Math.Min(bytes.Length, 60)));

    private static byte[] Until(byte[] bytes) => bytes.AsSpan().IndexOf((byte)0) is >= 0 and var end ? bytes[..end] : bytes;

    // Lines of words, names, numbers and characters put together at random, always the same.
    private static IEnumerable<string> Made(int count)
    {
        Random random = new(728);
        string[] words = [.. BasicDialect.Msx.AllKeywords.Where(word => word.Length > 0)];
        string[] parts = [" ", "  ", ":", ",", "\"", "(", ")", "=", "A", "B1", "x", "$", "%", "!", "#", ".", "&H", "&O7", "&B1", "'", "_", "?", ";"];
        for (int line = 0; line < count; line++)
        {
            string[] pieces = new string[random.Next(1, 12)];
            for (int index = 0; index < pieces.Length; index++)
            {
                pieces[index] = random.Next(4) switch
                {
                    0 => words[random.Next(words.Length)],
                    1 => Number(random),
                    _ => parts[random.Next(parts.Length)]
                };
            }

            yield return string.Concat(pieces);
        }
    }

    private static string Number(Random random)
    {
        int digits = random.Next(1, random.Next(2, 18));
        int point = random.Next(3) == 0 ? random.Next(digits + 1) : -1;
        List<char> number = [];
        for (int index = 0; index < digits; index++)
        {
            if (index == point) { number.Add('.'); }
            int digit = random.Next(16);
            number.Add(digit < 10 ? (char)('0' + digit) : digit < 13 ? '0' : '9');
        }

        string[] signs = ["", "+", "-"];
        string exponent = random.Next(4) == 0 ? $"{"EDed"[random.Next(4)]}{signs[random.Next(3)]}{random.Next(30)}" : "";
        return $"{string.Concat(number)}{exponent}";
    }

    // Calls a ROM routine with HL at some bytes, and gives what it put in a buffer, or null for an error.
    private static byte[]? Call(MsxMachine machine, ushort routine, byte[] text, ushort buffer)
    {
        for (int index = 0; index < text.Length; index++) { machine.Bus.Write((ushort)(Text + index), text[index]); }
        for (int index = 0; index < 3; index++) { machine.Bus.Write((ushort)(Text + text.Length + index), 0); }
        machine.Bus.Write(Stack, unchecked((byte)Return));
        machine.Bus.Write(Stack + 1, Return >> 8);
        Z80Registers registers = machine.Processor.Registers;
        registers.HL = Text;
        registers.SP = Stack;
        registers.PC = routine;
        machine.Processor.Registers = registers;
        for (int step = 0; step < 200_000; step++)
        {
            machine.StepInstruction();
            ushort pc = machine.Processor.Registers.PC;
            if (pc == Return)
            {
                return [.. Enumerable.Range(0, 320).Select(index => machine.Bus.Peek((ushort)(buffer + index)))];
            }

            if (pc == Error) { return null; }
        }

        throw new AssertFailedException($"${routine:X4} did not return.");
    }

    private static MsxMachine Start()
    {
        MsxMachine machine = new(MsxMameTraces.LoadRomsOrSkip());
        machine.Reset();
        machine.Run(6UL * MsxTiming.ClockHertz);
        machine.StepInstruction();
        return machine;
    }
}
