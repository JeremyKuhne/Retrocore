// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Debug.Project;
using Retrocore.Hosting.Project;

namespace Retrocore.Tests;

/// <summary>
///  The debugger's memory guard: which of a program's writes it reports against the target's memory map.
/// </summary>
[TestClass]
public sealed class MemoryGuardTests
{
    // Where the test program's one instruction is: the Apple II maps' load address.
    private const uint Program = 0x6000;

    // A stack pointer far from what the tests write.
    private const int Stack = 0xFF;

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), "retrocore-guard-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(_folder);
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        if (Directory.Exists(_folder)) { Directory.Delete(_folder, recursive: true); }
    }

    /// <summary>
    ///  A write the program makes into an area its map keeps is reported once, naming the area, the value and where
    ///  the program wrote it; another area is reported on its own, and a new run reports again.
    /// </summary>
    [TestMethod]
    public void KeptAreasAreReportedOnce()
    {
        MemoryGuard guard = Guard();
        guard.Watches.Should().BeTrue();
        const string Vectors = "the vectors: DOS's at $03D0, kept for a program DOS may run, and the Monitor's BRK, reset, NMI and IRQ vectors from $03F0";
        string expected = $"The program wrote $5A to $03F2, in {Vectors} ($03D0-$03FF), which its memory map keeps, at $6000. Free the area in the target's 'memoryMap' if the program means to use it.";
        guard.Check(Program, Stack, 0x03F2, 0x5A).Should().Be(expected);
        guard.Check(Program, Stack, 0x03F3, 0x5A).Should().BeNull("the area was reported");
        guard.Check(Program, Stack, 0x0200, 0x00).Should().StartWith("The program wrote $00 to $0200, in the Monitor's input buffer");
        guard.Check(Program, Stack, 0xD000, 0x00).Should().Contain("the ROMs");
        guard.Reset();
        guard.Check(Program, Stack, 0x03F3, 0x5A).Should().NotBeNull("a new run reports again");
    }

    /// <summary>
    ///  The areas the map marks writable (the stack, the screen, the I/O) and its free RAM are the program's to write.
    /// </summary>
    [TestMethod]
    public void WritableAndFreeAreasAreLeftAlone()
    {
        MemoryGuard guard = Guard();
        guard.Check(Program, Stack, 0x0400, 0xC1).Should().BeNull("the screen is writable");
        guard.Check(Program, Stack, 0xC030, 0x00).Should().BeNull("the I/O is writable");
        guard.Check(Program, Stack, 0x0180, 0x00).Should().BeNull("the stack is writable");
        guard.Check(Program, Stack, 0x0800, 0x00).Should().BeNull("free RAM is the program's");
        guard.Check(Program, Stack, 0x0300, 0x00).Should().BeNull("free RAM is the program's");
    }

    /// <summary>
    ///  Only the program's own instructions are watched: the ROM's routines write their workspace for it.
    /// </summary>
    [TestMethod]
    public void OnlyTheProgramsWritesCount()
    {
        MemoryGuard guard = Guard();
        guard.Check(0xFD0C, Stack, 0x0200, 0x8D).Should().BeNull("the Monitor's GETLN fills its own buffer");
        guard.Check(0x5FFF, Stack, 0x0200, 0x8D).Should().BeNull("the byte before the program is not the program's");
        guard.Check(Program, Stack, 0x0200, 0x8D).Should().NotBeNull();
    }

    /// <summary>
    ///  The zero page is not watched: a program sets the system's parameters there, such as the Monitor's prompt.
    /// </summary>
    [TestMethod]
    public void TheZeroPageIsNotWatched()
    {
        MemoryGuard guard = Guard();
        guard.Check(Program, Stack, 0x33, 0xBE).Should().BeNull("a program sets the Monitor's prompt character");
        guard.Check(Program, Stack, 0x00, 0x01).Should().BeNull("no zero page byte is watched");
    }

    /// <summary>
    ///  A target's <c>memoryMap</c> that frees an area lets the program write it.
    /// </summary>
    [TestMethod]
    public void TheTargetsMapChangesWhatIsKept()
    {
        MemoryGuard guard = Guard("\"memoryMap\": { \"free\": [{ \"start\": \"$0200\", \"end\": \"$02FF\" }] }");
        guard.Check(Program, Stack, 0x0200, 0x00).Should().BeNull("the target freed the input buffer");
        guard.Check(Program, Stack, 0x03F0, 0x00).Should().NotBeNull("the vectors are still kept");
    }

    /// <summary>
    ///  A reserved area a target's <c>memoryMap</c> adds is kept unless it says it is writable.
    /// </summary>
    [TestMethod]
    public void AReservedAreaTheTargetAddsIsKeptUnlessWritable()
    {
        const string Kept = "{ \"start\": \"$9000\", \"end\": \"$90FF\", \"why\": \"a card's buffer\" }";
        const string Mailbox = "{ \"start\": \"$9100\", \"end\": \"$91FF\", \"why\": \"a shared mailbox\", \"writable\": true }";
        MemoryGuard guard = Guard($"\"memoryMap\": {{ \"reserved\": [{Kept}, {Mailbox}] }}");
        guard.Check(Program, Stack, 0x9000, 0x00).Should().Contain("in a card's buffer ($9000-$90FF)");
        guard.Check(Program, Stack, 0x9100, 0x00).Should().BeNull("the area is writable");
    }

    /// <summary>
    ///  A write near the stack pointer is the stack's, wherever the stack is: a CPU whose stack pointer is an address
    ///  may keep it in an area its map reserves. The window wraps as the stack pointer does, within page 1 on the
    ///  6502.
    /// </summary>
    [TestMethod]
    public void WritesNearTheStackAreTheStacks()
    {
        MemoryGuard guard = Guard(stackPage: false);
        guard.Check(Program, 0x0280, 0x027F, 0x00).Should().BeNull("a push writes below the stack pointer");
        guard.Check(Program, 0x0280, 0x0270, 0x00).Should().BeNull("an interrupt saves up to 12 bytes");
        guard.Check(Program, 0x0280, 0x0288, 0x00).Should().BeNull("EX (SP),HL and STD 2,S write above it");
        guard.Reset();
        guard.Check(Program, 0x0280, 0x026F, 0x00).Should().NotBeNull("17 below is outside the window");
        guard.Reset();
        guard.Check(Program, 0x0280, 0x0289, 0x00).Should().NotBeNull("9 above is outside the window");
        guard.Reset();
        guard.Check(Program, 0x0280, 0x0260, 0x00).Should().NotBeNull("the write is not the stack's");
        MemoryGuard rom = Guard("\"memoryMap\": { \"reserved\": [{ \"start\": \"$F000\", \"end\": \"$FFFF\", \"why\": \"a ROM\" }] }");
        rom.Check(Program, 0x05, 0xF003, 0x00).Should().NotBeNull("a 6502 stack is page 1, so $F003 is not the stack's");
        MemoryGuard wrapping = Guard("\"memoryMap\": { \"reserved\": [{ \"start\": \"$0100\", \"end\": \"$01FF\", \"why\": \"a kept stack\" }] }");
        wrapping.Check(Program, 0x01, 0x01FF, 0x00).Should().BeNull("an interrupt's pushes from $0101 wrap to $01FF");
        wrapping.Check(Program, 0x01, 0x01F1, 0x00).Should().BeNull("16 below, wrapped");
        wrapping.Reset();
        wrapping.Check(Program, 0x01, 0x01F0, 0x00).Should().NotBeNull("17 below is outside the window");
        wrapping.Reset();
        wrapping.Check(Program, 0x01, 0x0109, 0x00).Should().BeNull("8 above");
        wrapping.Reset();
        wrapping.Check(Program, 0x01, 0x010A, 0x00).Should().NotBeNull("9 above is outside the window");
        wrapping.Reset();
        wrapping.Check(Program, 0xFA, 0x0101, 0x00).Should().BeNull("7 above $01FA, wrapped");
        MemoryGuard top = Guard("\"memoryMap\": { \"reserved\": [{ \"start\": \"$F000\", \"end\": \"$FFFF\", \"why\": \"a ROM\" }] }", stackPage: false);
        top.Check(Program, 0x0000, 0xFFFF, 0x00).Should().BeNull("a push from SP $0000 writes $FFFF");
        top.Reset();
        top.Check(Program, 0x0000, 0xFFE0, 0x00).Should().NotBeNull("the write is not the stack's");

        // A 65C816 in emulation mode keeps its stack in page 1, so a write just above the page is the program's.
        guard.Reset();
        guard.Check(Program, 0x01FF, 0x0200, 0x00).Should().BeNull("in native mode it is 1 above the stack pointer");
        guard.Check(Program, 0x01FF, 0x0200, 0x00, inPageOne: true).Should().NotBeNull();
    }

    /// <summary>
    ///  A word write counts for either of its bytes, and without a stack, as on the TMS 9900, no write is a stack's.
    /// </summary>
    [TestMethod]
    public void WordsAndStacklessWritesCount()
    {
        MemoryGuard guard = Guard();
        guard.Check(Program, Stack, 0x03CF, 0x12).Should().BeNull("the byte below the vectors is not kept");
        guard.Check(Program, Stack, 0x03CF, 0x1234, isWord: true)
            .Should().StartWith("The program wrote $34 to $03D0, in the vectors");

        TargetBuild build = Build();
        MemoryMap map = build.Map ?? throw new AssertFailedException("The Apple II has a memory map.");
        MemoryGuard stackless = new(map, build.Segments, stackPage: false, hasStack: false);
        stackless.Check(Program, 0x0280, 0x0280, 0x00).Should().NotBeNull("the address given for the stack is not one");
    }

    /// <summary>
    ///  A map field <c>writable</c> must be true or false, and only on a reserved area.
    /// </summary>
    [TestMethod]
    public void WritableMustBeABooleanOnAReservedArea()
    {
        const string NotBoolean = "\"memoryMap\": { \"reserved\": [{ \"start\": \"$9000\", \"end\": \"$90FF\", \"why\": \"a buffer\", \"writable\": \"yes\" }] }";
        const string OnFree = "\"memoryMap\": { \"free\": [{ \"start\": \"$0200\", \"end\": \"$02FF\", \"writable\": true }] }";
        Error(() => Build(NotBoolean)).Should().EndWith("'writable' must be true or false.");
        Error(() => Build(OnFree)).Should().EndWith("is free RAM, so it cannot give 'writable'.");
    }

    private MemoryGuard Guard(string? fields = null, bool stackPage = true)
    {
        TargetBuild build = Build(fields);
        return new(build.Map ?? throw new AssertFailedException("The Apple II has a memory map."), build.Segments, stackPage);
    }

    private TargetBuild Build(string? fields = null)
    {
        File.WriteAllText(Path.Join(_folder, "retrocore.json"), $$"""
            { "sdk": "1", "name": "guard", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "apple2-iiplus", "environment": "bare", "options": { "ramKilobytes": 48 }{{(fields is null ? "" : ", " + fields)}} } } }
            """);

        File.WriteAllText(Path.Join(_folder, "main.s"), "    rts\n");
        return ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
    }

    private static string Error(Action action)
    {
        try
        {
            action();
        }
        catch (ProjectException exception)
        {
            return exception.Message;
        }

        throw new AssertFailedException("Expected a ProjectException.");
    }
}
