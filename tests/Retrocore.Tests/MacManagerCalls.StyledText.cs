// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

internal sealed partial class MacManagerCalls
{
    // TEDispatch's selectors.
    private const int PasteStyled = 0;
    private const int SetStyle = 1;
    private const int ReplaceStyle = 2;
    private const int GetStyle = 3;
    private const int GetStyles = 4;
    private const int SetStyles = 5;

    // What SetStyle and ReplaceStyle change: bits.
    private const int Font = 1;
    private const int Face = 2;
    private const int Size = 4;
    private const int Color = 8;
    private const int AddSize = 16;

    private const int Bold = 0x100;
    private const int Italic = 0x200;

    /// <summary>
    ///  Calls TextEdit for texts with several styles, which came with the Macintosh SE's ROM.
    /// </summary>
    public void UseStyledText()
    {
        uint window = Window((60, 60, 260, 360), kind: 0);
        Call("SetPort", window);
        uint view = _calls.Words(10, 10, 100, 160);
        uint text = Long("TEStyleNew", view, view);
        const string Words = "The quick brown fox jumps over the lazy dog.\rA second line of text, that is longer than the view.";
        uint words = _calls.Text(Words) + 1;
        Call("TESetText", words, (uint)Words.Length, text);
        Call("TEActivate", text);
        Runs(text).Should().Equal((0, 0), (Words.Length, -1));

        // The size grows from the port's, 0: the ROM takes $987 for it, so the size is set first.
        Call("TESetSelect", 0u, 200u, text);
        Style(text, SetStyle, _calls.Words(3, 0, 12, 0, 0, 0), Font | Size, draw: true);
        Call("TESetSelect", 4u, 9u, text);
        Style(text, SetStyle, _calls.Words(0, Bold, 0, 0, 0, 0), Face, draw: true);
        Call("TESetSelect", 6u, 15u, text);
        Style(text, SetStyle, _calls.Words(0, Italic, 6, 1, 2, 3), Face | AddSize, draw: false);
        StyleAt(text, 7).Should().Equal([3, Bold, 12, 0, 0, 0], "it adds to the size alone or not at all");
        Style(text, SetStyle, _calls.Words(0, 0, 6, 0, 0, 0), AddSize, draw: false);
        Style(text, SetStyle, _calls.Words(0, Italic, 0, 0, 0, 0), Face, draw: false);
        Style(text, SetStyle, _calls.Words(0, 0, 0, 1, 2, 3), Color, draw: false);
        Runs(text).Select(run => run.Start).Should().Equal(0, 4, 6, 9, 15, Words.Length);
        StyleAt(text, 0).Should().Equal(3, 0, 12, 0, 0, 0);
        StyleAt(text, 5).Should().Equal(3, Bold, 12, 0, 0, 0);
        StyleAt(text, 7).Should().Equal(3, Bold | Italic, 18, 1, 2, 3);
        StyleAt(text, 12).Should().Equal(3, Italic, 18, 1, 2, 3);
        Call("TECalText", text);
        Call("TEUpdate", view, text);

        // Italic characters with the color 1, 2, 3 become bold and black, and then all bold ones plain.
        Call("TESetSelect", 0u, 40u, text);
        uint italic = _calls.Words(0, Italic, 0, 1, 2, 3);
        uint bold = _calls.Words(0, Bold, 0, 0, 0, 0);
        Call("TEDispatch", Face | Color, italic, bold, True, text, ReplaceStyle);
        StyleAt(text, 12).Should().Equal(3, Bold, 18, 0, 0, 0);
        Call("TEDispatch", Face, bold, _calls.Words(0, 0, 0, 0, 0, 0), False, text, ReplaceStyle);
        StyleAt(text, 12).Should().Equal(3, 0, 18, 0, 0, 0);

        // The styles go through the scrap with the characters.
        Call("TESetSelect", 5u, 12u, text);
        Call("TECopy", text);
        Call("TESetSelect", 30u, 34u, text);
        Call("TEDispatch", text, PasteStyled);
        StyleAt(text, 33).Should().Equal(StyleAt(text, 8));
        Contents(Long("TEGetText", text)).Should().Be(Words[..30] + Words[5..12] + Words[34..]);
        Call("TESetSelect", 0u, 0u, text);
        Call("TEDispatch", text, PasteStyled);
        Call("TESetSelect", 2u, 20u, text);
        Call("TECut", text);
        Call("TEPaste", text);
        Call("TESetSelect", 3u, 25u, text);
        Call("TEDelete", text);
        foreach (int key in (int[])['a', 8, 8, 13, 'b', 0x1C, 0x1D, 0x1E, 0x1F, 'c']) { Call("TEKey", key, text); }
        Call("TEInsert", words, 4u, text);
        Call("TESetSelect", 1u, 6u, text);
        Call("TEKey", (int)'z', text);

        // Where a point is, and clicks.
        Word("TEGetOffset", Point(11, 10), text).Should().Be(0);
        Word("TEGetOffset", Point(20, 60), text).Should().BeInRange(3, 14);
        Press(76, 72);
        Drag(76, 130);
        Call("TEClick", Point(16, 12), False, text);
        Ticks(40);
        for (int click = 0; click < 2; click++)
        {
            Press(76, 105);
            checker.After(2, Release);
            Call("TEClick", Point(16, 45), False, text);
        }

        Call("TEAutoView", True, text);
        Call("TESetSelect", 60u, 70u, text);
        Call("TESelView", text);
        Call("TEScroll", 0, 12, text);
        Call("TEPinScroll", 0, 30_000, text);
        foreach (int side in (int[])[1, -1, 0])
        {
            Call("TESetJust", side, text);
            Call("TECalText", text);
            Call("TEUpdate", view, text);
        }

        // The styles' handle is the text's own.
        uint styles = Long("TEDispatch", text, GetStyles);
        styles.Should().Be(_calls.LongAt((_calls.LongAt(text) & 0xFF_FFFF) + 74));
        Call("TEDispatch", styles, text, SetStyles);
        Call("TEDeactivate", text);
        Call("TEIdle", text);

        // Styles have no effect on a text without them.
        uint plain = Long("TENew", view, view);
        Long("TEDispatch", plain, GetStyles).Should().Be(0);
        Call("TESetText", words, 9u, plain);
        Call("TESetSelect", 0u, 4u, plain);
        Style(plain, SetStyle, italic, Face, draw: false);
        Call("TEDispatch", plain, PasteStyled);
        StyleAt(plain, 1)[1].Should().Be(0);
        Call("TEDispose", plain);
        Call("TEDispose", text);
        Call("DisposWindow", window);
    }

    /// <summary>
    ///  Calls what the Macintosh SE's ROM has of the Macintosh II's colors, which no trap leads to.
    /// </summary>
    public void UseColors()
    {
        const uint WindowList = 0xCD0;
        const uint ControlList = 0xCD4;
        uint first = _calls.Words(1, 2, 3), second = _calls.Words(4, 5, 6), place = _calls.Words(0, 0);
        Routine("SetTwoColors", hasResult: false, first, second);
        Routine("GetCWMgrPort", hasResult: false, place);

        // The last record of a list has the color table for all.
        uint usual = System("NewHandle", d0: 8).A0, own = System("NewHandle", d0: 8).A0;
        foreach ((string set, string get, uint list) in ((string, string, uint)[])
            [("SetWindowColors", "GetWindowColors", WindowList), ("SetControlColors", "GetControlColors", ControlList)])
        {
            uint before = _calls.LongAt(list);
            uint last = _calls.Words([.. new int[14]]);
            _calls.SetLong(last + 8, usual);
            uint record = _calls.Words((int)(last >> 16), (int)(last & 0xFFFF));
            _calls.SetLong(list, record);
            Routine(set, hasResult: false, 0x1234u, own);
            Routine(get, hasResult: true, 0x1234u, place);
            _calls.LongAt(_calls.LongAt(_calls.LongAt(place)) + 8).Should().Be(own);
            Routine(set, hasResult: false, 0x1234u, usual);
            _calls.LongAt(list).Should().Be(record);
            Routine(get, hasResult: true, 0x1234u, place);
            _calls.LongAt(place).Should().Be(record);
            _calls.SetLong(list, before);
            own = System("NewHandle", d0: 8).A0;
        }
    }

    /// <summary>
    ///  Calls what the Macintosh SE's ROM has for a program's own menu bar.
    /// </summary>
    public void UseOwnMenuBar()
    {
        const uint Procedure = 0xD54;
        Call("InitProcMenu", 99, 0);
        uint usual = _calls.LongAt(Procedure);
        uint own = Add("MBDF", 130, _calls.Text(""), [0x4E, 0x75]);
        Call("InitProcMenu", 130, 0);
        _calls.LongAt(Procedure).Should().Be(own);
        Call("DrawMenuBar");
        Call("InitMenus");
        _calls.LongAt(Procedure).Should().Be(usual);
    }

    // Calls a routine that no trap leads to, with longs, and room for a result of a word or none.
    private void Routine(string name, bool hasResult, params uint[] arguments)
    {
        const int PushLong = 0x2F3C, CallLong = 0x4EB9, MakeRoom = 0x554F, TakeResult = 0x544F;
        uint address = checker.AddressOf(name);
        List<int> code = hasResult ? [MakeRoom] : [];
        foreach (uint argument in arguments) { code.AddRange([PushLong, High(argument), Low(argument)]); }
        code.AddRange([CallLong, High(address), Low(address)]);
        if (hasResult) { code.Add(TakeResult); }
        _calls.Code([.. code]);

        static int High(uint value) => (int)(value >> 16);
        static int Low(uint value) => (int)(value & 0xFFFF);
    }

    private void Style(uint text, int selector, uint look, int change, bool draw) =>
        Call("TEDispatch", change, look, draw ? True : False, text, selector);

    // The font, the face, the size and the color at a place, as TEDispatch gives them.
    private int[] StyleAt(uint text, int place)
    {
        uint look = _calls.Words(0, 0, 0, 0, 0, 0), height = _calls.Words(0), ascent = _calls.Words(0);
        Call("TEDispatch", place, look, height, ascent, text, GetStyle);
        _calls.At(height).Should().BeGreaterThan(_calls.At(ascent));
        return [.. Enumerable.Range(0, 6).Select(index => (int)_calls.At(look + 2 * (uint)index))];
    }

    // The runs of a text's styles, from the 20th byte of the record that the one at 74 leads to.
    private (int Start, int Style)[] Runs(uint text)
    {
        uint styles = _calls.LongAt(_calls.LongAt((_calls.LongAt(text) & 0xFF_FFFF) + 74) & 0xFF_FFFF) & 0xFF_FFFF;
        return
        [
            .. Enumerable.Range(0, _calls.At(styles) + 1).Select(index => styles + 20 + 4 * (uint)index)
                .Select(run => ((int)_calls.At(run), (int)_calls.At(run + 2)))
        ];
    }
}
