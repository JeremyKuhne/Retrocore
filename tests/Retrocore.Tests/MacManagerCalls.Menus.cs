// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

internal sealed partial class MacManagerCalls
{
    /// <summary>
    ///  Calls the Menu Manager.
    /// </summary>
    public void UseMenus()
    {
        uint old = Long("GetMenuBar");
        uint bar = Long("GetNewMBar", 128);
        Call("SetMenuBar", bar);
        uint file = Long("GetMHandle", 128);
        file.Should().NotBe(0);
        Long("GetMHandle", 99).Should().Be(0);
        uint menu = Long("NewMenu", 5, _calls.Text("Edit"));
        Call("AppendMenu", menu, _calls.Text("One/1;Two!*;(Three;Four^1<B;-"));
        Call("AppendMenu", menu, _calls.Text("Five<U<I"));
        Word("CountMItems", menu).Should().Be(6);
        uint text = _calls.Bytes(new byte[256]);
        if (_hasLargeRom) { UseNewItems(menu, text); }
        Call("SetItem", menu, 1, _calls.Text("A longer item"));
        Call("GetItem", menu, 1, text);
        _calls.BytesAt(text, 14).Should().Equal(Name("A longer item"));
        Call("GetItem", menu, 50, text);
        if (_hasLargeRom)
        {
            Call("DelMenuItem", menu, 2);
            Word("CountMItems", menu).Should().Be(8);
        }

        uint answer = _calls.Words(0);
        foreach (string trap in (string[])["GetItmIcon", "GetItmStyle", "GetItmMark"]) { Call(trap, menu, 3, answer); }
        foreach (string trap in (string[])["SetItmIcon", "SetItmStyle", "SetItmMark"]) { Call(trap, menu, 3, 1); }
        Call("CheckItem", menu, 2, True);
        Call("CheckItem", menu, 2, False);
        Call("DisableItem", menu, 2);
        Call("EnableItem", menu, 2);
        Call("CalcMenuSize", menu);
        Call("InsertMenu", menu, 0);
        uint third = Long("NewMenu", 6, _calls.Text("Third"));
        Call("AddResMenu", third, Type("DRVR"));
        Call("InsertResMenu", third, Type("FONT"), 0);
        Word("CountMItems", third).Should().BeGreaterThan(3);
        Call("InsertMenu", third, 5);
        Call("DisableItem", third, 0);
        Call("DrawMenuBar");
        Call("HiliteMenu", 128);
        Call("HiliteMenu", 5);
        Call("HiliteMenu", 0);
        Call("SetMFlash", 1);
        Call("FlashMenuBar", 5);
        Call("FlashMenuBar", 5);
        Call("FlashMenuBar", 0);
        Call("FlashMenuBar", 0);
        if (machine.Model.IsSE)
        {
            // The System has a definition procedure of its own for this ROM.
            uint definition = checker.AddressOf("MenuDefinition");
            uint handle = _calls.Words((int)(definition >> 16), (int)(definition & 0xFFFF));
            foreach (uint record in (uint[])[file, menu, third])
            {
                _calls.SetLong((_calls.LongAt(record) & 0xFF_FFFF) + 6, handle);
                Call("CalcMenuSize", record);
            }
        }

        // The keys of items, and the mouse: from one title to another, and to an item.
        Long("MenuKey", (int)'O').Should().Be(Point(128, 1));
        Long("MenuKey", (int)'q').Should().Be(Point(128, 2));
        Long("MenuKey", (int)'x').Should().Be(0);
        Call("HiliteMenu", 0);
        Press(10, 20);
        checker.After(20, () => MoveTo(10, 55));
        checker.After(40, () => MoveTo(10, 20));
        checker.After(60, () => MoveTo(28, 25));
        checker.After(80, () => MoveTo(44, 25));
        checker.After(100, Release);
        Long("MenuSelect", Point(10, 20)).Should().Be(Point(128, 2));
        Call("HiliteMenu", 0);
        Press(10, 20);
        Drag(200, 400);
        Long("MenuSelect", Point(10, 20)).Should().Be(0);

        Call("DeleteMenu", 6);
        Call("DisposMenu", third);
        Call("ClearMenuBar");
        Call("SetMenuBar", old);
        Call("DrawMenuBar");
    }

    private void UseNewItems(uint menu, uint text)
    {
        Call("InsMenuItem", menu, _calls.Text("Zero;Half"), 0);
        Call("InsMenuItem", menu, _calls.Text("Last"), 99);
        Word("CountMItems", menu).Should().Be(9);
        Call("GetItem", menu, 1, text);
        _calls.BytesAt(text, 5).Should().Equal(Name("Half"), "several go in backwards");
    }

    /// <summary>
    ///  Calls the Control Manager.
    /// </summary>
    public void UseControls()
    {
        uint window = Window((60, 60, 260, 360), kind: 0);
        Call("SetPort", window);
        uint button = Long("GetNewControl", 128, window);
        Long("GetNewControl", 999, window).Should().Be(0);
        uint check = Control(window, (40, 10, 60, 100), kind: 1, most: 1);
        uint bar = Control(window, (10, 200, 160, 216), kind: 16, most: 100);
        Call("SetCtlValue", bar, 50);
        Word("GetCtlValue", bar).Should().Be(50);
        Call("SetCtlValue", bar, 500);
        Word("GetCtlValue", bar).Should().Be(100, "no more than the most");
        Call("SetMinCtl", bar, 20);
        Word("GetMinCtl", bar).Should().Be(20);
        Call("SetMaxCtl", bar, 80);
        Word("GetMaxCtl", bar).Should().Be(80);
        Call("SetCtlValue", bar, 40);
        Call("SetCRefCon", bar, 0xABCD_EF01u);
        Long("GetCRefCon", bar).Should().Be(0xABCD_EF01);
        uint title = _calls.Bytes(new byte[256]);
        Call("SetCTitle", check, _calls.Text("Another check"));
        Call("GetCTitle", check, title);
        _calls.BytesAt(title, 14).Should().Equal(Name("Another check"));
        Call("HideControl", check);
        Call("ShowControl", check);
        Call("MoveControl", check, 20, 70);
        Call("SizeControl", check, 120, 20);
        Call("HiliteControl", button, 10);
        Call("HiliteControl", button, 255);
        Call("HiliteControl", button, 0);
        if (_hasLargeRom) { Call("Draw1Control", button); }
        Call("DrawControls", window);
        uint region = Long("NewRgn");
        Call("RectRgn", region, _calls.Words(0, 0, 100, 100));
        if (_hasLargeRom) { Call("UpdtControl", window, region); }

        uint found = _calls.Words(0, 0);
        Word("FindControl", Point(20, 20), window, found).Should().Be(10);
        _calls.LongAt(found).Should().Be(button);
        Word("FindControl", Point(190, 20), window, found).Should().Be(0);
        Word("TestControl", bar, Point(15, 208)).Should().Be(20, "the arrow up");
        Word("TestControl", bar, Point(155, 208)).Should().Be(21);

        // The button, pressed and let go in it; an arrow with a routine of the program's; and the box.
        Press(80, 80);
        checker.After(6, () => MoveTo(150, 100));
        checker.After(12, () => MoveTo(80, 80));
        checker.After(18, Release);
        Word("TrackControl", button, Point(20, 20), 0u).Should().Be(10);
        Press(80, 80);
        Drag(200, 100);
        Word("TrackControl", button, Point(20, 20), 0u).Should().Be(0);
        uint called = _calls.Words(0, 0);

        // ADDQ.L #1,called; MOVEA.L (A7)+,A0; ADDQ.L #6,A7; JMP (A0).
        uint action = _calls.Words(0x52B9, (int)(called >> 16), (int)called, 0x205F, 0x5C8F, 0x4ED0);
        Press(75, 268);
        checker.After(15, Release);
        Word("TrackControl", bar, Point(15, 208), action).Should().Be(20);
        _calls.LongAt(called).Should().BeGreaterThan(0);
        Call("SetCtlAction", bar, action);
        Long("GetCtlAction", bar).Should().Be(action);
        Press(215, 268);
        checker.After(15, Release);
        Word("TrackControl", bar, Point(155, 208), 0xFFFF_FFFF).Should().Be(21);
        int place = Enumerable.Range(26, 120).First(line => Word("TestControl", bar, Point(line, 208)) == 129);
        Press(60 + place + 4, 268);
        Drag(60 + place + 44, 268);
        Word("TrackControl", bar, Point(place + 4, 208), 0u).Should().Be(129);
        Word("GetCtlValue", bar).Should().BeGreaterThan(40);
        uint wide = _calls.Words(0, 0, 200, 300);
        Press(80, 80);
        Drag(100, 90);
        Call("DragControl", button, Point(20, 20), wide, wide, 0);

        Call("PlotIcon", _calls.Words(100, 100, 132, 132), Long("GetIcon", 128));
        Call("PlotIcon", _calls.Words(100, 100, 132, 132), 0u);
        Call("DisposControl", check);
        Call("KillControls", window);
        Call("DisposRgn", region);
        Call("DisposWindow", window);
    }

    private uint Control(uint window, (int Top, int Left, int Bottom, int Right) box, int kind, int most)
    {
        uint bounds = _calls.Words(box.Top, box.Left, box.Bottom, box.Right);
        return Long("NewControl", window, bounds, _calls.Text("Control"), True, 0, 0, most, kind, 0u);
    }
}
