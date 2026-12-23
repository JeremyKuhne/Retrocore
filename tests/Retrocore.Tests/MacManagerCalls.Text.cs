// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

internal sealed partial class MacManagerCalls
{
    /// <summary>
    ///  Calls TextEdit.
    /// </summary>
    public void UseText()
    {
        uint window = Window((60, 60, 260, 360), kind: 0);
        Call("SetPort", window);
        uint view = _calls.Words(10, 10, 70, 160);
        uint text = Long("TENew", view, view);
        const string Words = "The quick brown fox jumps over the lazy dog.\rA second line of text, that is longer than the view.";
        uint words = _calls.Text(Words) + 1;
        Call("TESetText", words, (uint)Words.Length, text);
        Contents(Long("TEGetText", text)).Should().Be(Words);
        Call("TECalText", text);
        Call("TEActivate", text);
        Call("TEUpdate", view, text);
        Ticks(40);
        Call("TEIdle", text);
        Ticks(40);
        Call("TEIdle", text);

        // The selection, and what is done with it: START and END of the record, words at 32 and 34.
        Call("TESetSelect", 4u, 10u, text);
        Selection(text).Should().Be((4, 10));
        Call("TECopy", text);
        Call("TEDelete", text);
        Contents(Long("TEGetText", text)).Should().StartWith("The brown");
        Call("TEPaste", text);
        Contents(Long("TEGetText", text)).Should().Be(Words);
        Call("TESetSelect", 0u, 4u, text);
        Call("TECut", text);
        Call("TESetSelect", 5u, 5u, text);
        Call("TEPaste", text);
        Contents(Long("TEGetText", text)).Should().StartWith("quickThe  brown");
        Call("TEInsert", words, 4u, text);
        foreach (int key in (int[])['a', 8, 8, 13, 'b', 0x1C, 0x1D, 0x1E, 0x1F, 'c']) { Call("TEKey", key, text); }
        Call("TESetSelect", 3u, 9u, text);
        foreach (int key in (int[])[0x1C, 'x', 8]) { Call("TEKey", key, text); }
        Call("TEDeactivate", text);
        Call("TESetSelect", 2u, 5u, text);
        Call("TEActivate", text);

        // The lines, in the middle, on the right and on the left.
        foreach (int side in (int[])[1, -1, 0])
        {
            Call("TESetJust", side, text);
            Call("TECalText", text);
            Call("TEUpdate", view, text);
            Call("TextBox", words, (uint)Words.Length, view, side);
            Call("TextBox", words, 9u, view, side);
        }

        // The mouse selects letters, then a word, extends it, and scrolls the text from outside the view.
        Call("TESetText", words, (uint)Words.Length, text);
        Press(76, 72);
        Drag(76, 130);
        Call("TEClick", Point(16, 12), False, text);
        Selection(text).Start.Should().Be(0);
        Selection(text).End.Should().BeGreaterThan(5);
        for (int click = 0; click < 2; click++)
        {
            Press(76, 105);
            checker.After(2, Release);
            Call("TEClick", Point(16, 45), False, text);
        }

        Selection(text).Should().Be((4, 9), "a double click takes the word");
        Press(76, 180);
        checker.After(2, Release);
        Call("TEClick", Point(16, 120), True, text);
        Selection(text).End.Should().BeGreaterThan(9);
        if (_hasLargeRom) { Call("TEAutoView", True, text); }
        Press(76, 105);
        checker.After(8, () => MoveTo(200, 105));
        checker.After(30, () => MoveTo(40, 105));
        checker.After(60, Release);
        Call("TEClick", Point(16, 45), False, text);
        Call("TESetSelect", 90u, 90u, text);
        if (_hasLargeRom)
        {
            Call("TESelView", text);
            Call("TEAutoView", False, text);
        }

        if (_hasLargeRom)
        {
            UsePinnedScroll(text);
        }
        else
        {
            Call("TEScroll", -5, -12, text);
            Call("TEScroll", 5, 12, text);
        }

        Call("TEDispose", text);
        Call("DisposWindow", window);
    }

    private void UsePinnedScroll(uint text)
    {
        // Up, by more than there is: the ROM adds what is too much and doesn't take it off.
        uint record = _calls.LongAt(text) & 0xFF_FFFF;
        Call("TEScroll", 0, 10 - _calls.At(record), text);
        record = _calls.LongAt(text) & 0xFF_FFFF;
        _calls.At(record).Should().Be(10);
        int under = _calls.At(record + 24) * _calls.At(record + 94) + 10 - 70;
        under.Should().BeGreaterThan(0);
        Call("TEPinScroll", 0, -1000, text);
        record = _calls.LongAt(text) & 0xFF_FFFF;
        _calls.At(record).Should().Be((short)(10 - 1000 + (under - 1000)));
        Call("TEPinScroll", 0, 30_000, text);
        Call("TEPinScroll", 20, 5, text);
        Call("TEPinScroll", -20, 5, text);
    }

    /// <summary>
    ///  Calls the Dialog Manager.
    /// </summary>
    public void UseDialogs()
    {
        Call("CouldDialog", 128);
        Call("CouldAlert", 128);
        Call("ParamText", _calls.Text("zero"), _calls.Text("one"), 0u, 0u);
        uint dialog = Long("GetNewDialog", 128, 0u, InFront);
        dialog.Should().NotBe(0);
        uint kind = _calls.Words(0), handle = _calls.Words(0, 0), box = _calls.Words(0, 0, 0, 0);
        Call("GetDItem", dialog, 1, kind, handle, box);
        _calls.At(kind).Should().Be(4);
        _calls.At(box).Should().Be(10);
        Call("GetDItem", dialog, 99, kind, handle, box);
        Call("GetDItem", dialog, 7, kind, handle, box);

        // The last item becomes one that the program draws: MOVEA.L (A7)+,A0; ADDQ.L #6,A7; JMP (A0).
        Call("SetDItem", dialog, 7, 0, _calls.Words(0x205F, 0x5C8F, 0x4ED0), box);
        Call("DrawDialog", dialog);
        Call("GetDItem", dialog, 5, kind, handle, box);
        uint text = _calls.Bytes(new byte[256]), edit = _calls.LongAt(handle);
        Call("GetIText", edit, text);
        _calls.BytesAt(text, 5).Should().Equal(Name("Edit"));
        Call("SetIText", edit, _calls.Text("New text"));
        Call("GetIText", edit, text);
        _calls.BytesAt(text, 9).Should().Equal(Name("New text"));
        Call("SelIText", dialog, 5, 0, 3);
        Call("SelIText", dialog, 6, 0, 99);
        if (_hasLargeRom) { UseHiddenItems(dialog); }

        // Keys, and the mouse in a text and on the button.
        uint item = _calls.Words(0), which = _calls.Words(0, 0), happened = _calls.Bytes(new byte[16]);
        foreach (uint key in (uint[])['a', 9, 'b', 8])
        {
            Post(3, key);
            Call("ModalDialog", 0u, item);
            _calls.At(item).Should().BeOneOf(5, 6);
        }

        Post(3, 13);
        Call("ModalDialog", 0u, item);
        _calls.At(item).Should().Be(1, "Return is the first button's");
        ClickLater(80, 90);
        Call("ModalDialog", 0u, item);
        _calls.At(item).Should().Be(1);
        ClickLater(108, 90);
        Call("ModalDialog", 0u, item);
        _calls.At(item).Should().Be(2);
        ClickLater(118, 200);
        Call("ModalDialog", 0u, item);
        _calls.At(item).Should().Be(5);

        // A filter of the program's: MOVEA.L (A7)+,A0; MOVEA.L (A7)+,A1; MOVE.W #3,(A1); ADDQ.L #8,A7;
        // MOVE.W #$100,(A7); JMP (A0).
        uint filter = _calls.Words(0x205F, 0x225F, 0x32BC, 3, 0x508F, 0x3EBC, 0x100, 0x4ED0);
        Call("ModalDialog", filter, item);
        _calls.At(item).Should().Be(3);
        ClickLater(80, 90);
        Ticks(40);
        for (int count = 0; count < 10; count++)
        {
            Call("SystemTask");
            Is("GetNextEvent", EveryEvent, happened);
            if (Is("IsDialogEvent", happened)) { Is("DialogSelect", happened, which, item); }
        }

        Call("CloseDialog", dialog);
        Call("FreeDialog", 128);
        Call("FreeAlert", 128);
        UseAlerts();
    }

    private void UseHiddenItems(uint dialog)
    {
        Call("HideDItem", dialog, 5);
        Call("ShowDItem", dialog, 5);
        Call("HideDItem", dialog, 6);
        Call("ShowDItem", dialog, 6);
        Call("HideDItem", dialog, 1);
        Call("ShowDItem", dialog, 1);
        Word("FindDItem", dialog, Point(20, 20)).Should().Be(0);
        Word("FindDItem", dialog, Point(1, 1)).Should().Be(-1);
        uint region = Long("NewRgn");
        Call("RectRgn", region, _calls.Words(0, 0, 100, 240));
        Call("UpdtDialog", dialog, region);
        Call("DisposRgn", region);
    }

    private void UseAlerts()
    {
        uint items = Long("GetResource", Type("DITL"), 128), bounds = _calls.Words(60, 60, 160, 300);
        items = System("HandToHand", items).A0;
        uint made = Long("NewDialog", 0u, bounds, _calls.Text("Dialog"), True, 0, InFront, True, 0u, items);
        Call("DisposDialog", made);

        // Each time an alert comes back it is at its next stage, with other sounds.
        foreach (string trap in (string[])["Alert", "StopAlert", "NoteAlert", "CautionAlert", "Alert"])
        {
            ClickLater(80, 90);
            Word(trap, 128, 0u).Should().BeOneOf(1, -1);
            Release();
            Ticks(40);
        }

        // MOVE.L (A7)+,(A7) would leave the number: MOVEA.L (A7)+,A0; ADDQ.L #2,A7; JMP (A0).
        Call("ErrorSound", _calls.Words(0x205F, 0x548F, 0x4ED0));
        ClickLater(80, 90);
        Word("Alert", 128, 0u).Should().BeOneOf(1, -1);
        Ticks(40);
        Call("ErrorSound", 0u);
    }

    /// <summary>
    ///  Calls the Scrap Manager and the packages.
    /// </summary>
    public void UseScrap()
    {
        Long("ZeroScrap").Should().Be(0);
        Long("PutScrap", 5u, Type("TEXT"), _calls.Text("Scrap") + 1).Should().Be(0);
        Long("PutScrap", 3u, Type("OTHR"), _calls.Text("abc") + 1).Should().Be(0);
        uint place = _calls.Words(0, 0), handle = System("NewHandle").A0;
        Long("GetScrap", handle, Type("TEXT"), place).Should().Be(5);
        Contents(handle).Should().Be("Scrap");
        Long("GetScrap", 0u, Type("OTHR"), place).Should().Be(3);
        Long("GetScrap", 0u, Type("NONE"), place).Should().Be(Error(-102));
        Long("UnlodeScrap").Should().Be(0);
        Long("UnlodeScrap").Should().Be(0);
        Long("GetScrap", handle, Type("OTHR"), place).Should().Be(3);
        Contents(handle).Should().Be("abc");
        Long("LodeScrap").Should().Be(0);
        Long("GetScrap", handle, Type("TEXT"), place).Should().Be(5);
        _calls.LongAt(Long("InfoScrap")).Should().BeGreaterThan(8);

        Call("InitPack", 7);
        Call("InitAllPacks");
        uint text = _calls.Bytes(new byte[256]);
        _calls.Registers(Trap("Pack7"), text, 1984, 0, 0);
        _calls.BytesAt(text, 5).Should().Equal(Name("1984"));

        // The computer's introduction, a Tuesday, the third day of the week.
        uint date = _calls.Words(1984, 1, 24, 10, 30, 0, 0);
        uint seconds = System("Date2Secs", date).D0;
        seconds.Should().Be((uint)(new DateTime(1984, 1, 24, 10, 30, 0) - new DateTime(1904, 1, 1)).TotalSeconds);
        uint again = _calls.Words(0, 0, 0, 0, 0, 0, 0);
        System("Secs2Date", again, seconds);
        _calls.BytesAt(again, 14).Should().Equal(Bytes(1984, 1, 24, 10, 30, 0, 3));
    }

    /// <summary>
    ///  Calls the Desk Manager, with the disk's Calculator.
    /// </summary>
    public void UseAccessories()
    {
        Long("GetPattern", 128).Should().NotBe(0);
        Long("GetCursor", 128).Should().NotBe(0);
        Contents(Long("GetString", 128)).Should().Be("\u0008A string");
        uint names = _calls.Bytes(new byte[256]), number = _calls.Words(0), handle = _calls.Words(0, 0);
        Call("GetAppParms", names, number, handle);
        _calls.Registers(0xA037, _calls.Bytes(new byte[32]), 0xFFFF_FFFF).D0.Should().Be(0);

        Word("OpenDeskAcc", _calls.Text("\0Nothing")).Should().Be(0);
        int accessory = Word("OpenDeskAcc", _calls.Text("\0Calculator"));
        accessory.Should().BeLessThan(0);
        uint window = Long("FrontWindow");
        _calls.At(window + 108).Should().Be((short)accessory, "the window is the driver's");
        Events();
        Ticks(30);
        Call("SystemTask");
        Post(3, '7');
        uint happened = _calls.Bytes(new byte[16]);
        Is("GetNextEvent", EveryEvent, happened);
        Is("SysEdit", 3).Should().BeTrue("a desk accessory is in front");
        Call("SystemMenu", Point(-1000, 1));
        uint found = _calls.Words(0, 0);
        Call("SelectWindow", window);
        uint contents = _calls.LongAt(_calls.LongAt(window + 118) & 0xFF_FFFF) & 0xFF_FFFF;
        uint corner = contents + 2;
        int down = _calls.At(corner), across = _calls.At(corner + 2);
        Word("FindWindow", Point(down + 5, across + 5), found).Should().Be(2);

        // A click in it, and one on its close box.
        foreach ((int line, int column) in ((int, int)[])[(down + 5, across + 5), (down - 10, across + 14)])
        {
            Press(line, column, keep: true);
            Is("EventAvail", 2, happened).Should().BeTrue();
            System("FlushEvents", d0: 0xFFFF);
            checker.After(10, Release);
            Call("SystemClick", happened, window);
            Ticks(20);
        }

        Long("FrontWindow").Should().NotBe(window, "it was closed");
        accessory = Word("OpenDeskAcc", _calls.Text("\0Calculator"));
        Call("CloseDeskAcc", accessory);
        Is("SysEdit", 3).Should().BeFalse();
    }

    private (int Start, int End) Selection(uint text)
    {
        uint record = _calls.LongAt(text) & 0xFF_FFFF;
        return (_calls.At(record + 32), _calls.At(record + 34));
    }

    // While the next call runs, the mouse is clicked at a place.
    private void ClickLater(int down, int across)
    {
        checker.After(10, () => MoveTo(down, across));
        checker.After(16, () => machine.Bus.Mouse.ButtonPressed = true);
        checker.After(26, Release);
    }
}
