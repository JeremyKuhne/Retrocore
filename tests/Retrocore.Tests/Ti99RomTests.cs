// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Debug.Project;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Ti99;
using Retrocore.Media.Floppy;
using Retrocore.Pascal;

namespace Retrocore.Tests;

/// <summary>
///  The TI-99/4A on its own ROMs: MAME's <c>ti99_4a</c>, <c>ti99_fdc</c>, <c>ti99_rs232</c>, <c>ti99_speech</c> and
///  <c>ti99_pcode</c> sets, unzipped, each in its folder, and the cartridges in <c>cartridges</c>, in
///  <c>RETROCORE_TI99_ROMS</c> (the plans repository's <c>RetroCore/assets/ti99-roms/extract</c>), or else the SDK's
///  build of the console's and the cards' ROMs. A test that needs others, which are missing, is inconclusive.
/// </summary>
[TestClass]
public partial class Ti99RomTests
{
    private const uint Second = 3_000_000;

    // TI BASIC keeps its characters above their codes in the screen's names; the ROM's own screens don't.
    private const int BasicOffset = 0x60;

    private static readonly string[] s_console =
    [
        "ti99_4a/994a_rom_hb.u610", "ti99_4a/994a_rom_lb.u611",
        "ti99_4a/994a_grom0.u500", "ti99_4a/994a_grom1.u501", "ti99_4a/994a_grom2.u502"
    ];

    private static readonly string[] s_original =
    [
        "ti99_4/994_rom_hb.u610", "ti99_4/994_rom_lb.u611",
        "ti99_4/994_grom0.u500", "ti99_4/994_grom1.u501", "ti99_4/994_grom2.u502"
    ];

    private static string RomRoot => Environment.GetEnvironmentVariable("RETROCORE_TI99_ROMS")
        ?? Path.Join(ExternalTestData.Root, "ti99-roms", "extract");

    /// <summary>
    ///  Every character types into TI BASIC as itself, and none is lost while BASIC takes in the line before it or runs
    ///  a program, which looks for the CLEAR key as it goes.
    /// </summary>
    [TestMethod]
    public void TypedLinesReachTiBasic()
    {
        Ti99Machine machine = Start();
        Screen(machine).Should().Contain("TI BASIC READY");
        Type(machine, "10 REM !\"#$%&'()*+,-./\r20 REM :;<=>?@[\\]^_`{|}~\r30 FOR I=1 TO 2000\r40 NEXT I\r");
        Type(machine, "50 INPUT B$\r60 INPUT A$\r70 PRINT A$&\"-OK\";2^3\rRUN\r\rTYPED EARLY\r");
        machine.Run(Second);
        string screen = Screen(machine);
        screen.Should().Contain(">10 REM !\"#$%&'()*+,-./ ");
        screen.Should().Contain(">20 REM :;<=>?@[\\]^_`{|}~ ");
        screen.Should().Contain("TYPED EARLY-OK 8");
    }

    /// <summary>
    ///  The PAL console runs the same ROMs, 50 interrupts a second, and the 99/4QI its own GROM 0, whose title screen
    ///  has its version and whose menu leaves out a program that only a cartridge's ROM lists.
    /// </summary>
    /// <param name="model">The launch's <c>model</c>.</param>
    /// <param name="video">The launch's <c>video</c>.</param>
    [TestMethod]
    [DataRow("99-4a", "ntsc")]
    [DataRow("99-4a", "pal")]
    [DataRow("99-4qi", "ntsc")]
    public void ConsolesShowTheirTitlesAndMenus(string model, string video)
    {
        const string Program = "IN ROM";
        bool qi = model == "99-4qi";
        string[] dumps = qi ? [.. s_console, "ti99_4qi/994qi_grom0.u29"] : s_console;
        using Ti99DebugTarget target = Launch(new() { ["model"] = model, ["video"] = video }, dumps);
        Ti99Machine machine = target.Machine;

        // The cartridge's header at >6000 has its list of programs at >6010: no next one, a start and a name.
        byte[] rom = new byte[0x2000];
        (rom[0], rom[1], rom[6], rom[7]) = (0xAA, 1, 0x60, 0x10);
        (rom[0x12], rom[0x13], rom[0x14]) = (0x60, 0x20, (byte)Program.Length);
        Encoding.ASCII.GetBytes(Program, rom.AsSpan(0x15));
        machine.Insert(new Ti99Cartridge(rom, []));
        machine.PowerOn();
        machine.Run(4 * Second);
        string title = string.Concat(target.ReadTextSurface("visibleText")?.Rows ?? []);
        title.Should().Contain("READY-PRESS ANY KEY TO BEGIN");
        title.Contains("1983 TEXAS INSTRUMENTS V2.2", StringComparison.Ordinal).Should().Be(qi);
        title.Contains("1981  TEXAS INSTRUMENTS", StringComparison.Ordinal).Should().Be(!qi);

        // The VDP's interrupt counts at >8379.
        byte ticks = target.Peek(0x8379);
        machine.Run(Second);
        int rate = (byte)(target.Peek(0x8379) - ticks);
        rate.Should().BeCloseTo(video == "pal" ? 50 : 60, 1);

        Type(machine, " ");
        machine.Run(Second);
        string menu = string.Concat(target.ReadTextSurface("visibleText")?.Rows ?? []);
        menu.Should().Contain("1 FOR TI BASIC");
        menu.Contains("2 FOR IN ROM", StringComparison.Ordinal).Should().Be(!qi);
    }

    /// <summary>
    ///  The TI-99/4 of 1979 runs its own ROMs: its title screen, its menu with Equation Calculator, and its TI BASIC, with
    ///  every character and the keys that edit from its 40-key keyboard, both joysticks and a disk.
    /// </summary>
    [TestMethod]
    public void TheOriginalConsoleRunsTiBasic()
    {
        const string Left = "\u0088", Insert = "\u0084", Erase = "\u0087", Clear = "\u0082", Quit = "\u0085";
        using Ti99DebugTarget target = Launch(new() { ["model"] = "99-4", ["diskController"] = true }, s_original);
        Ti99Machine machine = target.Machine;
        string Shown() => string.Concat(target.ReadTextSurface("visibleText")?.Rows ?? []);
        machine.Run(4 * Second);
        Shown().Should().Contain("READY-PRESS ANY KEY TO BEGIN").And.Contain("1979  TEXAS INSTRUMENTS");
        Type(machine, " ");
        machine.Run(Second);
        Shown().Should().Contain("1 FOR TI BASIC").And.Contain("2 FOR EQUATION CALCULATOR");
        Type(machine, "1");
        machine.Run(4 * Second);
        Shown().Should().Contain("TI BASIC READY");

        Type(machine, "10 REM !\"#$%&'()*+,-./\r20 REM 0123456789:;<=>?@^_\r30 REM ABCDEFGHIJKLM\r");
        Type(machine, "40 REM NOPQRSTUVWXYZ\r50 FOR I=1 TO 500\r60 NEXT I\r70 INPUT A$\r80 PRINT A$&\"-OK\";2^3\r");
        Type(machine, "RUN\rtyped early\r");
        machine.Run(Second);
        Shown().Should().Contain(">10 REM !\"#$%&'()*+,-./ ")
            .And.Contain(">20 REM 0123456789:;<=>?@^_ ")
            .And.Contain(">30 REM ABCDEFGHIJKLM ")
            .And.Contain(">40 REM NOPQRSTUVWXYZ ")
            .And.Contain("TYPED EARLY-OK 8");

        Type(machine, $"NEW\rLOST{Erase}10 PRINT \"GOD\"{Left}{Left}{Insert}O\r20 GOTO 20\rRUN\r");
        machine.Run(Second);
        Type(machine, Clear);
        machine.Run(Second);
        Shown().Should().Contain("10 PRINT \"GOOD\"").And.Contain("BREAKPOINT AT 20").And.NotContain("LOST");

        machine.DiskController.Should().NotBeNull();
        machine.DiskController.Insert(0, Ti99DiskFormat.Read(FormattedDisk()));
        Type(machine, "NEW\r10 CALL JOYST(1,A,B)\r20 CALL JOYST(2,C,D)\r30 CALL KEY(1,E,F)\r");
        Type(machine, "40 CALL KEY(2,G,H)\r50 PRINT A;B;C;D;E;G\rSAVE DSK1.STICKS\rNEW\rOLD DSK1.STICKS\r");
        target.Requests["retro/joystick"](new() { ["port"] = 1, ["up"] = true, ["right"] = true, ["fire"] = true });
        target.ApplyControllers(
        [
            new("One", 0, 0, ControllerButtons.None),
            new("Two", -32768, 32767, ControllerButtons.West)
        ]);

        Type(machine, "RUN\r");
        machine.Run(3 * Second);
        Shown().Should().Contain(" 4  4 -4 -4  18  18 ");

        Type(machine, Quit);
        machine.Run(4 * Second);
        Shown().Should().Contain("READY-PRESS ANY KEY TO BEGIN");
    }

    /// <summary>
    ///  The TI-99/4's Equation Calculator shows the values of expressions and keeps those of variables, and BYE leaves it.
    /// </summary>
    [TestMethod]
    public void TheOriginalConsoleRunsEquationCalculator()
    {
        using Ti99DebugTarget target = Launch(new() { ["model"] = "99-4" }, s_original);
        Ti99Machine machine = target.Machine;
        string Shown() => string.Join('\n', target.ReadTextSurface("visibleText")?.Rows ?? []);
        machine.Run(4 * Second);
        Type(machine, " ");
        machine.Run(Second);
        Type(machine, "2");
        machine.Run(4 * Second);
        Type(machine, "A=6\r");
        machine.Run(Second);
        Type(machine, "A*7+.5\r");
        machine.Run(Second);
        Shown().Should().Contain("42.5").And.NotContain("TI BASIC READY");

        Type(machine, "GOTO 10\r");
        machine.Run(Second);
        Shown().Should().Contain("CAN'T DO THAT");

        Type(machine, "BYE\r");
        machine.Run(4 * Second);
        Shown().Should().Contain("READY-PRESS ANY KEY TO BEGIN");
    }

    /// <summary>
    ///  TI BASIC takes its editing keys: the arrows, DEL, INS and ERASE change a line, CLEAR stops a program, the up
    ///  arrow brings a line back to edit, and QUIT goes to the title screen.
    /// </summary>
    [TestMethod]
    public void EditingKeysReachTiBasic()
    {
        const string Left = "\u0088", Right = "\u0089", Up = "\u008B", Delete = "\u0083", Insert = "\u0084";
        const string Erase = "\u0087", Clear = "\u0082", Quit = "\u0085";
        Ti99Machine machine = Start();
        string Lefts(int count) => string.Concat(Enumerable.Repeat(Left, count));
        Type(machine, $"LOST{Erase}10 PRIMTT \"GOD\"{Left}{Left}{Insert}O{Lefts(8)}N{Delete}\r");
        Type(machine, "20 GOTO 20\rLIST\r");
        machine.Run(Second);
        Screen(machine).Should().Contain("  10 PRINT \"GOOD\"").And.Contain("  20 GOTO 20").And.NotContain("LOST");

        Type(machine, "RUN\r");
        machine.Run(Second);
        Type(machine, Clear);
        machine.Run(Second);
        Screen(machine).Should().Contain("GOOD").And.Contain("BREAKPOINT AT 20");

        Type(machine, $"10{Up}{Right}{Right}{Right}{Right}{Right}{Right}{Right}F\rLIST 10\r");
        machine.Run(Second);
        Screen(machine).Should().Contain("10 PRINT \"FOOD\"");

        Type(machine, Quit);
        machine.Run(4 * Second);
        Screen(machine, offset: 0).Should().Contain("READY-PRESS ANY KEY TO BEGIN");
    }

    /// <summary>
    ///  TI BASIC's CALL JOYST and CALL KEY read the joysticks the display's keys and a game controller hold: 4 or -4
    ///  each way, and the fire button as key 18.
    /// </summary>
    [TestMethod]
    public void TiBasicReadsTheJoysticks()
    {
        Ti99Machine machine = Start();
        using Ti99DebugTarget target = new(machine);
        Type(machine, "10 CALL JOYST(1,A,B)\r20 CALL JOYST(2,C,D)\r30 CALL KEY(1,E,F)\r40 CALL KEY(2,G,H)\r");
        Type(machine, "50 PRINT A;B;C;D;E;G\r");

        target.Requests["retro/joystick"](new() { ["port"] = 1, ["up"] = true, ["right"] = true, ["fire"] = true });
        target.ApplyControllers(
        [
            new("One", 0, 0, ControllerButtons.None),
            new("Two", -32768, 32767, ControllerButtons.West)
        ]);

        Type(machine, "RUN\r");
        machine.Run(Second);
        Screen(machine).Should().Contain(" 4  4 -4 -4  18  18 ");
    }

    /// <summary>
    ///  TI BASIC saves a program on a disk through the controller card's DSR, reads it back and reads the catalog, and
    ///  lists the program to the RS232 card.
    /// </summary>
    [TestMethod]
    public void TiBasicUsesTheDiskAndRs232Cards()
    {
        Ti99Machine machine = Start(
            args: new JsonObject
            {
                ["diskController"] = true,
                ["rs232Card"] = true
            });

        machine.DiskController.Should().NotBeNull();
        machine.DiskController.Insert(0, Ti99DiskFormat.Read(FormattedDisk()));
        List<byte> sent = [];
        machine.Rs232Cards[0].Ports[0].Transmitted = sent.Add;

        Type(machine, "10 PRINT \"FROM DISK\"\rSAVE DSK1.HELLO\rNEW\rOLD DSK1.HELLO\rRUN\rLIST \"RS232\"\r");
        machine.Run(Second);
        Screen(machine).Should().Contain("FROM DISK");
        Encoding.ASCII.GetString([.. sent.Select(value => (byte)(value & 0x7F))])
            .Should().Contain("10 PRINT \"FROM DISK\"\r\n");

        // The catalog's records: the disk's name with its size and free sectors, then a file's type and sectors.
        Type(machine, "NEW\r10 OPEN #1:\"DSK1.\",INPUT ,INTERNAL,RELATIVE\r20 INPUT #1:A$,B,C,D\r");
        Type(machine, "30 PRINT A$;B;C;D\r40 IF A$<>\"\" THEN 20\rRUN\r");
        machine.Run(6 * Second);
        Screen(machine).Should().Contain("TESTDISK 0  358  356").And.Contain("HELLO 5  2  0");
    }

    /// <summary>
    ///  With the P-Code card the console starts the UCSD p-System in place of its title screen. TI's manual for the card
    ///  gives it 30 to 60 seconds to start.
    /// </summary>
    [TestMethod]
    public void ThePcodeCardStartsThePSystem()
    {
        RequireDumps([.. s_console, "ti99_pcode/pcode_rom0.u1"]);
        Ti99Machine machine = Launch(new JsonObject { ["pcodeCard"] = true }).Machine;
        for (int i = 0; i < 60 && !Screen(machine, offset: 0).Contains("Command:", StringComparison.Ordinal); i++)
        {
            machine.Run(Second);
        }

        Screen(machine, offset: 0).Should().StartWith("Command: E(dit, R(un").And.Contain("U.C.S.D.  p-System  IV.0");
    }

    /// <summary>
    ///  At its command line, the p-System's p-machine is found, and its procedures are read from the card's GROMs, from
    ///  the one that waits for a key out to the kernel's first.
    /// </summary>
    [TestMethod]
    public void ThePSystemsProceduresAreRead()
    {
        RequireDumps([.. s_console, "ti99_pcode/pcode_rom0.u1"]);
        using Ti99DebugTarget target = Launch(new JsonObject { ["pcodeCard"] = true });
        Ti99PSystemRuntime pSystem = target.PSystem ?? throw new AssertFailedException("The card has no p-System.");
        target.Runtimes[^1].Should().BeSameAs(pSystem);
        pSystem.Scan().Should().BeFalse("the card's ROM has not run");

        for (int i = 0; i < 60 && !AtCommandLine(); i++) { target.Machine.Run(Second); }

        pSystem.Scan().Should().BeTrue();
        // The interpreter waits for the key in the card's ROM, and runs p-code again once it comes.
        target.Machine.Console.Typing.Type('?').Should().BeTrue();
        PascalFrame top = NextFetch(target) ?? throw new AssertFailedException("The key ran no p-code.");
        IReadOnlyList<PascalFrame> frames = pSystem.Frames();
        frames[0].Should().Be(top);
        frames.Select(pSystem.Describe).Should().Equal(
            "PASCALIO.17",
            "PASCALIO.2",
            "PASCALIO.9",
            "SCREENOP.9",
            "SCREENOP.21",
            "GETCMD.1",
            "KERNEL.43",
            "KERNEL.1");

        frames.Should().OnlyContain(frame => frame.InMemory && frame.Segment.Bank == Ti99PSystemMemory.CardGrom);
        pSystem.NamedRegisters[0].Name.Should().Be("IPC");
        pSystem.Format(pSystem.NamedRegisters[0].Pointer).Should().Be($"P-Code card GROM ${top.Code.Address:X4}");

        // Each p-code ends where the next one the interpreter fetches starts, but for jumps, and for calls and returns,
        // which change MP. The p-System draws its next line of commands, and waits for a key again.
        int followed = 0;
        while (NextFetch(target) is { } next)
        {
            PSystemInstruction instruction = PSystemPcode.Decode(offset => Code(top, offset), top.Offset)
                ?? throw new AssertFailedException($"{pSystem.Describe(top)}+${top.Offset:X4} did not decode.");

            if (next.Mark == top.Mark && next.Entry == top.Entry)
            {
                int[] ends = instruction.Opcode.Operands is [PSystemOperand.ShortJump or PSystemOperand.LongJump]
                    ? [instruction.Offset + instruction.Length, instruction.Operands[0]]
                    : [instruction.Offset + instruction.Length];

                if (instruction.Opcode.Mnemonic != "XJP")
                {
                    ends.Should().Contain(next.Offset, $"{pSystem.Describe(top)}+${top.Offset:X4} is {instruction}");
                    followed++;
                }
            }

            top = next;
        }

        followed.Should().BeGreaterThan(500);

        bool AtCommandLine() => Screen(target.Machine, offset: 0).Contains("Command:", StringComparison.Ordinal);

        byte Code(PascalFrame frame, int offset) =>
            pSystem.Memory.Read((ushort)(frame.Entry.Address + offset), frame.Entry.Bank);
    }

    // Runs to the p-machine's next fetch of a p-code: null when it waits for a key.
    private static PascalFrame? NextFetch(Ti99DebugTarget target)
    {
        for (int step = 0; step < 200_000; step++)
        {
            target.Machine.Console.Step();
            if (target.PSystem is { } pSystem
                && pSystem.AtFetch(target.Machine.Console.Processor.Registers.ProgramCounter))
            {
                return pSystem.ObserveFetch()
                    ?? throw new AssertFailedException("The registers do not make sense.");
            }
        }

        return null;
    }

    /// <summary>
    ///  Extended BASIC speaks a word of the Speech Synthesizer's vocabulary, and uses the 32K memory expansion, TI's
    ///  card's, the console's own or the Super AMS card's.
    /// </summary>
    /// <param name="expansion">The launch's <c>memoryExpansion</c>.</param>
    [TestMethod]
    [DataRow("true")]
    [DataRow("16-bit")]
    [DataRow("ams-1m")]
    public void ExtendedBasicSpeaksAndUsesTheMemoryExpansion(string expansion)
    {
        string[] cartridge = ["cartridges/TIEXTC.BIN", "cartridges/TIEXTD.BIN", "cartridges/TIEXTG.BIN"];
        Ti99Machine machine = Start(
            ["ti99_speech/cd2325a.u2a", "ti99_speech/cd2326a.u2b", .. cartridge],
            new JsonObject
            {
                ["memoryExpansion"] = expansion,
                ["speech"] = true
            },
            chips => new Ti99Cartridge(chips[2], chips[3], chips[4]));

        Type(machine, "CALL INIT\rCALL LOAD(-24576,85)\rCALL PEEK(-24576,A)\rPRINT A\r");
        machine.Run(Second);
        Screen(machine).Should().Contain(" 85 ");

        Type(machine, "CALL SAY(\"HELLO\")");
        PeakAudioSink quiet = new();
        machine.Console.Audio.Sink = quiet;
        machine.Run(Second / 4);
        PeakAudioSink speaking = new();
        machine.Console.Audio.Sink = speaking;
        Type(machine, "\r");
        machine.Run(Second);
        speaking.Peak.Should().BeGreaterThan(quiet.Peak + 0.2f);
    }

    /// <summary>
    ///  The SDK's portable macros edit a line with TI BASIC's keys, keep to its room, scroll the screen, and leave the
    ///  console's workspace and stack word as the program had them.
    /// </summary>
    [TestMethod]
    public void PortableMacrosEditLinesAndScroll()
    {
        const int Room = 41;
        string folder = Directory.CreateTempSubdirectory("retrocore-ti99-").FullName;
        try
        {
            File.WriteAllText(Path.Join(folder, "retrocore.json"), """
                {
                  "sdk": "1", "cpu": "tms9900", "sources": ["main.s"], "entry": "Main",
                  "targets": {
                    "t": { "machine": "ti99-4a", "environment": "bare", "options": { "memoryExpansion": true } }
                  }
                }
                """);

            // A value for each of the console's registers.
            string pattern = string.Concat(
                Enumerable.Range(0, 16).Select(register => $"    li   R{register}, {register} * $765\n"));

            File.WriteAllText(Path.Join(folder, "main.s"), $"""
                .include <rc.inc>
                .section CODE
                Main:
                    lwpi GplWorkspace
                {pattern}
                    mov  R3, @$8380
                    lwpi Scratchpad
                Again:
                    li   R0, '>' * $100
                    rc_putchar
                    rc_getline Line, {Room}
                    mov  R0, @Length
                    inc  @Lines
                    li   R1, GplWorkspace
                    li   R2, Kept
                Keep:
                    mov  *R1+, *R2+
                    ci   R1, GplWorkspace + 32
                    jne  Keep
                    mov  @$8380, *R2
                    li   R1, Line
                Next:
                    movb *R1+, R0
                    jeq  Shown
                    rc_putchar
                    jmp  Next
                Shown:
                    li   R0, RC_NEWLINE * $100
                    rc_putchar
                    jmp  Again
                .section DATA
                Lines: .dbyt 0
                Length: .dbyt 0
                .section BSS
                Kept: .res 34
                Line: .res {Room}
                """);

            TargetBuild build = ProjectBuild.Assemble(RetrocoreProject.Load(folder).Target("t"));
            AssemblyResult program = build.Result;
            Ti99DebugTarget target = Launch(new JsonObject { ["memoryExpansion"] = true });

            Ti99Machine machine = target.Machine;
            foreach ((int address, ReadOnlyMemory<byte> bytes) in build.Segments) { target.Load(address, bytes.Span); }
            target.ProgramCounter = (uint)program.Symbols["Main"];
            machine.Run(Second);

            Enter("abc", () => Press(Ti99Key.S), "d", "abd");
            Enter("xyz", () => Press(Ti99Key.D3), "q", "q");
            Enter("gone", () => Press(Ti99Key.V), "~", "gone~");
            Row(0).Should().Be(">abd");
            Row(1).Should().Be("abd");
            Row(3).Should().Be("q");

            // CLEAR ends the line itself, and leaves it empty.
            Type(machine, "lost");
            Press(Ti99Key.D4);
            Word("Length").Should().Be(0);
            Word("Lines").Should().Be(4);

            // The room keeps a character for the ending 0; the line's text wraps after the screen's column 32.
            string text = new('w', Room + 5);
            Enter(text, edit: null, "", text[..(Room - 1)]);
            Row(8).Should().Be($">{text[..31]}");
            Row(9).Should().Be(text[..(Room - 1 - 31)]);

            for (int line = 0; line < 9; line++) { Enter($"{line}", edit: null, "", $"{line}"); }
            Row(22).Should().Be("8");
            Row(21).Should().Be(">8");
            Row(20).Should().Be("7");

            Word("Lines").Should().Be(14);
            byte[] kept = Bytes("Kept", 34);
            Enumerable.Range(0, 17).Select(index => kept[index * 2] << 8 | kept[index * 2 + 1])
                .Should().Equal([.. Enumerable.Range(0, 16).Select(register => register * 0x765), 3 * 0x765]);

            void Enter(string first, Action? edit, string last, string expected)
            {
                Type(machine, first);
                edit?.Invoke();
                Type(machine, $"{last}\r");
                machine.Run(Second / 2);
                Word("Length").Should().Be(expected.Length);
                Bytes("Line", expected.Length + 1).Should().Equal([.. Encoding.ASCII.GetBytes(expected), 0]);
            }

            void Press(Ti99Key key)
            {
                foreach (bool down in (bool[])[true, false])
                {
                    machine.Console.Keyboard.SetKey(Ti99Key.Function, down);
                    machine.Console.Keyboard.SetKey(key, down);
                    machine.Run(Second / 5);
                }
            }

            byte[] Bytes(string symbol, int length) =>
            [
                .. Enumerable.Range((int)program.Symbols[symbol], length)
                    .Select(at => machine.Console.Bus.Peek((ushort)at))
            ];

            int Word(string symbol) => Bytes(symbol, 2) is [byte high, byte low] ? high << 8 | low : -1;
            string Row(int row) => Screen(machine, offset: 0).Substring(row * 32, 32).TrimEnd();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Launches the machine and goes from its title screen into TI BASIC or, with one, the cartridge.
    /// </summary>
    private static Ti99Machine Start(
        string[]? dumps = null,
        JsonObject? args = null,
        Func<byte[][], Ti99Cartridge>? cartridge = null)
    {
        dumps ??= [];
        if (dumps.Length > 0) { RequireDumps([.. s_console, .. dumps]); }
        Ti99Machine machine = Launch(args ?? []).Machine;
        if (cartridge is not null)
        {
            machine.Insert(cartridge([.. dumps.Select(dump => File.ReadAllBytes(Path.Join(RomRoot, dump)))]));
            machine.PowerOn();
        }

        machine.Run(4 * Second);
        Screen(machine, offset: 0).Should().Contain("READY-PRESS ANY KEY TO BEGIN");
        Type(machine, " ");
        machine.Run(Second);
        Type(machine, cartridge is null ? "1" : "2");
        machine.Run(4 * Second);
        return machine;
    }

    /// <summary>
    ///  Launches the machine on the console's dumps, or without them on the SDK's build.
    /// </summary>
    private static Ti99DebugTarget Launch(JsonObject args, string[]? dumps = null)
    {
        if ((dumps ?? s_console).All(dump => File.Exists(Path.Join(RomRoot, dump)))) { args["romDirectory"] = RomRoot; }
        else { args["roms"] = "sdk"; }
        args["sound"] = "off";
        args["controllers"] = false;
        return Ti99DebugTarget.Launch(args);
    }

    /// <summary>
    ///  Ends the test as inconclusive unless the dumps are there.
    /// </summary>
    private static void RequireDumps(string[] dumps)
    {
        foreach (string dump in dumps)
        {
            if (!File.Exists(Path.Join(RomRoot, dump)))
            {
                Assert.Inconclusive($"Set RETROCORE_TI99_ROMS to a folder with MAME's TI-99/4A sets ({dump}).");
            }
        }
    }

    private static void Type(Ti99Machine machine, string text)
    {
        foreach (char character in text)
        {
            machine.Console.Typing.Type(character).Should().BeTrue();
        }

        // A key takes about a sixth of a second, more after a line BASIC works on.
        for (int i = 0; machine.Console.Typing.Pending > 0; i++)
        {
            i.Should().BeLessThan(text.Length + 60, "the program takes the keys");
            machine.Run(Second);
        }
    }

    /// <summary>
    ///  The screen's text, its rows joined.
    /// </summary>
    private static string Screen(Ti99Machine machine, int offset = BasicOffset)
    {
        ReadOnlySpan<byte> memory = machine.Console.Bus.Video.Memory;
        int names = (machine.Console.Bus.Video.Registers[2] & 0x0F) << 10;
        char[] text = new char[24 * 32];
        for (int i = 0; i < text.Length; i++)
        {
            int code = memory[names + i] - offset;
            text[i] = code is >= ' ' and <= '~' ? (char)code : ' ';
        }

        return new string(text);
    }

    /// <summary>
    ///  An empty disk of 40 tracks, 90 KB by default, as the disk manager formats one: the volume information block, with
    ///  sectors 0 and 1 in use, and an empty directory.
    /// </summary>
    private static byte[] FormattedDisk(int sectorsPerTrack = Ti99DiskFormat.SectorsPerTrack, int sides = 1)
    {
        int sectors = sides * Ti99DiskFormat.Tracks * sectorsPerTrack;
        byte[] image = new byte[sectors * Ti99DiskFormat.SectorSize];
        "TESTDISK  "u8.CopyTo(image);
        image[10] = (byte)(sectors >> 8);
        image[11] = (byte)sectors;
        image[12] = (byte)sectorsPerTrack;
        "DSK "u8.CopyTo(image.AsSpan(13));
        image[17] = Ti99DiskFormat.Tracks;
        image[18] = (byte)sides;
        image[19] = (byte)(sectorsPerTrack == Ti99DiskFormat.SectorsPerTrack ? 1 : 2);
        image[56] = 0b11;
        image.AsSpan(56 + (sectors / 8), 200 - (sectors / 8)).Fill(0xFF);
        return image;
    }
}
