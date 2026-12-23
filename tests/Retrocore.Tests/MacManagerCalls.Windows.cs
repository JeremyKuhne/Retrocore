// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

internal sealed partial class MacManagerCalls
{
    // Which events: all kinds.
    private const int EveryEvent = -1;

    private const uint InFront = 0xFFFF_FFFF;

    /// <summary>
    ///  Calls the Window Manager and the Toolbox Event Manager.
    /// </summary>
    public void UseWindows()
    {
        uint manager = _calls.Words(0, 0);
        Call("GetWMgrPort", manager);
        Call("ParamText", 0u, 0u, 0u, 0u);
        uint one = Long("GetNewWindow", ProgramWindow, 0u, InFront);
        one.Should().NotBe(0);
        Long("GetNewWindow", 999, 0u, InFront).Should().Be(0);
        Call("SetPort", one);
        uint two = Window((80, 100, 240, 400), kind: _hasLargeRom ? 8 : 0);
        uint three = Window((100, 150, 260, 420), kind: 16);
        Long("FrontWindow").Should().Be(three);
        Call("SelectWindow", one);
        Long("FrontWindow").Should().Be(one);
        Call("SelectWindow", one);
        Call("BringToFront", two);
        Call("SendBehind", two, three);
        Call("SendBehind", one, 0u);
        Call("SendBehind", one, two);
        Call("HideWindow", three);
        Call("HideWindow", three);
        Call("ShowWindow", three);
        Call("ShowHide", three, False);
        Call("ShowHide", three, True);
        Call("HiliteWindow", three, True);
        Call("HiliteWindow", three, False);
        Call("SelectWindow", two);

        Call("SetWRefCon", one, 0x1234_5678u);
        Long("GetWRefCon", one).Should().Be(0x1234_5678);
        uint title = _calls.Bytes(new byte[256]);
        Call("SetWTitle", two, _calls.Text("Another title"));
        Call("GetWTitle", two, title);
        _calls.BytesAt(title, 14).Should().Equal(Name("Another title"));

        // Updates: what a program draws again, and what the Window Manager draws by itself, a picture.
        uint box = _calls.Words(5, 5, 60, 100), region = Long("NewRgn");
        Call("SetPort", two);
        Call("InvalRect", box);
        Call("ValidRect", box);
        Call("RectRgn", region, box);
        Call("InvalRgn", region);
        Call("ValidRgn", region);
        Call("InvalRect", box);
        uint picture = Long("GetPicture", 128);
        picture.Should().NotBe(0);
        Call("SetWindowPic", one, picture);
        Long("GetWindowPic", one).Should().Be(picture);
        Events();
        Call("SetPort", one);
        Call("InvalRect", box);
        Events();
        Call("SetWindowPic", one, 0u);
        Call("InvalRect", box);
        uint update = _calls.Bytes(new byte[16]);
        Is("CheckUpdate", update).Should().BeTrue();
        Call("BeginUpdate", one);
        Call("EndUpdate", one);
        Is("CheckUpdate", update);
        Call("SelectWindow", two);
        Call("DrawGrowIcon", two);
        Call("DrawGrowIcon", one);
        uint screen = _calls.Words(0, 0, 342, 512);
        Call("RectRgn", region, screen);
        foreach (string trap in (string[])["PaintOne", "PaintBehind", "CalcVBehind"]) { Call(trap, two, region); }
        Call("PaintOne", 0u, region);
        Call("PaintBehind", 0u, region);
        Call("CalcVis", two);
        Call("CalcVis", 0u);
        Call("ClipAbove", two);
        Call("ClipAbove", 0u);
        Call("SaveOld", two);
        Call("DrawNew", two, True);
        Call("SaveOld", two);
        Call("DrawNew", two, False);
        Long("DeltaPoint", Point(30, 50), Point(10, 20)).Should().Be(Point(20, 30));

        Call("MoveWindow", two, 60, 70, True);
        Call("MoveWindow", one, 200, 200, False);
        Call("SizeWindow", two, 200, 150, True);
        Call("SizeWindow", two, 210, 160, False);
        Call("SizeWindow", two, 0, 0, True);
        Call("SetPort", two);
        if (_hasLargeRom)
        {
            Call("ZoomWindow", two, 8, True);
            Call("ZoomWindow", two, 7, False);
        }

        Call("MoveWindow", two, 100, 100, True);
        Call("SizeWindow", two, 200, 150, True);
        UseMouseOnWindow(two);
        UseEvents();

        Call("CloseWindow", three);
        Call("DisposWindow", two);
        Call("SelectWindow", one);
        Events();
        Call("DisposRgn", region);
    }

    // What the mouse does on a window whose content is at (100, 100) and 150 high and 200 wide.
    private void UseMouseOnWindow(uint window)
    {
        uint found = _calls.Words(0, 0);
        Word("FindWindow", Point(5, 5), found).Should().Be(1, "the menu bar");
        Word("FindWindow", Point(330, 500), found).Should().Be(0, "the desk");
        Word("FindWindow", Point(120, 120), found).Should().Be(3, "the content");
        _calls.LongAt(found).Should().Be(window);
        Word("FindWindow", Point(90, 200), found).Should().Be(4, "the title");
        Word("FindWindow", Point(245, 295), found).Should().Be(5, "the grow box");
        Word("FindWindow", Point(90, 112), found).Should().Be(6, "the close box");
        if (_hasLargeRom) { Word("FindWindow", Point(90, 290), found).Should().BeOneOf(7, 8); }

        uint limits = _calls.Words(24, 0, 338, 512);
        Press(90, 200);
        Drag(110, 230);
        Call("DragWindow", window, Point(90, 200), limits);
        Word("FindWindow", Point(110, 230), found).Should().Be(4, "it was moved by 20 and 30");
        Press(110, 230);
        Drag(90, 200);
        Call("DragWindow", window, Point(110, 230), limits);
        Press(245, 295);
        Drag(265, 315);
        uint size = Long("GrowWindow", window, Point(245, 295), _calls.Words(50, 50, 300, 400));
        size.Should().Be(Point(170, 220));
        Press(90, 112);
        checker.After(8, () => MoveTo(150, 200));
        checker.After(12, () => MoveTo(90, 112));
        checker.After(16, Release);
        Is("TrackGoAway", window, Point(90, 112)).Should().BeTrue();
        if (_hasLargeRom)
        {
            Press(90, 290);
            checker.After(8, () => MoveTo(150, 200));
            checker.After(12, Release);
            Is("TrackBox", window, Point(90, 290), 8).Should().BeFalse("the button is let go outside");
        }

        // An outline that only goes across, then down, each with a routine that is called meanwhile.
        uint region = Long("NewRgn");
        Call("RectRgn", region, _calls.Words(10, 10, 30, 30));
        uint wide = _calls.Words(0, 0, 150, 200);
        uint meanwhile = _calls.Words(0x4E75);
        foreach (int axis in (int[])[0, 1, 2])
        {
            Press(120, 120);
            Drag(140, 150);
            uint moved = Long("DragGrayRgn", region, Point(20, 20), wide, wide, axis, meanwhile);
            moved.Should().Be(axis switch { 0 => Point(20, 30), 1 => Point(0, 30), _ => Point(20, 0) });
        }

        Call("DisposRgn", region);
    }

    private void UseEvents()
    {
        uint keys = _calls.Bytes(new byte[16]), point = _calls.Words(0, 0), happened = _calls.Bytes(new byte[16]);
        Call("GetKeys", keys);
        Call("GetMouse", point);
        Is("Button").Should().BeFalse();
        Is("StillDown").Should().BeFalse();
        Is("WaitMouseUp").Should().BeFalse();
        Press(150, 150, keep: true);
        Is("Button").Should().BeTrue();
        Is("EventAvail", EveryEvent, happened).Should().BeTrue();
        Is("GetNextEvent", 2, happened).Should().BeTrue();
        _calls.At(happened).Should().Be(1, "the button was pressed");
        Is("StillDown").Should().BeTrue();
        Release();
        Ticks(6);
        Is("WaitMouseUp").Should().BeFalse();
        Post(3, 'a');
        Is("GetNextEvent", 8, happened).Should().BeTrue();
        _calls.LongAt(happened + 2).Should().Be('a');

        // Command-Shift-3 is a function key resource's; 7 has none, and stays an event.
        Hold(command: true, shift: true);
        Post(3, '7');
        Is("GetNextEvent", 8, happened);
        Hold();
        Events();

        uint text = Long("NewString", _calls.Text("First"));
        Contents(text).Should().Be("\u0005First");
        Call("SetString", text, _calls.Text("Another one"));
        Contents(text).Should().Be("\u000BAnother one");
        System("DisposHandle", text);
    }

    private uint Window((int Top, int Left, int Bottom, int Right) box, int kind, uint behind = InFront)
    {
        uint bounds = _calls.Words(box.Top, box.Left, box.Bottom, box.Right);
        return Long("NewWindow", 0u, bounds, _calls.Text("Title"), True, kind, behind, True, 0u);
    }

    // Takes the events that wait, as a program does.
    private void Events()
    {
        uint happened = _calls.Bytes(new byte[16]);
        for (int count = 0; count < 30 && Is("GetNextEvent", EveryEvent, happened); count++)
        {
            if (_calls.At(happened) != 6) { continue; }
            uint window = _calls.LongAt(happened + 2);
            Call("BeginUpdate", window);
            Call("EndUpdate", window);
        }
    }

    // Puts an event in the queue.
    private void Post(int kind, uint message) => System("PostEvent", (uint)kind, message);

    private static uint Point(int down, int across) => ((uint)down << 16) | (ushort)across;

    // Lets time pass, in the loop at the end of a call, and stops there and not in an interrupt.
    private void Ticks(int count)
    {
        uint loop = machine.Processor.Registers.ProgramCounter;
        checker.RunFor((ulong)count * MacintoshMachine.ClocksPerSecond / 60);
        checker.RunTo(loop);
    }

    private void MoveTo(int down, int across)
    {
        _calls.SetLong(MouseMoved, Point(down, across));
        _calls.SetLong(MouseRaw, Point(down, across));
        machine.Bus.Ram[(int)CursorMoved] = 0xFF;
    }

    // Presses the button at a place, and takes the event unless it is asked for.
    private void Press(int down, int across, bool keep = false)
    {
        MoveTo(down, across);
        Ticks(6);
        System("FlushEvents", d0: 0xFFFF);
        machine.Bus.Mouse.ButtonPressed = true;
        Ticks(6);
        if (!keep) { System("FlushEvents", d0: 0xFFFF); }
    }

    private void Release() => machine.Bus.Mouse.ButtonPressed = false;

    // While the next call runs, the mouse goes to a place and the button is let go there.
    private void Drag(int down, int across)
    {
        checker.After(10, () => MoveTo(down, across));
        checker.After(25, Release);
    }

    // Which of the keys that change others are down: the Command key's code is $37 and Shift's $38.
    private void Hold(bool command = false, bool shift = false)
    {
        machine.Bus.Ram[(int)KeysHeld + 6] = command ? (byte)0x80 : (byte)0;
        machine.Bus.Ram[(int)KeysHeld + 7] = shift ? (byte)1 : (byte)0;
    }
}
