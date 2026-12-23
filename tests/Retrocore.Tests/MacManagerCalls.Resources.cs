// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Tests;

internal sealed partial class MacManagerCalls
{
    private const int ProgramWindow = 128;

    /// <summary>
    ///  Calls the Resource Manager: makes a file with the resources that the other calls use, changes it, and opens it
    ///  again.
    /// </summary>
    public void UseResources()
    {
        uint file = _calls.Text("Managers");
        Call("CreateResFile", file);
        NoError();
        Call("CreateResFile", file);
        Word("ResError").Should().Be(-48, "it is there already");
        int number = Word("OpenResFile", file);
        number.Should().BeGreaterThan(0);
        Word("CurResFile").Should().Be((short)number);
        AddTemplates();
        uint name = _calls.Text("Greeting");
        uint one = Add("TEXT", 200, name, "Hello"u8);
        uint two = Add("TEXT", 201, _calls.Text("Farewell"), "Goodbye"u8);
        uint three = Add("TEXT", 202, 0, new byte[7000]);
        if (_hasLargeRom) { UseOneFile(); }
        Word("CountResources", Type("TEXT")).Should().BeGreaterThanOrEqualTo(3);
        Word("CountTypes").Should().BeGreaterThan(10);
        uint type = _calls.Words(0, 0);
        for (int index = 1; index < 20; index++) { Call("GetIndType", type, index); }
        Word("UniqueID", Type("TEXT")).Should().BeGreaterThanOrEqualTo(0);
        for (int index = 1; index < 5; index++) { Long("GetIndResource", Type("STR "), index); }
        Long(Newer("Get1Resource"), Type("TEXT"), 200).Should().Be(one);
        Long("GetResource", Type("TEXT"), 201).Should().Be(two);
        Long("GetResource", Type("NONE"), 201).Should().Be(0);
        Long(Newer("Get1NamedResource"), Type("TEXT"), name).Should().Be(one);
        Long("GetNamedResource", Type("TEXT"), _calls.Text("greeting")).Should().Be(one);
        Long("GetNamedResource", Type("TEXT"), _calls.Text("Nobody")).Should().Be(0);
        Word("HomeResFile", one).Should().Be((short)number);
        Long("SizeRsrc", three).Should().Be(7000);
        if (_hasLargeRom)
        {
            Long("MaxSizeRsrc", three).Should().Be(7000);
            Long("RsrcMapEntry", one).Should().BeGreaterThan(0);
        }

        // What the file has of a resource.
        uint ownNumber = _calls.Words(0), ownType = _calls.Words(0, 0), ownName = _calls.Bytes(new byte[256]);
        Call("GetResInfo", two, ownNumber, ownType, ownName);
        _calls.At(ownNumber).Should().Be(201);
        _calls.LongAt(ownType).Should().Be(Type("TEXT"));
        Encoding.ASCII.GetString(_calls.BytesAt(ownName + 1, 8)).Should().Be("Farewell");
        Call("SetResInfo", two, 210, _calls.Text("A longer farewell"));
        NoError();
        Call("SetResInfo", two, 211, 0u);
        Long(Newer("Get1NamedResource"), Type("TEXT"), _calls.Text("A longer farewell")).Should().Be(two);
        Call("SetResAttrs", one, 0x20);
        (Word("GetResAttrs", one) & 0x20).Should().Be(0x20);
        Call("WriteResource", one);
        NoError();
        Call("UpdateResFile", number);
        NoError();

        // Changes that make resources longer and shorter, and one that goes: the file is written anew.
        System("SetHandleSize", one, 600).D0.Should().Be(0);
        Call("ChangedResource", one);
        NoError();
        Call("WriteResource", one);
        System("SetHandleSize", three, 3000).D0.Should().Be(0);
        Call("ChangedResource", three);
        Call("RmveResource", two);
        NoError();
        System("DisposHandle", two);

        // The attributes are to write it anew, and that it changed, which the call would clear.
        Call("SetResFileAttrs", number, 0x60);
        (Word("GetResFileAttrs", number) & 0x40).Should().Be(0x40);
        Call("UpdateResFile", number);
        NoError();
        if (_hasLargeRom) { Word("Count1Resources", Type("TEXT")).Should().Be(2); }

        // Opened again: read from the file, let go and taken out of the map.
        Call("CloseResFile", number);
        NoError();
        Call("SetResLoad", False);
        number = Word("OpenResFile", file);
        NoError();

        // The 64K ROM's OpenResFile leaves loading on.
        Call("SetResLoad", False);
        uint again = Long(Newer("Get1Resource"), Type("TEXT"), 200);
        again.Should().NotBe(0);
        _calls.LongAt(again).Should().Be(0, "it isn't loaded");
        if (_hasLargeRom) { Long("MaxSizeRsrc", again).Should().BeGreaterThanOrEqualTo(600); }
        Long("SizeRsrc", again).Should().Be(600);
        Call("SetResLoad", True);
        Call("LoadResource", again);
        Contents(again)[..5].Should().Be("Hello");
        Call("ReleaseResource", again);
        NoError();
        again = Long(Newer("Get1Resource"), Type("TEXT"), 202);
        System("GetHandleSize", again).D0.Should().Be(3000);
        Call("DetachResource", again);
        NoError();
        System("DisposHandle", again);
        Call("UseResFile", 0);
        Word("CurResFile").Should().NotBe((short)number);
        Call("UseResFile", number);
        Call("UseResFile", 99);
        Word("ResError").Should().Be(-193);
        Call("SetResPurge", True);
        again = Long(Newer("Get1Resource"), Type("TEXT"), 200);
        System("EmptyHandle", again);
        Call("SetResPurge", False);
        Call("LoadResource", again);
        Call("ReleaseResource", again);
        Call("RmveResource", 0x1000u);
        Word("ResError").Should().Be(-196);
        Word("OpenResFile", _calls.Text("Nothing here")).Should().Be(-1);
        UseSegment();
        if (_hasLargeRom)
        {
            UseLargeRom(file, number);
        }
        else
        {
            UseReferences();
        }
    }

    // A segment of a program with one routine, called through its entry in the jump table, which loads it, and unloaded.
    private void UseSegment()
    {
        const int Number = 99, Push = 0x3F3C, Jump = 0x4EF9;
        const uint JumpTable = 0x934;
        Add("CODE", Number, 0, Bytes(0, 1, 0x7E07, 0x4E75));
        uint entry = machine.Processor.Registers.A5 + (ushort)_calls.At(JumpTable);
        Bytes(0, Push, Number, Trap("LoadSeg")).CopyTo(machine.Bus.Ram[(int)entry..]);
        uint code = entry + 2;
        _calls.Code(0x4EB9, (int)(code >> 16), (int)code);
        machine.Processor.Registers.D7.Should().Be(7, "the routine ran: MOVEQ #7,D7");
        _calls.At(code).Should().Be(Jump);
        Call("UnloadSeg", code);
        _calls.BytesAt(entry, 8).Should().Equal(Bytes(0, Push, Number, Trap("LoadSeg")));
    }

    // References in a file to the System file's resources, which only the 64K ROM knows: AddReference and RmveReference.
    private void UseReferences()
    {
        const int AddReference = 0xA9AC, RemoveReference = 0xA9AE;
        uint cursor = Long("GetResource", Type("CURS"), 1);
        cursor.Should().NotBe(0);
        Long("GetResource", Type("CURS"), 300).Should().Be(0);
        _calls.Call(AddReference, cursor, 300, _calls.Text("Another name"));
        NoError();
        Long("GetResource", Type("CURS"), 300).Should().Be(cursor);
        Long("GetNamedResource", Type("CURS"), _calls.Text("Another name")).Should().Be(cursor);
        _calls.Call(AddReference, cursor, 301, _calls.Text("Another name"));
        Word("ResError").Should().Be(-195, "the file has one already");
        _calls.Call(RemoveReference, cursor);
        NoError();
        Long("GetResource", Type("CURS"), 300).Should().Be(0);
        _calls.Call(RemoveReference, cursor);
        Word("ResError").Should().Be(-197);
    }

    // The routines that look only in the current file.
    private void UseOneFile()
    {
        uint type = _calls.Words(0, 0);
        Word("Count1Resources", Type("TEXT")).Should().Be(3);
        Word("Count1Types").Should().BeGreaterThan(5);
        Call("Get1IxType", type, 1);
        _calls.LongAt(type).Should().NotBe(0);
        Call("Get1IxType", type, 99);
        _calls.LongAt(type).Should().Be(0);
        Word("Unique1ID", Type("TEXT")).Should().BeGreaterThanOrEqualTo(0);
        Long("Get1IxResource", Type("TEXT"), 1).Should().NotBe(0);
        Long("Get1IxResource", Type("TEXT"), 9).Should().Be(0);
    }

    // The 128K ROM's: opening a file with a permission, and the resources that the ROM has.
    private void UseLargeRom(uint file, int number)
    {
        int read = Word("OpenRFPerm", file, 0, 0x100);
        read.Should().BeGreaterThan(0).And.NotBe(number, "it is opened again, to read from");
        Call("CloseResFile", read);
        Word("OpenRFPerm", file, 0, 0x300).Should().Be((short)number, "it is open already");

        // What the ROM has.
        const uint RomMapInsert = 0xB9E;
        _calls.SetLong(RomMapInsert, 0xFFFF_0000 | (_calls.LongAt(RomMapInsert) & 0xFFFF));
        Word("CountTypes");
        _calls.SetLong(RomMapInsert, 0xFFFF_0000 | (_calls.LongAt(RomMapInsert) & 0xFFFF));
        uint package = Long("GetResource", Type("PACK"), 4);
        (_calls.LongAt(package) & 0xFF_FFFF).Should().BeGreaterThan(0x40_0000);
        _calls.SetLong(RomMapInsert, 0xFFFF_0000 | (_calls.LongAt(RomMapInsert) & 0xFFFF));
        Long("RGetResource", Type("PACK"), 4);
    }

    // The routine that looks only in the current file, or for the 64K ROM the one that looks in all.
    private string Newer(string trap) => _hasLargeRom ? trap : trap.Replace("1", "", StringComparison.Ordinal);

    // The templates of windows, menus and dialogs.
    private void AddTemplates()
    {
        byte[] box = Bytes(60, 60, 160, 300);
        Add("WIND", ProgramWindow, 0, [.. box, .. Bytes(0, 0x100, 0x100, 0, 7), .. Name("Window")]);
        Add("CNTL", 128, 0, [.. Bytes(10, 10, 30, 90, 0, 0x100, 1, 0, 0, 0, 9), .. Name("Button")]);
        byte[] items = [.. Name("Open"), 0, (byte)'O', 0, 0, .. Name("Quit"), 0, (byte)'Q', 0, 0, 0];
        Add("MENU", 128, 0, [.. Bytes(128, 0, 0, 0, 0, 0xFFFF, 0xFFFF), .. Name("File"), .. items]);
        Add("MBAR", 128, 0, Bytes(1, 128));
        Add("DLOG", 128, 0, [.. box, .. Bytes(1, 0x100, 0, 0, 0, 128), .. Name("")]);
        Add("ALRT", 128, 0, [.. box, .. Bytes(128, 0x5DB4)]);
        byte[] dialog =
        [
            .. Bytes(6),
            .. Item(4, (10, 10, 30, 80), Name("OK")),
            .. Item(5, (40, 10, 56, 100), Name("Check")),
            .. Item(6, (60, 10, 76, 100), Name("Radio")),
            .. Item(8 | 0x80, (10, 100, 40, 230), Name("Text ^0 and ^1")),
            .. Item(16, (50, 110, 66, 230), Name("Edit")),
            .. Item(16, (74, 110, 90, 230), Name("More")),
            .. Item(32 | 0x80, (60, 90, 92, 106), [2, .. Bytes(128)])
        ];

        Add("DITL", 128, 0, dialog);
        Add("ICON", 257, 0, [.. Enumerable.Repeat((byte)0x5A, 128)]);
        Add("ICON", 128, 0, [.. Enumerable.Repeat((byte)0xA5, 128)]);
        Add("PAT ", 128, 0, [1, 2, 4, 8, 16, 32, 64, 128]);
        Add("CURS", 128, 0, new byte[68]);
        Add("STR ", 128, 0, Name("A string"));
        Add("PICT", 128, 0, [.. Bytes(10, 0, 0, 20, 20), 0x11, 0x01, 0xFF, 0]);
    }

    // An item of a dialog, whose data takes an even number of bytes.
    private static byte[] Item(int kind, (int Top, int Left, int Bottom, int Right) box, byte[] data) =>
    [
        0, 0, 0, 0, .. Bytes(box.Top, box.Left, box.Bottom, box.Right), (byte)kind, .. data,
        .. new byte[(data.Length + 1) % 2]
    ];

    private uint Add(string type, int number, uint name, ReadOnlySpan<byte> data)
    {
        uint handle = System("PtrToHand", _calls.Bytes(data), (uint)data.Length).A0;
        Call("AddResource", handle, Type(type), number, name == 0 ? _calls.Text("") : name);
        NoError();
        return handle;
    }

    private void NoError() => Word("ResError").Should().Be(0);

    private static uint Type(string name) => BinaryPrimitives.ReadUInt32BigEndian(Encoding.ASCII.GetBytes(name));

    private static byte[] Name(string text) => [(byte)text.Length, .. Encoding.ASCII.GetBytes(text)];

    private static byte[] Bytes(params int[] words) => [.. words.SelectMany(word => (byte[])[(byte)(word >> 8), (byte)word])];
}
