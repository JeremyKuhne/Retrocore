// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Apple2gs;
using static Retrocore.Tests.Apple2gsSlotFirmwareTests;

namespace Retrocore.Tests;

/// <summary>
///  The tool sets in bank <c>$FE</c> of the Apple IIgs's ROM, called as a program calls them.
/// </summary>
/// <remarks>
///  <para>
///   The tests show what Apple's code does where the <em>Apple IIgs Toolbox Reference</em> says something else or
///   nothing, and which ROM changed it. The tests are inconclusive without Apple's ROMs and firmware
///   (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsToolboxTests
{
    // The tool sets.
    private const byte Locator = 1, Memory = 2, Miscellaneous = 3, QuickDraw = 4, Desk = 5, Events = 6, Sane = 10;
    private const byte IntegerMath = 11, TextTools = 12;

    private const byte StartUp = 0x02, NewHandle = 0x09;
    private const ushort Owner = 0x1077;

    // The tests' memory: pointers and sizes, the bytes of a call, and the pages of a tool set.
    private const ushort Pointer = 0x2100, Size = 0x2104, PadWord = 0x2106, Source = 0x3000, Other = 0x3010, Target = 0x4000;
    private const ushort Pages = 0x5000;

    /// <summary>
    ///  The errors of <c>GetFuncPtr</c> are not the guide's $0001 and $0002: they are $0011 and $0012, the first in
    ///  <c>SetWAP</c> too, and ROM 03 puts the tool set's number before them.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void ToolLocatorHasErrors(Apple2gsRomVersion version)
    {
        const byte GetFuncPtr = 0x0B, SetWAP = 0x0D;
        const ushort NoSet = 0x40;
        Apple2gsMachine machine = Applesoft(version);
        ushort high = version == Apple2gsRomVersion.Rom03 ? (ushort)0x0100 : (ushort)0;
        Get(machine, Locator, GetFuncPtr, 2, 0, 0x0100 * GetFuncPtr + Locator).Results[1].Should().Be(0xFE);
        Call(machine, Locator, GetFuncPtr, 2, 0, 0x0900 + NoSet).Error.Should().Be((ushort)(high + 0x11));
        Call(machine, Locator, GetFuncPtr, 2, 0, 0xF000 + Locator).Error.Should().Be((ushort)(high + 0x12));
        Call(machine, Locator, SetWAP, 0, 0, NoSet, 0x12, 0x3456).Error.Should().Be((ushort)(high + 0x11));
    }

    /// <summary>
    ///  A Fixed ratio to 0 has the high word $7FFF for either sign, and its low word stays as the call has it.
    ///  <c>Long2Dec</c> of a multiple of $0A000000 gives only "0", and its digits end early after a quotient that is a
    ///  multiple of $01000000, until ROM 03 changed it.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void NumbersAreConverted(Apple2gsRomVersion version)
    {
        const byte FixRatio = 0x0E, Int2Hex = 0x22, Long2Dec = 0x27;
        Apple2gsMachine machine = Applesoft(version);
        Get(machine, IntegerMath, FixRatio, 2, 1, 2).Long.Should().Be(0x8000);
        Get(machine, IntegerMath, FixRatio, 2, 1, 0).Long.Should().Be(0x7FFF_0000);
        Get(machine, IntegerMath, FixRatio, 2, 0xFFFF, 0).Long.Should().Be(0x7FFF_0000);

        Decimal(167_772_159).Should().Be("  167772159");
        Decimal(167_772_160).Should().Be(version == Apple2gsRomVersion.Rom03 ? "  167772160" : "          0");

        // The length is taken as a byte.
        Poke(machine, Target, "........"u8);
        Get(machine, IntegerMath, Int2Hex, 0, 0x12AB, 0, Target, 0x0104);
        Encoding.ASCII.GetString(Apple2gsToolCall.Bytes(machine, Target, 8)).Should().Be("12AB....");
        Call(machine, IntegerMath, Int2Hex, 0, 0x12AB, 0, Target, 3).Error.Should().Be(0x0B04);

        string Decimal(uint value)
        {
            Get(machine, IntegerMath, Long2Dec, 0, (ushort)(value >> 16), (ushort)value, 0, Target, 11, 0);
            return Encoding.ASCII.GetString(Apple2gsToolCall.Bytes(machine, Target, 11));
        }
    }

    /// <summary>
    ///  An empty text gives the call's own number as an error in ROM 01. ROM 03 changed that for the text that a zero
    ///  ends. A device that does not exist loses the call's caller, and only ROM 03 has the guide's error for it.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void TextToolsTakeEmptyTexts(Apple2gsRomVersion version)
    {
        const byte InitTextDev = 0x15, WriteString = 0x1C, TextWriteBlock = 0x1E, WriteCString = 0x20;
        Apple2gsMachine machine = Applesoft(version);
        bool first = version == Apple2gsRomVersion.Rom00;
        Poke(machine, Source, [0]);
        Call(machine, TextTools, WriteString, 0, 0, Source).Error.Should().Be(first ? (ushort)0 : (ushort)0x1C0C);
        Call(machine, TextTools, TextWriteBlock, 0, 0, Source, 0, 0).Error.Should().Be(first ? (ushort)0 : (ushort)0x1E0C);
        Call(machine, TextTools, WriteCString, 0, 0, Source).Error
            .Should().Be(version == Apple2gsRomVersion.Rom01 ? (ushort)0x200C : (ushort)0);

        Get(machine, TextTools, InitTextDev, 0, 1);
        ushort? expected = version == Apple2gsRomVersion.Rom03 ? 0x0C01 : null;
        (Apple2gsToolCall.Try(machine, TextTools, InitTextDev, 0, 9)?.Error).Should().Be(expected);
    }

    /// <summary>
    ///  IDs of a type get the first free number, whatever the program's own bits are. Deleting one that is not there is no
    ///  error.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void IdentifiersAreCounted(Apple2gsRomVersion version)
    {
        const byte GetNewID = 0x20, DeleteID = 0x21, StatusID = 0x22;
        Apple2gsMachine machine = Applesoft(version);
        Get(machine, Miscellaneous, GetNewID, 1, 0x1000).Word.Should().Be(0x1001);
        Get(machine, Miscellaneous, GetNewID, 1, 0x1000).Word.Should().Be(0x1002);
        Get(machine, Miscellaneous, GetNewID, 1, 0x1200).Word.Should().Be(0x1203);
        Get(machine, Miscellaneous, DeleteID, 0, 0x1001);
        Call(machine, Miscellaneous, StatusID, 0, 0x1001).Error.Should().Be(0x030B);
        Get(machine, Miscellaneous, StatusID, 0, 0x1202);
        Get(machine, Miscellaneous, DeleteID, 0, 0x1099);

        // ROM 00 goes on from the last ID that it made, and keeps that one's own bits too.
        Get(machine, Miscellaneous, GetNewID, 1, 0x1000).Word
            .Should().Be(version == Apple2gsRomVersion.Rom00 ? (ushort)0x1204 : (ushort)0x1001);
    }

    /// <summary>
    ///  ROM 03's table of IDs starts empty. The first ID goes to the word after the table's own, where the second one
    ///  goes too, so the second is the same. ROM 01's starts with the tool set's own ID.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="second">The second ID.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01, 0x1002)]
    [DataRow(Apple2gsRomVersion.Rom03, 0x1001)]
    public void EmptyIdTableLosesAnId(Apple2gsRomVersion version, int second)
    {
        const byte BootInit = 0x01, GetNewID = 0x20;
        Apple2gsMachine machine = Applesoft(version);
        Get(machine, Miscellaneous, BootInit, 0);
        Get(machine, Miscellaneous, GetNewID, 1, 0x1000).Word.Should().Be(0x1001);
        Get(machine, Miscellaneous, GetNewID, 1, 0x1000).Word.Should().Be((ushort)second);
    }

    /// <summary>
    ///  A heartbeat task needs its signature, and is in the list once. A damaged list gives an error without the tool
    ///  set's number to <c>SetHeartBeat</c>, and with it to <c>DelHeartBeat</c>.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void HeartbeatTasksAreChecked(Apple2gsRomVersion version)
    {
        const byte SetHeartBeat = 0x12, DelHeartBeat = 0x13;
        const ushort Task = 0x6000, NextTask = 0x6100;
        byte[] task = [0, 0, 0, 0, 1, 0, 0x5A, 0xA5, 0x6B];
        Apple2gsMachine machine = Applesoft(version);
        Set(Task).Should().Be(0x0304);
        Poke(machine, Task, task);
        Poke(machine, NextTask, task);
        Set(Task).Should().Be(0);
        Set(Task).Should().Be(0x0303);
        Poke(machine, Task + 6, [0, 0]);
        Set(NextTask).Should().Be(0x0005);
        Remove(NextTask).Should().Be(0x0305);
        Poke(machine, Task + 6, [0x5A, 0xA5]);
        Remove(Task).Should().Be(0);
        Remove(Task).Should().Be(0x0306);

        ushort Set(ushort task) => Call(machine, Miscellaneous, SetHeartBeat, 0, 0, task).Error;
        ushort Remove(ushort task) => Call(machine, Miscellaneous, DelHeartBeat, 0, 0, task).Error;
    }

    /// <summary>
    ///  Four bytes that repeat become a packet. The packet for them is unpacked past the end of the room, because
    ///  the check takes it for half as long as it is: 12 bytes go to a room of 6, and the size becomes negative.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void PacketsGoPastTheRoom(Apple2gsRomVersion version)
    {
        const byte PackBytes = 0x26, UnPackBytes = 0x27;
        Apple2gsMachine machine = Applesoft(version);
        Poke(machine, Source, [1, 2, 3, 4, 1, 2, 3, 4, 1, 2, 3, 4, 1, 2, 3, 4]);
        Poke(machine, Pointer, [Source & 0xFF, Source >> 8, 0, 0, 16, 0]);
        Call(machine, Miscellaneous, PackBytes, 1, 0, Pointer, 0, Size, 0, Target, 0x40).Word.Should().Be(5);
        Apple2gsToolCall.Bytes(machine, Target, 5).Should().Equal(0x83, 1, 2, 3, 4);

        Poke(machine, Target, [0x82, 0x11, 0x22, 0x33, 0x44]);
        Poke(machine, Source, Enumerable.Repeat((byte)0xEE, 16).ToArray());
        Poke(machine, Pointer, [Source & 0xFF, Source >> 8, 0, 0, 6, 0]);
        Call(machine, Miscellaneous, UnPackBytes, 1, 0, Target, 5, 0, Pointer, 0, Size).Word.Should().Be(5);
        Apple2gsToolCall.Bytes(machine, Source, 14).Should()
            .Equal(0x11, 0x22, 0x33, 0x44, 0x11, 0x22, 0x33, 0x44, 0x11, 0x22, 0x33, 0x44, 0xEE, 0xEE);

        Apple2gsToolCall.Bytes(machine, Pointer, 6).Should().Equal((Source & 0xFF) + 12, Source >> 8, 0, 0, 0xFA, 0xFF);
    }

    /// <summary>
    ///  <c>Munger</c> replaces bytes in a text, whose size stays the same. It uses the word with the pad character for its
    ///  own numbers, leaves the caller's result as it was after a replacement, and without new bytes moves the pointer by
    ///  their size and not by that of the bytes it found.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void MungerReplacesBytes(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        Poke(machine, Other, "cdXYZ"u8);
        Munge(target: Other, targetSize: 2, replacement: Other + 2, size: 3).Should().Be(0);
        Text().Should().Be("abXYZefg");
        Apple2gsToolCall.Bytes(machine, Pointer, 8).Should().Equal((Source & 0xFF) + 5, Source >> 8, 0, 0, 3, 0, 0xFF, 0xFF);

        Munge(target: Other, targetSize: 2, replacement: 0, size: 5).Should().Be(0);
        Text().Should().Be("abcdefgh");
        Apple2gsToolCall.Bytes(machine, Pointer, 8).Should().Equal((Source & 0xFF) + 7, Source >> 8, 0, 0, 4, 0, 0, 0);

        Munge(target: Other + 2, targetSize: 3, replacement: Other, size: 2).Should().Be(0xFFFF);
        Text().Should().Be("abcdefgh");

        ushort Munge(ushort target, ushort targetSize, ushort replacement, ushort size)
        {
            const byte Munger = 0x28;
            Poke(machine, Source, "abcdefgh"u8);
            Poke(machine, Pointer, [Source & 0xFF, Source >> 8, 0, 0, 8, 0, (byte)'.', 0]);
            return Call(
                machine,
                Miscellaneous,
                Munger,
                1,
                0,
                Pointer,
                0,
                Size,
                0,
                target,
                targetSize,
                0,
                replacement,
                size,
                0,
                PadWord).Word;
        }

        string Text() => Encoding.ASCII.GetString(Apple2gsToolCall.Bytes(machine, Source, 8));
    }

    /// <summary>
    ///  <c>InstallCDA</c> uses eight bytes of the program's direct page in ROMs 00 and 01. They have room for
    ///  13, with the ROM's own, and give the call's number as the error for a full menu, where their code has $0501.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void AccessoryChangesTheDirectPage(Apple2gsRomVersion version)
    {
        const byte InstallCDA = 0x0F;
        Apple2gsMachine machine = Applesoft(version);
        uint handle = Get(machine, Memory, NewHandle, 2, 0, 0x20, Owner, 0, 0, 0).Long;
        Get(machine, Desk, StartUp, 0);
        byte[] mine = [.. Enumerable.Repeat((byte)0x55, 8)];
        Poke(machine, 0x3C, mine);
        Get(machine, Desk, InstallCDA, 0, (ushort)(handle >> 16), (ushort)handle);
        byte[] after = Apple2gsToolCall.Bytes(machine, 0x3C, 8);
        if (version == Apple2gsRomVersion.Rom03) { after.Should().Equal(mine); }
        else { after.Should().NotContain((byte)0x55); }

        // The menu has the ROM's own accessory too.
        for (int i = 1; i < 12; i++) { Get(machine, Desk, InstallCDA, 0, (ushort)(handle >> 16), (ushort)handle); }
        Call(machine, Desk, InstallCDA, 0, (ushort)(handle >> 16), (ushort)handle).Error
            .Should().Be(version == Apple2gsRomVersion.Rom03 ? (ushort)0 : (ushort)0x0F05);
    }

    /// <summary>
    ///  A full queue loses its oldest event. ROM 00 does not check the kind of an event, and the queue has a most size.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void FullQueueLosesTheOldestEvent(Apple2gsRomVersion version)
    {
        const byte PostEvent = 0x14, GetOSEvent = 0x16;
        Apple2gsMachine machine = Applesoft(version);
        Call(machine, Events, PostEvent, 1, 10, 0, 1).Error.Should().Be(0x0603);
        Call(machine, Events, StartUp, 0, Pages, 3640, 0, 640, 0, 200, Owner).Error.Should().Be(0x0606);
        Get(machine, Events, StartUp, 0, Pages, 3, 0, 640, 0, 200, Owner);
        for (ushort kind = 10; kind < 14; kind++)
        {
            Get(machine, Events, PostEvent, 1, kind, 0x1234, kind).Word.Should().Be(0);
        }

        for (ushort kind = 11; kind < 14; kind++)
        {
            Get(machine, Events, GetOSEvent, 1, 0xFFFF, 0, Target).Word.Should().Be(1);
            Apple2gsToolCall.Bytes(machine, Target, 6).Should().Equal((byte)kind, 0, (byte)kind, 0, 0x34, 0x12);
        }

        Get(machine, Events, GetOSEvent, 1, 0xFFFF, 0, Target).Word.Should().Be(0);
        if (version != Apple2gsRomVersion.Rom00)
        {
            Call(machine, Events, PostEvent, 1, 16, 0, 0).Error.Should().Be(0x0604);
        }
    }

    /// <summary>
    ///  The NaN of a comp's has the code 22, and the manual's 20 from ROM 03 on. In ROMs 01 and 03 A comes back with a
    ///  word of the program's direct page.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void CompHasItsNan(Apple2gsRomVersion version)
    {
        const byte SANEFP816 = 0x09;
        const ushort CompToExtended = 0x050E;
        Apple2gsMachine machine = Applesoft(version);
        Get(machine, Sane, StartUp, 0, Pages);
        Poke(machine, Source, [0, 0, 0, 0, 0, 0, 0, 0x80]);
        Poke(machine, 0x38, [0x38, 0x39]);
        Apple2gsToolCall call = Call(machine, Sane, SANEFP816, 0, 0, Source, 0, Target, CompToExtended);
        call.Carry.Should().BeFalse();
        call.Error.Should().Be(version == Apple2gsRomVersion.Rom00 ? (ushort)0 : (ushort)0x3938);
        Apple2gsToolCall.Bytes(machine, Target, 10).Should().Equal(
            0, 0, 0, 0, 0, 0, version == Apple2gsRomVersion.Rom03 ? (byte)20 : (byte)22, 0x40, 0xFF, 0xFF);
    }

    /// <summary>
    ///  The scanners and the formatter have the opwords 0, 1 and 2. The <em>Apple Numerics Manual</em> has 2 for a Pascal
    ///  string, 3 for the way to a string, and 4 for a C string, but all of these read a C string.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void DecimalsHaveOtherOpwords(Apple2gsRomVersion version)
    {
        const byte SANEDecStr816 = 0x0A;
        const ushort PascalString = 0, ToString = 1, CString = 2, Index = 0x3080, Flag = 0x3090, Style = 0x30A0;
        Apple2gsMachine machine = Applesoft(version);
        Get(machine, Sane, StartUp, 0, Pages);
        Poke(machine, Source, [4, .. "12.5"u8]);
        Poke(machine, Other, [.. "12.5"u8, 0]);
        byte[] record = [0, 0, 0xFF, 0xFF, 3, .. "125"u8];
        Scan(Source, index: 1, PascalString).Should().Equal(record);
        Scan(Other, index: 0, CString).Should().Equal(record);
        Scan(Other, index: 0, opword: 3).Should().Equal(record);
        Scan(Other, index: 0, opword: 4).Should().Equal(record);

        // Two digits after the point.
        Poke(machine, Style, [1, 0, 2, 0]);
        Poke(machine, Source, new byte[8]);
        Call(machine, Sane, SANEDecStr816, 0, 0, Style, 0, Target, 0, Source, ToString).Carry.Should().BeFalse();
        Apple2gsToolCall.Bytes(machine, Source, 6).Should().Equal([5, .. "12.50"u8]);

        byte[] Scan(ushort text, byte index, ushort opword)
        {
            Poke(machine, Index, [index, 0]);
            Poke(machine, Target, new byte[32]);
            Call(machine, Sane, SANEDecStr816, 0, 0, text, 0, Index, 0, Target, 0, Flag, opword).Carry.Should().BeFalse();
            return Apple2gsToolCall.Bytes(machine, Target, record.Length);
        }
    }

    /// <summary>
    ///  A second <c>OpenRgn</c> gives the error $4031 where the guide has $0430, which ROM 03 gives. A
    ///  polygon has the guide's errors, and mapping from an empty rectangle multiplies by its target's size.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void RegionsOpenOnce(Apple2gsRomVersion version)
    {
        const byte OpenRgn = 0x6D, OpenPoly = 0xC1, ClosePoly = 0xC2, MapPt = 0x8A;
        Apple2gsMachine machine = Applesoft(version);
        AnswerSystemCalls(machine);
        Get(machine, QuickDraw, StartUp, 0, Pages, 0, 0, Owner);
        Get(machine, QuickDraw, OpenRgn, 0);
        Call(machine, QuickDraw, OpenRgn, 0).Error
            .Should().Be(version == Apple2gsRomVersion.Rom03 ? (ushort)0x0430 : (ushort)0x4031);

        Get(machine, QuickDraw, OpenPoly, 2);
        Call(machine, QuickDraw, OpenPoly, 2).Error.Should().Be(0x0440);
        Get(machine, QuickDraw, ClosePoly, 0);
        Call(machine, QuickDraw, ClosePoly, 0).Error.Should().Be(0x0441);

        Map(size: 10).Should().Equal(50, 0, 50, 0);
        Map(size: 0).Should().Equal(500 & 0xFF, 500 >> 8, 500 & 0xFF, 500 >> 8);

        byte[] Map(byte size)
        {
            Poke(machine, Source, [0, 0, 0, 0, size, 0, size, 0]);
            Poke(machine, Other, [0, 0, 0, 0, 100, 0, 100, 0]);
            Poke(machine, Target, [5, 0, 5, 0]);
            Get(machine, QuickDraw, MapPt, 0, 0, Target, 0, Source, 0, Other);
            return Apple2gsToolCall.Bytes(machine, Target, 4);
        }
    }

    /// <summary>
    ///  The seed of <c>Random</c> becomes 16807 times itself, modulo 2^31 - 1, but for a carry that is lost.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void RandomLosesACarry(Apple2gsRomVersion version)
    {
        const byte Random = 0x86, SetRandSeed = 0x87;
        const ushort RandomSeed = Pages + 0x0100;
        Apple2gsMachine machine = Applesoft(version);
        AnswerSystemCalls(machine);
        Get(machine, QuickDraw, StartUp, 0, Pages, 0, 0, Owner);
        Get(machine, QuickDraw, SetRandSeed, 0, 0, 1);
        long seed = 1;
        foreach (uint lost in (uint[])[0, 0, 0, 0x1_0000])
        {
            seed = seed * 16807 % int.MaxValue;
            Get(machine, QuickDraw, Random, 1).Word.Should().Be((ushort)seed);
            BitConverter.ToUInt32(Apple2gsToolCall.Bytes(machine, RandomSeed, 4)).Should().Be((uint)seed - lost);
        }
    }

    // ROM 03 calls the operating system as QuickDraw starts. This answers each call with an error, after its 6 bytes.
    private static void AnswerSystemCalls(Apple2gsMachine machine) =>
        Poke(machine, 0xE1_00A8, [0xA3, 0x01, 0x18, 0x69, 0x06, 0x00, 0x83, 0x01, 0xA9, 0x2E, 0x00, 0x38, 0x6B]);

    // Calls a function, which comes back with its parameters taken off the stack.
    private static Apple2gsToolCall Call(
        Apple2gsMachine machine,
        byte toolSet,
        byte function,
        int resultWords,
        params ReadOnlySpan<ushort> arguments)
    {
        Apple2gsToolCall? call = Apple2gsToolCall.Try(machine, toolSet, function, resultWords, arguments);
        call.Should().NotBeNull();
        Apple2gsToolCall result = call.GetValueOrDefault();
        result.BytesLeft.Should().Be(0);
        return result;
    }

    // Calls a function that has no error.
    private static Apple2gsToolCall Get(
        Apple2gsMachine machine,
        byte toolSet,
        byte function,
        int resultWords,
        params ReadOnlySpan<ushort> arguments)
    {
        Apple2gsToolCall call = Call(machine, toolSet, function, resultWords, arguments);
        call.Error.Should().Be(0);
        call.Carry.Should().BeFalse();
        return call;
    }
}
