// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Apple2gs;
using static Retrocore.Tests.Apple2gsSlotFirmwareTests;

namespace Retrocore.Tests;

/// <summary>
///  The tool sets that the Apple IIgs's ROM 03 added, called as a program calls them.
/// </summary>
/// <remarks>
///  <para>
///   The tests show what Apple's code does where the <em>Apple IIgs Toolbox Reference</em> says something else or
///   nothing. The tests are inconclusive without Apple's ROM and firmware (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsToolSetTests
{
    // The tool sets.
    private const byte Locator = 1, Memory = 2, QuickDraw = 4, Events = 6, Windows = 14, Menus = 15, Controls = 16, LineEdit = 20;
    private const byte Dialogs = 21, Scrap = 22, Fonts = 27, Lists = 28;

    private const byte StartUp = 0x02, Status = 0x06;
    private const ushort Owner = 0x1077;

    // The tests' memory: what a call takes, a rectangle, what a call stores, and the pages of the tool sets.
    private const ushort Source = 0x3000, Rectangle = 0x3040, Record = 0x3100, Target = 0x4000, Pages = 0x5000;

    // The answers of the operating system.
    private const ushort Answers = 0x2E00;

    /// <summary>
    ///  Scraps of one type add up, a type that is not there is error $1610, and <c>ZeroScrap</c> counts.
    /// </summary>
    [TestMethod]
    public void ScrapAddsUp()
    {
        const byte ZeroScrap = 0x0B, PutScrap = 0x0C, GetScrapSize = 0x0F, GetScrapCount = 0x12;
        Apple2gsMachine machine = Start();
        ushort count = Get(machine, Scrap, GetScrapCount, 1).Word;
        Get(machine, Scrap, PutScrap, 0, 0, 5, 0, 0, Source);
        Get(machine, Scrap, PutScrap, 0, 0, 5, 0, 0, Source);
        Get(machine, Scrap, GetScrapSize, 2, 0).Long.Should().Be(10);
        Call(machine, Scrap, GetScrapSize, 2, 1).Error.Should().Be(0x1610);
        Get(machine, Scrap, GetScrapCount, 1).Word.Should().Be(count);

        Get(machine, Scrap, ZeroScrap, 0);
        Get(machine, Scrap, GetScrapCount, 1).Word.Should().Be((ushort)(count + 1));
        Call(machine, Scrap, GetScrapSize, 2, 0).Error.Should().Be(0x1610);
    }

    /// <summary>
    ///  After <c>ScrapReset</c> the Scrap Manager has no work area: its work area pointer is not a handle, and
    ///  <c>PutScrap</c> has the Memory Manager's error.
    /// </summary>
    [TestMethod]
    public void ScrapIsLostAfterReset()
    {
        const byte GetWAP = 0x0C, Reset = 0x05, PutScrap = 0x0C;
        Apple2gsMachine machine = Start();
        uint area = Get(machine, Locator, GetWAP, 2, 0, Scrap).Long;
        (area >> 16).Should().Be(0xE1);

        Get(machine, Scrap, Reset, 0);
        Get(machine, Locator, GetWAP, 2, 0, Scrap).Long.Should().NotBe(area);
        Call(machine, Scrap, PutScrap, 0, 0, 5, 0, 0, Source).Error.Should().Be(0x0204);
    }

    /// <summary>
    ///  With no fonts in the folder, the Font Manager has the ROM's font alone, and a program can add a family.
    /// </summary>
    [TestMethod]
    public void FontsStartWithTheRoms()
    {
        const byte CountFamilies = 0x09, FindFamily = 0x0A, GetFamNum = 0x0C, AddFamily = 0x0D, InstallFont = 0x0E;
        const byte GetCurFID = 0x1A;
        const ushort Shaston = 0xFFFE, NoFamily = 0xFFFF, New = 77;
        Apple2gsMachine machine = Start();
        Get(machine, Fonts, Status, 1).Word.Should().NotBe(0);
        Get(machine, Fonts, CountFamilies, 1, 0).Word.Should().Be(1);
        Get(machine, Fonts, FindFamily, 1, 0, 1, 0, Target).Word.Should().Be(Shaston);
        Apple2gsToolCall.Bytes(machine, Target, 8).Should().Equal("\x07Shaston"u8.ToArray());

        Poke(machine, Source, [5, .. "Added"u8]);
        Get(machine, Fonts, GetFamNum, 1, 0, Source).Word.Should().Be(NoFamily);
        Get(machine, Fonts, AddFamily, 0, New, 0, Source);
        Get(machine, Fonts, GetFamNum, 1, 0, Source).Word.Should().Be(New);
        Get(machine, Fonts, CountFamilies, 1, 0).Word.Should().Be(2);

        // It makes the size that there is no font of, 16 points, from the ROM's font of 8.
        Get(machine, Fonts, InstallFont, 0, 0x1000, Shaston, 0);
        Get(machine, Fonts, GetCurFID, 2).Long.Should().Be(0x1000_FFFE);
    }

    /// <summary>
    ///  <c>LEInsert</c> stops at the most characters that the line takes. Drawing text in the middle moves the
    ///  sides of the rectangle in the edit record, and the ones that the program gave are lost. The block for the text has
    ///  a size that nobody asked for.
    /// </summary>
    [TestMethod]
    public void LineEditKeepsToTheLine()
    {
        const byte New = 0x09, SetText = 0x0B, SetSelect = 0x0E, Delete = 0x15, Insert = 0x16, Update = 0x17;
        const byte SetJust = 0x21, GetTextLen = 0x23, GetHandleSize = 0x18;
        const int DestinationRectangle = 8;
        Apple2gsMachine machine = Start();
        short[] sides = [10, 10, 30, 200];
        Sides(machine, sides);
        uint handle = Get(machine, LineEdit, New, 2, 0, Rectangle, 0, Rectangle, 20).Long;
        ushort low = (ushort)handle, high = (ushort)(handle >> 16);

        Poke(machine, Source, "sixteen letters!"u8);
        Get(machine, LineEdit, SetText, 0, 0, Source, 16, high, low);
        Length().Should().Be(16);
        Get(machine, LineEdit, SetSelect, 0, 2, 4, high, low);
        Get(machine, LineEdit, Delete, 0, high, low);
        Length().Should().Be(14);
        Get(machine, LineEdit, Insert, 0, 0, Source, 16, high, low);
        Length().Should().Be(20);

        uint record = BinaryPrimitives.ReadUInt32LittleEndian(Apple2gsToolCall.Bytes(machine, handle, 4));

        // A bug of Apple's: the block for the text has another size than the 20 bytes of the limit.
        uint text = BinaryPrimitives.ReadUInt32LittleEndian(Apple2gsToolCall.Bytes(machine, record, 4));
        Get(machine, Memory, GetHandleSize, 2, (ushort)(text >> 16), (ushort)text).Long.Should().BeGreaterThan(0x100);

        Left().Should().Be(10);
        Get(machine, LineEdit, SetJust, 0, 1, high, low);
        Get(machine, LineEdit, Update, 0, high, low);
        Left().Should().NotBe(10);
        short middle = Left();
        Get(machine, LineEdit, SetJust, 0, 0, high, low);
        Get(machine, LineEdit, Update, 0, high, low);
        Left().Should().Be(middle);

        ushort Length() => Get(machine, LineEdit, GetTextLen, 1, high, low).Word;

        short Left() => BinaryPrimitives.ReadInt16LittleEndian(
            Apple2gsToolCall.Bytes(machine, record + DestinationRectangle + 2, 2));
    }

    /// <summary>
    ///  <c>DialogSelect</c> gives a line to edit its keys, but loses an arrow with Apple, for the start or the end of the
    ///  line: it reads the kind of the event where it means the key.
    /// </summary>
    [TestMethod]
    public void DialogSelectLosesArrowsWithApple()
    {
        const byte NewModelessDialog = 0x0B, NewDItem = 0x0D, DialogSelect = 0x11, GetIText = 0x1F, SelectIText = 0x21;
        const ushort EditLine = 17, Item = 5, KeyDown = 3, Left = 8, Apple = 0x0100;
        Apple2gsMachine machine = Start();
        Sides(machine, [20, 20, 120, 400]);
        uint dialog = Get(machine, Dialogs, NewModelessDialog, 2, 0, Rectangle, 0, Source, 0xFFFF, 0xFFFF, 0x0020, 0, 0, 0, 0).Long;
        ushort low = (ushort)dialog, high = (ushort)(dialog >> 16);
        Sides(machine, [10, 10, 30, 200]);
        Poke(machine, Source, [2, (byte)'a', (byte)'b']);
        Get(machine, Dialogs, NewDItem, 0, high, low, Item, 0, Rectangle, EditLine, 0, Source, 20, 0, 0, 0);
        Get(machine, Dialogs, SelectIText, 0, high, low, Item, 2, 2);

        Key(Left, 0).Should().Be(1);
        Key('1', 0).Should().Be(1);
        Text().Should().Equal([3, .. "a1b"u8]);
        Key(Left, Apple).Should().Be(0);
        Key('2', 0).Should().Be(1);
        Text().Should().Equal([4, .. "a12b"u8]);

        ushort Key(ushort key, ushort modifiers)
        {
            Poke(machine, Record, [(byte)KeyDown, 0, (byte)key, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, (byte)modifiers, (byte)(modifiers >> 8)]);
            return Get(machine, Dialogs, DialogSelect, 1, 0, Record, 0, Target, 0, Target + 4).Word;
        }

        byte[] Text()
        {
            Get(machine, Dialogs, GetIText, 0, high, low, Item, 0, Target);
            return Apple2gsToolCall.Bytes(machine, Target, 1 + machine.Bus.Peek(Target));
        }
    }

    /// <summary>
    ///  <c>SortList</c> needs no control: it sorts the members of a program's list record, with their flags.
    /// </summary>
    [TestMethod]
    public void ListIsSorted()
    {
        const byte SortList = 0x0A;
        const ushort Members = 0x3200;
        Apple2gsMachine machine = Start();
        Poke(machine, Source, "pear\0apple\0fig\0"u8);
        Poke(machine, Members, [0, 0x30, 0, 0, 0, 5, 0x30, 0, 0, 0, 11, 0x30, 0, 0, 0x80]);

        // Three members of 5 bytes, whose strings a zero ends.
        byte[] record = new byte[0x28];
        record[0x08] = 3;
        record[0x0C] = 1;
        record[0x1A] = 5;
        BinaryPrimitives.WriteUInt16LittleEndian(record.AsSpan(0x1C), Members);
        Poke(machine, Record, record);
        Get(machine, Lists, SortList, 0, 0, 0, 0, Record);
        Apple2gsToolCall.Bytes(machine, Members, 15).Should().Equal(5, 0x30, 0, 0, 0, 11, 0x30, 0, 0, 0x80, 0, 0x30, 0, 0, 0);
    }

    /// <summary>
    ///  <c>CompileText</c> puts the program's strings and the standard ones in a text, and a character that is not a
    ///  digit ends up in the text without the one before it.
    /// </summary>
    [TestMethod]
    public void TextIsCompiled()
    {
        const byte CompileText = 0x60;
        const ushort Pointers = 0x3200, Name = 0x3220;
        Apple2gsMachine machine = Start();
        Poke(machine, Name, [4, .. "File"u8]);
        Poke(machine, Pointers, [Name & 0xFF, Name >> 8, 0, 0]);
        ReadOnlySpan<byte> text = "#0 *0, *x"u8;
        Poke(machine, Source, text);
        uint copy = Get(machine, Windows, CompileText, 2, 1, 0, Pointers, 0, Source, (ushort)text.Length).Long;
        Block(machine, copy).Should().Equal("OK File, x"u8.ToArray());
    }

    /// <summary>
    ///  A window's content is found by its place, <c>SizeWindow</c> does nothing for a line and a column more than the
    ///  window has, and <c>MoveControl</c> unlocks the record of a control that the program has locked.
    /// </summary>
    [TestMethod]
    public void WindowHasItsControl()
    {
        const byte NewWindow = 0x09, CloseWindow = 0x0B, FrontWindow = 0x15, FindWindow = 0x17, SizeWindow = 0x1C, GetWRefCon = 0x29;
        const byte NewControl = 0x09, MoveControl = 0x16, FindControl = 0x13, HLock = 0x20;
        const ushort TitleAndVisible = 0x8020, InContent = 19, Button = 2, Handles = 4, PortBottom = 0x14;
        Apple2gsMachine machine = Start();
        byte[] parameters = new byte[0x4E];
        parameters[0] = (byte)parameters.Length;
        BinaryPrimitives.WriteUInt16LittleEndian(parameters.AsSpan(0x02), TitleAndVisible);
        BinaryPrimitives.WriteUInt32LittleEndian(parameters.AsSpan(0x08), 0x1234_5678);
        parameters[0x3E] = 60;
        parameters[0x40] = 40;
        parameters[0x42] = 160;
        BinaryPrimitives.WriteUInt16LittleEndian(parameters.AsSpan(0x44), 400);
        parameters.AsSpan(0x46, 4).Fill(0xFF);
        BinaryPrimitives.WriteUInt16LittleEndian(parameters.AsSpan(0x04), Source);
        Poke(machine, Source, [5, .. "Title"u8]);
        Poke(machine, Record, parameters);
        uint window = Get(machine, Windows, NewWindow, 2, 0, Record).Long;
        ushort low = (ushort)window, high = (ushort)(window >> 16);
        Get(machine, Windows, FrontWindow, 2).Long.Should().Be(window);
        Get(machine, Windows, GetWRefCon, 2, high, low).Long.Should().Be(0x1234_5678);
        Get(machine, Windows, FindWindow, 1, 0, Target, 100, 100).Word.Should().Be(InContent);
        Long(machine, Target).Should().Be(window);

        // A button without a title, whose definition procedure is the ROM's number 0.
        Sides(machine, [10, 10, 24, 80]);
        uint control = Get(machine, Controls, NewControl, 2, high, low, 0, Rectangle, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0).Long;
        ushort controlLow = (ushort)control, controlHigh = (ushort)(control >> 16);
        Get(machine, Memory, HLock, 0, controlHigh, controlLow);
        IsLocked().Should().BeTrue();
        Get(machine, Controls, MoveControl, 0, 20, 30, controlHigh, controlLow);
        IsLocked().Should().BeFalse();
        Get(machine, Controls, FindControl, 1, 0, Target, 40 + 25, 60 + 35, high, low).Word.Should().Be(Button);
        Long(machine, Target).Should().Be(control);

        // The size with a line and a column more is taken for the one that the window has.
        PortSize().Should().Equal(100, 0, 104, 1);
        Get(machine, Windows, SizeWindow, 0, 361, 101, high, low);
        PortSize().Should().Equal(100, 0, 104, 1);
        Get(machine, Windows, SizeWindow, 0, 362, 101, high, low);
        PortSize().Should().Equal(101, 0, 106, 1);

        Get(machine, Windows, CloseWindow, 0, high, low);
        Get(machine, Windows, FrontWindow, 2).Long.Should().Be(0);

        byte[] PortSize() => Apple2gsToolCall.Bytes(machine, window + PortBottom, 4);

        bool IsLocked() => (Apple2gsToolCall.Bytes(machine, control + Handles, 2)[1] & 0x80) != 0;
    }

    /// <summary>
    ///  <c>CtlStartUp</c> does not come back when the Control Manager has started.
    /// </summary>
    [TestMethod]
    public void SecondControlStartIsLost() =>
        Apple2gsToolCall.Try(Start(), Controls, StartUp, 0, Owner, Pages + 0x400).Should().BeNull();

    /// <summary>
    ///  <c>NewMenu</c> reads the items from a text, <c>MenuKey</c> finds one by its key, <c>DeleteMItem</c> gives back
    ///  10 bytes of an item's 12, and call $440F, which the guide does not have, gives a menu's title.
    /// </summary>
    [TestMethod]
    public void MenuIsMadeFromText()
    {
        const byte MenuKey = 0x09, InsertMenu = 0x0D, DeleteMItem = 0x10, FixMenuBar = 0x13, CountMItems = 0x14;
        const byte GetMItem = 0x25, GetMItemFlag = 0x27, NewMenu = 0x2D, GetMItemStyle = 0x36, TitleOfMenu = 0x44;
        const byte GetHandleSize = 0x18;
        const ushort Open = 300, Gone = 301, Disabled = 0x80, Bold = 1, NotFound = 0x0F02;
        const int TaskData = 0x10;
        Apple2gsMachine machine = Start();
        Poke(machine, Source, ">>Test\\N5\r--Open\\N300*Oo\r--Gone\\N301DB\r."u8);
        uint menu = Get(machine, Menus, NewMenu, 2, 0, Source).Long;
        ushort low = (ushort)menu, high = (ushort)(menu >> 16);
        Get(machine, Menus, InsertMenu, 0, high, low, 0);
        Get(machine, Menus, FixMenuBar, 1).Word.Should().Be(13);
        Get(machine, Menus, CountMItems, 1, 5).Word.Should().Be(2);
        (Get(machine, Menus, GetMItemFlag, 1, Open).Word & Disabled).Should().Be(0);
        (Get(machine, Menus, GetMItemFlag, 1, Gone).Word & Disabled).Should().Be(Disabled);
        Get(machine, Menus, GetMItemStyle, 1, Gone).Word.Should().Be(Bold);
        String(Get(machine, Menus, GetMItem, 2, Open).Long).Should().Equal([4, .. "Open"u8]);
        String(Get(machine, Menus, TitleOfMenu, 2, high, low).Long).Should().Equal([4, .. "Test"u8]);

        Key('o').Should().Be(0x0005_0000 + Open);
        Key('q').Should().Be(0);

        Size().Should().Be(0x1A + 2 * 12);
        Get(machine, Menus, DeleteMItem, 0, Gone);
        Get(machine, Menus, CountMItems, 1, 5).Word.Should().Be(1);
        Size().Should().Be(0x1A + 2 * 12 - 10);
        Call(machine, Menus, GetMItem, 2, Gone).Error.Should().Be(NotFound);

        uint Size() => Get(machine, Memory, GetHandleSize, 2, high, low).Long;

        byte[] String(uint address) => Apple2gsToolCall.Bytes(machine, address, 1 + machine.Bus.Peek(address));

        uint Key(char key)
        {
            const byte KeyDown = 3, Apple = 1;
            Poke(machine, Record, [KeyDown, 0, (byte)key, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, Apple, 0xEE, 0xEE, 0xEE, 0xEE]);
            Get(machine, Menus, MenuKey, 0, 0, Record, 0, 0);
            return Long(machine, Record + TaskData);
        }
    }

    // A machine without a disk, after its power-up, with the tool sets started as a program starts them. A reset, as
    // for BASIC, would take the Scrap Manager's work area away.
    private static Apple2gsMachine Start()
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(Apple2gsRomVersion.Rom03);
        machine.RunUntil("Check startup device!");
        AnswerSystemCalls(machine);
        Get(machine, QuickDraw, StartUp, 0, Pages, 0x80, 0, Owner);
        Get(machine, Events, StartUp, 0, Pages + 0x300, 20, 0, 640, 0, 200, Owner);
        Get(machine, Windows, StartUp, 0, Owner);
        Get(machine, Controls, StartUp, 0, Owner, Pages + 0x400);
        Get(machine, Menus, StartUp, 0, Owner, Pages + 0x500);
        Get(machine, LineEdit, StartUp, 0, Owner, Pages + 0x600);
        Get(machine, Dialogs, StartUp, 0, Owner);
        Get(machine, Scrap, StartUp, 0);
        Get(machine, Lists, StartUp, 0);
        Get(machine, Fonts, StartUp, 0, Owner, Pages + 0x700);
        return machine;
    }

    // Stands in for GS/OS. A call with its number and parameters after it has an error. One with them on the stack, as
    // the Font Manager makes, has none, but GetDirEntry ($1C) finds no entry: an empty folder.
    private static void AnswerSystemCalls(Apple2gsMachine machine)
    {
        const ushort Stacked = Answers + 0x20;
        Poke(machine, 0xE1_00A8, [0x5C, Answers & 0xFF, Answers >> 8, 0x00]);
        Poke(machine, 0xE1_00B0, [0x5C, Stacked & 0xFF, Stacked >> 8, 0x00]);
        Poke(machine, Answers, [0xA3, 0x01, 0x18, 0x69, 0x06, 0x00, 0x83, 0x01, 0xA9, 0x46, 0x00, 0x38, 0x6B]);

        // Moves the return address over the 6 bytes of the number and the pointer.
        Poke(machine, Stacked, [0xA3, 0x04, 0xAA, 0xA3, 0x01, 0x83, 0x07, 0xA3, 0x02, 0x83, 0x08, 0x68, 0x68, 0x68]);
        Poke(machine, Stacked + 14, [0xE0, 0x1C, 0x00, 0xF0, 0x05, 0xA9, 0x00, 0x00, 0x18, 0x6B, 0xA9, 0x61, 0x00, 0x38, 0x6B]);
    }

    // Reads a long word.
    private static uint Long(Apple2gsMachine machine, uint address) =>
        BinaryPrimitives.ReadUInt32LittleEndian(Apple2gsToolCall.Bytes(machine, address, 4));

    // Reads the block of a handle.
    private static byte[] Block(Apple2gsMachine machine, uint handle)
    {
        const byte GetHandleSize = 0x18;
        int size = (int)Get(machine, Memory, GetHandleSize, 2, (ushort)(handle >> 16), (ushort)handle).Long;
        return Apple2gsToolCall.Bytes(machine, Long(machine, handle), size);
    }

    // Stores a rectangle: the top, the left, the bottom and the right.
    private static void Sides(Apple2gsMachine machine, ReadOnlySpan<short> sides)
    {
        byte[] bytes = new byte[8];
        for (int i = 0; i < sides.Length; i++)
        {
            BinaryPrimitives.WriteInt16LittleEndian(bytes.AsSpan(i * 2), sides[i]);
        }

        Poke(machine, Rectangle, bytes);
    }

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
