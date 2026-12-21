// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using System.Diagnostics;
using System.Globalization;

namespace Retrocore.Tests;

/// <summary>
///  The HD6309 against MAME's, an instruction at a time: random operands through the defined instructions and
///  addressing modes, in both modes, comparing the registers, cycles and memory each leaves. SYNC, CWAI, [n8,PCR], and
///  register arithmetic to an 8-bit register or from CC or DP are left out.
/// </summary>
[TestClass]
public sealed class HD6309OracleTests
{
    /// <summary>
    ///  Every instruction leaves the registers, cycles and memory MAME's HD6309 does.
    /// </summary>
    /// <param name="native">Whether the processor runs in native mode.</param>
    /// <param name="seed">The operands' random seed.</param>
    [TestMethod]
    [DataRow(false, 1)]
    [DataRow(false, 2)]
    [DataRow(true, 3)]
    [DataRow(true, 4)]
    [Timeout(300_000)]
    public void InstructionsMatchMame(bool native, int seed)
    {
        string mame = Environment.GetEnvironmentVariable("RETROCORE_MAME")
            ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

        string zips = Path.Join(ExternalTestData.Root, "coco-roms", "mame");
        if (!File.Exists(mame) || !File.Exists(Path.Join(zips, "coco.zip")))
        {
            Assert.Inconclusive("MAME or its coco.zip is missing.");
        }

        Dictionary<string, List<string>> differences = [];
        HD6309ProgramGenerator generator = new(new Random(seed), native);
        while (generator.BuildProgram())
        {
            (string[] trace, byte[] memory) = RunMame(mame, zips, generator.Image, generator.Stop);
            Compare(generator, trace, memory, differences);
        }

        generator.Cases.Should().BeGreaterThan(5000);
        differences.Should().BeEmpty(string.Join(
            '\n',
            differences
                .OrderBy(entry => entry.Key)
                .Select(entry => $"{entry.Key} x{entry.Value.Count}: {entry.Value[0]}")));
    }

    private static void Compare(
        HD6309ProgramGenerator generator,
        string[] trace,
        byte[] memory,
        Dictionary<string, List<string>> differences)
    {
        M6809TestBus bus = new();
        generator.Image.CopyTo(bus.Memory, 0);
        M6809Processor<M6809TestBus> cpu = NewProcessor(bus);
        cpu.Registers = Parse(trace[0].Split(' '));
        ulong lastCycles = 0;
        long lastTrace = -1;
        string last = "";
        ushort lastPc = 0;
        for (int index = 0; index < trace.Length; index++)
        {
            string[] fields = trace[index].Split(' ');
            long oracle = long.Parse(fields[1], CultureInfo.InvariantCulture);
            string expected = $"{(lastTrace < 0 ? 0 : oracle - lastTrace)} {fields[0]} {string.Join(' ', fields[2..])}";
            string actual = $"{cpu.CycleCount - lastCycles} {Describe(cpu.Registers)}";
            if (expected != actual)
            {
                M6809Registers theirs = Parse(fields);
                M6809Registers ours = cpu.Registers;

                // Go on from MAME's state, so one difference is not taken for the next instruction's.
                cpu.Registers = theirs;
                ReadOnlySpan<byte> code = generator.Image.AsSpan(lastPc);
                int others = FlagsMameHasOtherwise(code);
                theirs.CC = (byte)((theirs.CC & ~others) | (ours.CC & others));
                bool cyclesMatch = (long)(cpu.CycleCount - lastCycles) == oracle - lastTrace;
                if (Describe(theirs) == Describe(ours) && (cyclesMatch || MameTakesOtherCycles(code, generator.Native)))
                {
                    expected = actual;
                }
            }

            if (expected != actual)
            {
                int length = generator.Image[lastPc] is 0x10 or 0x11 ? 2 : 1;
                string key = Convert.ToHexString(generator.Image, lastPc, length);
                if (!differences.TryGetValue(key, out List<string>? list)) { differences[key] = list = []; }
                string bytes = Convert.ToHexString(generator.Image, lastPc, 6);
                list.Add($"{bytes} after {last}\n    MAME {expected}\n    ours {actual}");
            }

            last = Describe(cpu.Registers);
            lastPc = cpu.Registers.PC;
            lastTrace = oracle;
            lastCycles = cpu.CycleCount;
            cpu.StepInstruction(100_000);
        }

        for (int address = 0x0200; address < HD6309ProgramGenerator.Start; address++)
        {
            if (memory[address] != bus.Memory[address])
            {
                differences.TryAdd("memory", []);
                differences["memory"].Add($"${address:X4} MAME {memory[address]:X2} ours {bus.Memory[address]:X2}");
            }
        }
    }

    // The flags in which MAME differs from the documents, or from Banks's tests of real chips.
    private static int FlagsMameHasOtherwise(ReadOnlySpan<byte> code)
    {
        const int HalfCarry = (int)M6809ConditionCode.HalfCarry;
        const int Overflow = (int)M6809ConditionCode.Overflow;
        const int Zero = (int)M6809ConditionCode.Zero;
        const int Negative = (int)M6809ConditionCode.Negative;
        const int Carry = (int)M6809ConditionCode.Carry;
        return (code[0], code[1]) switch
        {
            // DAA, and LDQ's immediate form.
            (0x19, _) => Overflow,
            (0xCD, _) => Zero | Overflow,

            // An add with a postbyte of $30 or $31, which MAME takes for ADDR or ADCR.
            (0xA9 or 0xAB or 0xE9 or 0xEB, 0x30 or 0x31) => HalfCarry,
            (0x11, 0xAB or 0xEB) when code[2] is 0x30 or 0x31 => HalfCarry,

            // ROLD and ROLW, DECD and INCD, DECW and INCW.
            (0x10, 0x49 or 0x59) => Overflow,
            (0x10, 0x4A or 0x4C or 0x5A or 0x5C) => Carry,

            // TFM; BITMD, which tests the mode bits too; LDMD, DIVQ and MULD.
            (0x11, >= 0x38 and <= 0x3B or 0x3D) => Zero,
            (0x11, 0x3C) => Negative | Zero | Overflow,
            (0x11, 0x8E or 0x9E or 0xAE or 0xBE) => Negative,
            (0x11, 0x8F or 0x9F or 0xAF or 0xBF) => Zero | Overflow,
            _ => 0
        };
    }

    // The instructions whose times in MAME are not the documents', which HD6309CycleTests and HD6309CoreTests check
    // instead.
    private static bool MameTakesOtherCycles(ReadOnlySpan<byte> code, bool native)
    {
        int page = code[0] is 0x10 or 0x11 ? code[0] : 0;
        int opcode = page == 0 ? code[0] : code[1];
        int row = opcode >> 4;
        int column = opcode & 0x0F;
        bool other = page switch
        {
            // SEXW; OIM, AIM, EIM and TIM; the native mode's read-modify-write instructions and ORCC and ANDCC.
            0 => opcode == 0x14
                || (row is 0 or 6 or 7 && column is 1 or 2 or 5 or 0xB)
                || (native && (row is 0 or 6 or 7 || opcode is 0x1A or 0x1C)),

            // Register arithmetic, PULSW and PULUW; ANDD, BITD, EORD and ORD.
            0x10 => row == 3 || (row is >= 8 and <= 0xB && column is 4 or 5 or 8 or 0xA),

            // Bit transfers, BITMD and LDMD; DIVD, DIVQ and MULD.
            _ => row == 3 || (row is >= 8 and <= 0xB && column >= 0xD)
        };

        if (other || row is not (3 or 6 or 0xA or 0xE)) { return other; }

        // n,W and [n,W]; the native mode's [n,R].
        byte postbyte = code[page == 0 ? 1 : 2];
        return postbyte is 0xAF or 0xB0 || (native && (postbyte & 0x9F) == 0x99);
    }

    /// <summary>
    ///  Builds the processor both sides start from: at the program's start, interrupts masked.
    /// </summary>
    /// <param name="bus">The memory.</param>
    /// <returns>The processor.</returns>
    internal static M6809Processor<M6809TestBus> NewProcessor(M6809TestBus bus)
    {
        M6809Processor<M6809TestBus> cpu = new(bus, M6809Variant.HD6309);
        cpu.Registers = new() { PC = HD6309ProgramGenerator.Start, CC = 0x50 };
        return cpu;
    }

    private static string Describe(M6809Registers r) =>
        $"{r.PC:X4} {r.D:X4} {r.W:X4} {r.X:X4} {r.Y:X4} {r.U:X4} {r.S:X4} {r.V:X4} {r.DP:X2} {r.CC:X2} {r.MD:X2}";

    private static M6809Registers Parse(string[] fields)
    {
        ushort Hex(int index) => ushort.Parse(fields[index], NumberStyles.HexNumber, CultureInfo.InvariantCulture);
        return new()
        {
            PC = Hex(0),
            D = Hex(2),
            W = Hex(3),
            X = Hex(4),
            Y = Hex(5),
            U = Hex(6),
            S = Hex(7),
            V = Hex(8),
            DP = (byte)Hex(9),
            CC = (byte)Hex(10),
            MD = (byte)Hex(11)
        };
    }

    private static (string[] Trace, byte[] Memory) RunMame(string mame, string zips, byte[] image, int stop)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string program = Path.Join(work, "program.bin");
            File.WriteAllBytes(program, image[0x0100..HD6309ProgramGenerator.Limit]);
            string trace = Path.Join(work, "trace.txt");
            string memory = Path.Join(work, "memory.bin");
            ProcessStartInfo start = new(mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true
            };

            foreach (string argument in (string[])
            [
                "cocoh", "-rompath", zips, "-cfg_directory", work, "-nvram_directory", work, "-ext", "",
                "-debug", "-debugger", "none", "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-seconds_to_run", "5", "-autoboot_delay", "2", "-autoboot_script", FindTool("HD6309Oracle.lua")
            ])
            {
                start.ArgumentList.Add(argument);
            }

            start.Environment["RETRO_PROGRAM"] = program;
            start.Environment["RETRO_STOP"] = stop.ToString("X4", CultureInfo.InvariantCulture);
            start.Environment["RETRO_TRACE"] = trace;
            start.Environment["RETRO_OUT"] = memory;
            using Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start.");
            Task<string> errors = process.StandardError.ReadToEndAsync();
            Task<string> standard = process.StandardOutput.ReadToEndAsync();
            process.WaitForExit(120_000).Should().BeTrue("MAME finishes");
            Task.WaitAll(errors, standard);
            if (!File.Exists(memory))
            {
                string end = File.Exists(trace) ? string.Join('\n', File.ReadLines(trace).TakeLast(4)) : "";
                Assert.Fail($"The program did not reach its end; MAME said: {standard.Result}{errors.Result}{end}");
            }

            // MAME adds its disassembly after each of our lines.
            string first = HD6309ProgramGenerator.Start.ToString("X4", CultureInfo.InvariantCulture);
            string last = stop.ToString("X4", CultureInfo.InvariantCulture);
            string[] lines =
            [
                .. File.ReadLines(trace)
                    .Where(line => line.StartsWith('@'))
                    .Select(line => line[1..])
                    .SkipWhile(line => !line.StartsWith(first, StringComparison.Ordinal))
                    .TakeWhile(line => !line.StartsWith(last, StringComparison.Ordinal))
            ];

            return (lines, File.ReadAllBytes(memory));
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    private static string FindTool(string name)
    {
        DirectoryInfo? directory = new(AppContext.BaseDirectory);
        for (; directory is not null; directory = directory.Parent)
        {
            string path = Path.Join(directory.FullName, "tools", name);
            if (File.Exists(path)) { return path; }
        }

        throw new FileNotFoundException(name);
    }
}
