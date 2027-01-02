// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What the person's keyboard does in each machine, as the keys panel lists it: the machine's keys that are
///  somewhere else, or have another name, on a PC's, as <see cref="KeyMap"/> and <see cref="ScreenView"/> press them.
/// </summary>
internal static class KeyShortcuts
{
    private static readonly KeyShortcut[] s_joystick =
    [
        new("Arrows, numeric keypad", "Joystick, when it is on"),
        new("Ctrl", "Fire, when it is on")
    ];

    private static readonly KeyShortcut[] s_japanese =
    [
        new("F12", "Kana, by the keys they are on"),
        new("Shift+F12", "Kana, spelled in letters"),
        new("Page Down, Page Up", "Execute, Cancel")
    ];

    private static readonly KeyShortcut[] s_music =
    [
        new("F12", "Play the music keyboard with the keys, and again to type"),
        new("Z to /, Q to ]", "Its white keys, from C and middle C, with the black ones above them")
    ];

    private static readonly KeyShortcut[] s_pause = [new("Shift+Pause", "PAUSE, and again to go on")];

    /// <summary>
    ///  Gets the app's own keys, whichever the machine.
    /// </summary>
    internal static IReadOnlyList<KeyShortcut> Common { get; } =
    [
        new("Shift+Insert", "Paste"),
        new("Ctrl+Shift+Insert", "Paste (fast)"),
        new("Ctrl+Shift+P", "Go to a machine, title or image"),
        new("Ctrl+Shift+E", "Side pane or screen"),
        new("Ctrl+Shift+S", "Save the machine's state"),
        new("Ctrl+Shift+L", "Load a state"),
        new("Alt+Enter", "Full screen, or out of it"),
        new("Ctrl+Shift+D", "Next disk of a launcher's game")
    ];

    /// <summary>
    ///  Gets the app's own keys on a Mac, whichever the machine.
    /// </summary>
    internal static IReadOnlyList<KeyShortcut> CommonOnMac { get; } =
    [
        new("⌘V", "Paste"),
        new("⇧⌘V", "Paste (fast)"),
        new("⌘C", "Copy the screen's text"),
        new("⇧⌘P", "Go to a machine, title or image"),
        new("⇧⌘E", "Side pane or screen"),
        new("⇧⌘S", "Save the machine's state"),
        new("⇧⌘L", "Load a state"),
        new("⌃⌘F", "Full screen, or out of it"),
        new("⇧⌘D", "Next disk of a launcher's game")
    ];

    /// <summary>
    ///  Gets a machine's own keys.
    /// </summary>
    /// <param name="machine">The machine's key map, such as <c>apple2</c>.</param>
    /// <param name="model">The model, such as <c>Atari 1200XL</c>, for the machines whose models' keys differ.</param>
    /// <param name="holdsKeys">
    ///  Whether the machine has keys to hold, as a CX5M does with the FM unit's music keyboard.
    /// </param>
    /// <returns>The keys, or none for a machine this doesn't know.</returns>
    internal static IReadOnlyList<KeyShortcut> For(string machine, string? model, bool holdsKeys = true) => machine switch
    {
        "apple2" when IsBoard(model) =>
        [
            new("Ctrl+Letter, @ [ \\ ] ^ _", "Control character"),
            new("Left Alt", "Button 0"),
            new("Right Alt", "Button 1"),
            new("Esc", "Esc"),
            new("Ctrl+F12", "Reset")
        ],
        "apple2" or "apple3" =>
        [
            new("Ctrl+Letter, @ [ \\ ] ^ _", "Control character"),
            new("Left Alt", "Open Apple"),
            new("Right Alt", machine == "apple3" ? "Solid Apple" : "Closed Apple"),
            new("Esc", "Esc"),
            new("Ctrl+F12", "Control-Reset"),
            .. machine == "apple3" ? Array.Empty<KeyShortcut>() : [new("Left Alt+Ctrl+F12", "Restart")]
        ],
        "atari800" =>
        [
            .. HasHelp(model) ? [new("F1", "Help")] : Array.Empty<KeyShortcut>(),
            new("F2, F3, F4", "Start, Select, Option"),
            .. model == "Atari 1200XL" ? [new("F5 to F8", "F1 to F4")] : Array.Empty<KeyShortcut>(),
            new("Backspace", "Back S"),
            new("Home", "Clear"),
            new("Pause", "Break"),
            .. s_joystick,
            new("Ctrl+F12", "Power off and on")
        ],
        "trs80-model1" or "trs80-model3" => [new("Esc", "Break"), new("Home", "Clear"), new("Ctrl+F12", "Reset")],
        "coco" or "dragon" =>
        [
            new("Esc", "Break"),
            new("Home", "Clear"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "trs80-model2" => [new("Esc", "Break"), new("Ctrl+Letter", "Control character"), new("Ctrl+F12", "Reset")],
        "pet" =>
        [
            new("Esc", "Stop"),
            new("Home", "Home"),
            new("Backspace", "Del"),
            new("Insert", "Inst"),
            new("Ctrl+F12", "Reset")
        ],
        "kaypro2" => [new("Ctrl+Letter", "Control character"), new("Esc", "Esc"), new("Ctrl+F12", "Reset")],
        "apple2gs" =>
        [
            new("Left Alt", "Open Apple"),
            new("Right Alt", "Option"),
            new("Ctrl+F12", "Control-Reset"),
            new("Left Alt+Ctrl+F12", "Restart")
        ],
        "lisa" => [new("Ctrl+F12", "Reset")],
        "mac128k" or "mac512k" or "macplus" => [new("Ctrl", "Command"), new("Alt", "Option"), new("Ctrl+F12", "Reset")],
        "macse" =>
        [
            new("Left Ctrl", "Command"),
            new("Right Ctrl", "Control"),
            new("Alt", "Option"),
            new("Esc", "Esc"),
            new("Ctrl+F12", "Reset")
        ],
        "atarist" =>
        [
            new("Page Up", "Help"),
            new("Page Down", "Undo"),
            new("Home", "Clr Home"),
            new("Alt", "Alternate"),
            new("F1 to F10", "F1 to F10"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "ibmpc" =>
        [
            new("F1 to F10", "F1 to F10"),
            new("Ctrl+Pause", "Break, which stops a program"),
            new("Ctrl+Num Lock", "Pause, which on a PC XT's 101 keys is only the Pause key"),
            new("Shift+Print Screen", "PrtSc"),
            new("Arrows, Home, End", "The keypad's, which are digits with Num Lock on, but on a PC XT's 101 keys their own"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "pcjr" =>
        [
            new("F11", "Fn"),
            new("F1 to F10", "Fn and a digit, F1 to F10"),
            new("Ctrl+Pause", "Break, Fn+B, which stops a program"),
            new("Ctrl+Num Lock", "Pause, Fn+Q"),
            new("Shift+Print Screen", "PrtSc, Fn+P"),
            new("Home, End, Page Up, Page Down", "Fn and an arrow"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "tandy1000" =>
        [
            new("F1 to F12", "F1 to F12"),
            new("Pause", "BREAK, which stops a program with Ctrl"),
            new("Scroll Lock", "HOLD"),
            new("Backslash, `", "\\ and `, the keypad's 7 and 2"),
            new("Shift+keypad 4, 8", "4 and 8; alone they are | and ~"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "alto" =>
        [
            new("Ctrl+Letter", "Control character"),
            new("Ctrl+J", "Line Feed"),
            new("Esc", "ESC"),
            new("Delete", "DEL"),
            new("Home, Left, Up, Right, Down", "Keyset, from the left"),
            new("Left mouse button", "Red"),
            new("Middle mouse button", "Yellow"),
            new("Right mouse button", "Blue"),
            new("Ctrl+F12", "Boot")
        ],
        "adam" =>
        [
            new("F1 to F6", "Smart Keys"),
            new("F7", "Wild Card"),
            new("F8", "Undo"),
            new("F9", "Home"),
            new("Esc", "Escape/WP"),
            new("Insert", "Move/Copy"),
            new("Home", "Store/Get"),
            new("Page Up", "Clear"),
            new("Delete", "Insert"),
            new("End", "Print"),
            new("Page Down", "Delete"),
            new("Caps Lock", "Lock"),
            new("Ctrl+F12", "Reset")
        ],
        "ti99-4a" when model == "TI-99/4" =>
        [
            new("Esc", "CLEAR"),
            new("Delete", "DEL"),
            new("Insert", "INS"),
            new("Tab", "AID"),
            new("Home", "BEGIN"),
            new("F3", "ERASE"),
            new("F6", "PROC'D"),
            new("F8", "REDO"),
            new("F9", "BACK"),
            .. s_joystick,
            new("Ctrl+F12", "Power cycle")
        ],
        "ti99-4a" =>
        [
            new("F1 to F9", "FCTN 1 to 9"),
            new("Esc", "CLEAR"),
            new("Delete", "DEL"),
            new("Insert", "INS"),
            new("Tab", "AID"),
            new("Home", "BEGIN"),
            new("Ctrl+Letter", "CTRL"),
            .. s_joystick,
            new("Ctrl+F12", "Power cycle")
        ],
        "msx" =>
        [
            new("F1 to F10", "F1 to F10"),
            new("F11", "CAPS LOCK"),
            .. model is "FS-A1WX" or "FS-A1ST" ? s_japanese : [],
            .. model == "FS-A1ST" ? s_pause : [],
            .. holdsKeys && (model is "CX5M" or "CX5MU") ? s_music : [],
            new("Pause", "STOP"),
            new("Ctrl+C", "CTRL+STOP, which breaks a program"),
            new("Insert, Delete, Home", "INS, DEL, HOME"),
            new("End", "SELECT"),
            new("Ctrl+Letter", "CTRL"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "spectrum" =>
        [
            new("Esc", "BREAK"),
            new("Home", "EDIT"),
            new("Tab", "EXTEND MODE"),
            new("Insert", "GRAPHICS"),
            new("End", "CAPS LOCK"),
            new("Backspace", "DELETE"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "zx81" =>
        [
            new("Esc", "BREAK, the SPACE key"),
            new("Home", "EDIT"),
            .. model == "Sinclair ZX80"
                ? (ReadOnlySpan<KeyShortcut>)[new("Insert", "HOME")]
                : [new("Tab", "FUNCTION"), new("Insert", "GRAPHICS")],
            new("Backspace", "RUBOUT"),
            new("Ctrl+F12", "Reset")
        ],
        "jupiterace" =>
        [
            new("Esc", "BREAK, which stops a word"),
            new("Home", "DELETE LINE"),
            new("Tab", "INVERSE VIDEO"),
            new("Insert", "GRAPHICS"),
            new("End", "CAPS LOCK"),
            new("Backspace", "DELETE"),
            new("Ctrl+F12", "Reset")
        ],
        "cpc" =>
        [
            new("Esc", "ESC, which pauses a BASIC program, and breaks it when pressed again"),
            new("F1 to F9, F10", "Function keys f1 to f9 and f0"),
            new("Insert", "COPY"),
            new("Home", "The small ENTER"),
            new("End", "CAPS LOCK"),
            new("Backspace, Delete", "DEL, CLR"),
            new("Ctrl+Letter", "CTRL"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "colecovision" =>
        [
            new("Arrows", "Joystick"),
            new("Space, Z", "Left fire"),
            new("X", "Right fire"),
            new("0 to 9, *, #", "Keypad"),
            new("Ctrl+F12", "Reset")
        ],
        "trs80-model100" => [new("F1 to F8", "F1 to F8"), new("Pause", "Pause"), new("Ctrl+F12", "Reset")],
        "apple1" => [new("Backspace", "_ (rubs out)"), new("Esc", "Esc"), new("Ctrl+F12", "Reset")],
        "altair" or "imsai" or "osi400" =>
        [
            new("Ctrl+Letter", "Control character"),
            new("Esc", "Esc"),
            new("Left, Down, Up, Right", "^H, ^J, ^K, ^L"),
            new("Ctrl+F12", "Reset")
        ],
        "sol" =>
        [
            new("Ctrl+Letter", "Control character"),
            new("Backspace, Delete", "DEL"),
            new("Home, Page Up", "HOME, CLEAR"),
            new("End, Insert", "MODE, LOAD"),
            new("Arrows", "Cursor keys"),
            new("Ctrl+F12", "Reset")
        ],
        "vic20" =>
        [
            new("Esc", "Run/Stop"),
            new("Home", "Home"),
            new("Backspace", "Del"),
            new("Insert", "Inst"),
            new("F1 to F8", "f1 to f8"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "c64" =>
        [
            new("Esc", "Run/Stop"),
            new("Home", "Home"),
            new("Backspace", "Del"),
            new("Insert", "Inst"),
            new("F1 to F8", "f1 to f8"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "c128" =>
        [
            new("Esc", "Run/Stop"),
            new("Tab", "Tab"),
            new("Home", "Home"),
            new("Backspace", "Del"),
            new("Insert", "Inst"),
            new("F1 to F8", "f1 to f8"),
            .. s_joystick,
            new("Ctrl+F12", "Reset")
        ],
        "bbc" =>
        [
            new("Esc", "Escape"),
            new("End", "Copy"),
            new("Backspace", "Delete"),
            new("Scroll Lock", "Shift Lock"),
            new("F1 to F9, F10", "f1 to f9, f0"),
            .. model?.Contains("Model A", StringComparison.Ordinal) == true ? [] : s_joystick,
            new("Ctrl+F12", "Break"),
            new("Shift+Ctrl+F12", "Boot the disk")
        ],
        _ => []
    };

    // The II and II Plus have the game port's buttons, and no Apple keys.
    private static bool IsBoard(string? model) => model is not null
        && !model.Contains("IIe", StringComparison.Ordinal)
        && !model.Contains("IIc", StringComparison.Ordinal);

    // Whether an Atari has the XL's and XE's HELP key.
    private static bool HasHelp(string? model) => model is not null
        && (model.EndsWith("XL", StringComparison.Ordinal) || model.EndsWith("XE", StringComparison.Ordinal));
}