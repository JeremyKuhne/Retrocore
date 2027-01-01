// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Desktop;

/// <summary>
///  The keys each machine takes for the keys that type no character, as the display panel maps them.
/// </summary>
internal static class KeyMap
{
    private static readonly Dictionary<Key, int> s_macintosh = new()
    {
        [Key.Enter] = 13,
        [Key.Back] = 8,
        [Key.Tab] = 9
    };

    private static readonly Dictionary<string, Dictionary<Key, int>> s_maps = new()
    {
        ["apple2"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Left] = 8,
            [Key.Right] = 21,
            [Key.Up] = 11,
            [Key.Down] = 10,
            [Key.Escape] = 27,
            [Key.Tab] = 9,
            [Key.Delete] = 127
        },
        ["apple3"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Left] = 8,
            [Key.Right] = 21,
            [Key.Up] = 11,
            [Key.Down] = 10,
            [Key.Escape] = 27,
            [Key.Tab] = 9,
            [Key.Delete] = 127
        },
        ["trs80-model1"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Left] = 8,
            [Key.Right] = 9,
            [Key.Up] = 11,
            [Key.Down] = 10,
            [Key.Home] = 31,
            [Key.Escape] = 1
        },
        ["trs80-model3"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Left] = 8,
            [Key.Right] = 9,
            [Key.Up] = 11,
            [Key.Down] = 10,
            [Key.Home] = 31,
            [Key.Escape] = 1
        },
        ["trs80-model2"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Left] = 28,
            [Key.Right] = 29,
            [Key.Up] = 30,
            [Key.Down] = 31,
            [Key.Escape] = 3
        },
        ["apple1"] = new() { [Key.Enter] = 13, [Key.Back] = 95, [Key.Left] = 95, [Key.Escape] = 27 },
        ["coco"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Left] = 8,
            [Key.Right] = 9,
            [Key.Up] = 11,
            [Key.Down] = 10,
            [Key.Home] = 31,
            [Key.Escape] = 1
        },
        // The Dragon's keys are the Color Computer's.
        ["dragon"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Left] = 8,
            [Key.Right] = 9,
            [Key.Up] = 11,
            [Key.Down] = 10,
            [Key.Home] = 31,
            [Key.Escape] = 1
        },
        // The BBC Micro's DELETE is 127, its cursor keys and COPY the MOS's codes &88-&8B and &87, SHIFT LOCK (Scroll
        // Lock) the keyboard's &8C, and its function keys the keyboard's own codes, &F0-&F9 for f0-f9: F10 is f0.
        ["bbc"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 127,
            [Key.Delete] = 127,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.End] = 0x87,
            [Key.Left] = 0x88,
            [Key.Right] = 0x89,
            [Key.Down] = 0x8A,
            [Key.Up] = 0x8B,
            [Key.Scroll] = 0x8C,
            [Key.F10] = 0xF0,
            [Key.F1] = 0xF1,
            [Key.F2] = 0xF2,
            [Key.F3] = 0xF3,
            [Key.F4] = 0xF4,
            [Key.F5] = 0xF5,
            [Key.F6] = 0xF6,
            [Key.F7] = 0xF7,
            [Key.F8] = 0xF8,
            [Key.F9] = 0xF9
        },
        ["pet"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 20,
            [Key.Delete] = 20,
            [Key.Insert] = 148,
            [Key.Left] = 157,
            [Key.Right] = 29,
            [Key.Up] = 145,
            [Key.Down] = 17,
            [Key.Home] = 19,
            [Key.Escape] = 3,

            // The business keyboard's TAB; the graphics keyboard has none and ignores it.
            [Key.Tab] = 9
        },
        // The VIC-20's are the PET's PETSCII, with no TAB, and its f1-f8 on F1-F8: f1, f3, f5 and f7 are 133-136, and
        // f2, f4, f6 and f8, their shifted keys, 137-140.
        ["vic20"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 20,
            [Key.Delete] = 20,
            [Key.Insert] = 148,
            [Key.Left] = 157,
            [Key.Right] = 29,
            [Key.Up] = 145,
            [Key.Down] = 17,
            [Key.Home] = 19,
            [Key.Escape] = 3,
            [Key.F1] = 133,
            [Key.F2] = 137,
            [Key.F3] = 134,
            [Key.F4] = 138,
            [Key.F5] = 135,
            [Key.F6] = 139,
            [Key.F7] = 136,
            [Key.F8] = 140
        },
        // The 64's are the VIC-20's.
        ["c64"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 20,
            [Key.Delete] = 20,
            [Key.Insert] = 148,
            [Key.Left] = 157,
            [Key.Right] = 29,
            [Key.Up] = 145,
            [Key.Down] = 17,
            [Key.Home] = 19,
            [Key.Escape] = 3,
            [Key.F1] = 133,
            [Key.F2] = 137,
            [Key.F3] = 134,
            [Key.F4] = 138,
            [Key.F5] = 135,
            [Key.F6] = 139,
            [Key.F7] = 136,
            [Key.F8] = 140
        },
        // The 128's are the 64's, with its own TAB key (the debug host's 263).
        ["c128"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 20,
            [Key.Delete] = 20,
            [Key.Insert] = 148,
            [Key.Left] = 157,
            [Key.Right] = 29,
            [Key.Up] = 145,
            [Key.Down] = 17,
            [Key.Home] = 19,
            [Key.Escape] = 3,
            [Key.Tab] = 263,
            [Key.F1] = 133,
            [Key.F2] = 137,
            [Key.F3] = 134,
            [Key.F4] = 138,
            [Key.F5] = 135,
            [Key.F6] = 139,
            [Key.F7] = 136,
            [Key.F8] = 140
        },
        // The Atari types ATASCII: BACK S is $7E, TAB $7F, CLEAR $7D and the cursor keys $1C-$1F; the keys that type
        // nothing are the debug host's codes from $F0, F2-F4 for START, SELECT and OPTION, Pause for BREAK, and F1 for the
        // XL's HELP. F5-F8 are the 1200XL's own F1-F4, which the others refuse.
        ["atari800"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 0x7E,
            [Key.Delete] = 0x7E,
            [Key.Tab] = 0x7F,
            [Key.Escape] = 27,
            [Key.Home] = 0x7D,
            [Key.Up] = 0x1C,
            [Key.Down] = 0x1D,
            [Key.Left] = 0x1E,
            [Key.Right] = 0x1F,
            [Key.F1] = 0xF5,
            [Key.F2] = 0xF0,
            [Key.F3] = 0xF1,
            [Key.F4] = 0xF2,
            [Key.F5] = 0xF6,
            [Key.F6] = 0xF7,
            [Key.F7] = 0xF8,
            [Key.F8] = 0xF9,
            [Key.Pause] = 0xF3
        },
        ["altair"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127,
            [Key.Left] = 8,
            [Key.Right] = 12,
            [Key.Up] = 11,
            [Key.Down] = 10
        },

        // The IMSAI's and the Model 400's terminals are the Altair's ADM-3A.
        ["imsai"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127,
            [Key.Left] = 8,
            [Key.Right] = 12,
            [Key.Up] = 11,
            [Key.Down] = 10
        },
        // The Sol's capacitive keyboard encodes its special keys with bit 7 set (Sol Systems Manual, Table 7-4).
        ["sol"] = new()
        {
            [Key.Enter] = 13,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Back] = 127,
            [Key.Delete] = 127,
            [Key.Home] = 0x8E,
            [Key.End] = 0x80,
            [Key.PageUp] = 0x8B,
            [Key.Insert] = 0x8C,
            [Key.Left] = 0x81,
            [Key.Right] = 0x93,
            [Key.Up] = 0x97,
            [Key.Down] = 0x9A
        },
        ["osi400"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127,
            [Key.Left] = 8,
            [Key.Right] = 12,
            [Key.Up] = 11,
            [Key.Down] = 10
        },

        // The Model 100's keys are ASCII, with its arrows as the codes its ROM gives them, $1C-$1F (right, left, up,
        // down), PAUSE as 139 and F1-F8 as 128-135, the debug host's codes for the keys that type nothing.
        ["trs80-model100"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Right] = 0x1C,
            [Key.Left] = 0x1D,
            [Key.Up] = 0x1E,
            [Key.Down] = 0x1F,
            [Key.Pause] = 139,
            [Key.F1] = 128,
            [Key.F2] = 129,
            [Key.F3] = 130,
            [Key.F4] = 131,
            [Key.F5] = 132,
            [Key.F6] = 133,
            [Key.F7] = 134,
            [Key.F8] = 135
        },

        // The Kaypro II's keyboard sends ASCII, with its arrows as $F1-$F4; it has no BREAK.
        ["kaypro2"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127,
            [Key.Up] = 0xF1,
            [Key.Down] = 0xF2,
            [Key.Left] = 0xF3,
            [Key.Right] = 0xF4
        },

        // The Lisa's keyboard types through its keys (LisaKeyboard): Return, Backspace and Tab; it has no Escape or
        // arrow keys.
        ["lisa"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9
        },

        // The Macintosh's keyboard types through its keys (MacKeyboard); it has arrow keys only on the Plus's and the
        // Macintosh SE's, and Escape on the SE's.
        ["mac128k"] = s_macintosh,
        ["mac512k"] = s_macintosh,
        ["macplus"] = new(s_macintosh)
        {
            [Key.Left] = 28,
            [Key.Right] = 29,
            [Key.Up] = 30,
            [Key.Down] = 31
        },
        ["macse"] = new(s_macintosh)
        {
            [Key.Escape] = 27,
            [Key.Left] = 28,
            [Key.Right] = 29,
            [Key.Up] = 30,
            [Key.Down] = 31
        },

        // The Atari ST types through its keys (StKeyboard), for a key that HeldKeys doesn't know by its place.
        ["atarist"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127
        },

        // The IBM PC types through its keys too (PcTyping).
        ["ibmpc"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127
        },

        // So does the PCjr.
        ["pcjr"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127
        },

        // The Tandy 1000 types through its keys too (Tandy1000Typing).
        ["tandy1000"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127
        },

        // The Adam's keys that type no character are 128 plus their place in its matrix (AdamKey), as MAME maps a
        // PC's keys to them: F1-F6 the smart keys, F7 WILD CARD, F8 UNDO, F9 HOME, Insert MOVE/COPY, Home STORE/GET,
        // Page Up CLEAR, Delete INSERT, End PRINT, Page Down DELETE and Caps Lock LOCK.
        ["adam"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.F1] = 0x81,
            [Key.F2] = 0x82,
            [Key.F3] = 0x83,
            [Key.F4] = 0x84,
            [Key.F5] = 0x85,
            [Key.F6] = 0x86,
            [Key.F7] = 0x80,
            [Key.F8] = 0x87,
            [Key.F9] = 0xE0,
            [Key.Up] = 0xC0,
            [Key.Right] = 0xC1,
            [Key.Down] = 0xC2,
            [Key.Left] = 0xC3,
            [Key.Insert] = 0xBD,
            [Key.Home] = 0xBE,
            [Key.PageUp] = 0xBF,
            [Key.Delete] = 0xC5,
            [Key.End] = 0xC6,
            [Key.PageDown] = 0xC7,
            [Key.CapsLock] = 0xD8
        },

        // The Alto's keyboard types through its keys (AltoKeyboard's typing): Return, BS, TAB, ESC and DEL.
        ["alto"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127
        },

        // The TI-99/4A's FCTN keys have codes from $81 (Ti99Typing): Tab AID, the Editor's tab, Esc CLEAR, Home BEGIN;
        // and F1 to F9 are FCTN with 1 to 9.
        ["ti99-4a"] = new()
        {
            [Key.F1] = 0x83,
            [Key.F2] = 0x84,
            [Key.F3] = 0x87,
            [Key.F4] = 0x82,
            [Key.F5] = 0x8E,
            [Key.F6] = 0x8C,
            [Key.F7] = 0x81,
            [Key.F8] = 0x86,
            [Key.F9] = 0x8F,
            [Key.Enter] = 13,
            [Key.Tab] = 0x81,
            [Key.Escape] = 0x82,
            [Key.Delete] = 0x83,
            [Key.Insert] = 0x84,
            [Key.Back] = 0x88,
            [Key.Left] = 0x88,
            [Key.Right] = 0x89,
            [Key.Down] = 0x8A,
            [Key.Up] = 0x8B,
            [Key.Home] = 0x8E
        },

        // The MSX's codes are its BIOS's, SELECT's 24 among them, and MsxTyping's from $81 for F1 to F10 and STOP.
        ["msx"] = new()
        {
            [Key.F1] = 0x81,
            [Key.F2] = 0x82,
            [Key.F3] = 0x83,
            [Key.F4] = 0x84,
            [Key.F5] = 0x85,
            [Key.F6] = 0x86,
            [Key.F7] = 0x87,
            [Key.F8] = 0x88,
            [Key.F9] = 0x89,
            [Key.F10] = 0x8A,
            [Key.F11] = 0x8C,
            [Key.F12] = 0x8D,
            [Key.PageDown] = 0x8F,
            [Key.PageUp] = 0x90,
            [Key.Pause] = 0x8B,
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127,
            [Key.Insert] = 18,
            [Key.Home] = 11,
            [Key.End] = 24,
            [Key.Right] = 28,
            [Key.Left] = 29,
            [Key.Up] = 30,
            [Key.Down] = 31
        },

        // The Spectrum's are SpectrumTyping's, whose keys without a character start at $80.
        ["spectrum"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Delete] = 8,
            [Key.Escape] = 3,
            [Key.Home] = 27,
            [Key.Tab] = 0x8B,
            [Key.Insert] = 0x88,
            [Key.End] = 0x81,
            [Key.Right] = 28,
            [Key.Left] = 29,
            [Key.Up] = 30,
            [Key.Down] = 31
        },

        // The ZX81's are Zx81Typing's: Insert GRAPHICS, or a ZX80's HOME, and Tab FUNCTION, which a ZX80 doesn't have.
        ["zx81"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Delete] = 8,
            [Key.Escape] = 3,
            [Key.Home] = 27,
            [Key.Tab] = 0x81,
            [Key.Insert] = 0x80,
            [Key.Right] = 28,
            [Key.Left] = 29,
            [Key.Up] = 30,
            [Key.Down] = 31
        },

        // The Jupiter Ace's are JupiterAceTyping's: Home DELETE LINE, End CAPS LOCK, Tab INVERSE VIDEO and Insert GRAPHICS.
        ["jupiterace"] = new()
        {
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Delete] = 8,
            [Key.Escape] = 3,
            [Key.Home] = 0x80,
            [Key.End] = 0x81,
            [Key.Tab] = 0x82,
            [Key.Insert] = 0x83,
            [Key.Right] = 28,
            [Key.Left] = 29,
            [Key.Up] = 30,
            [Key.Down] = 31
        },

        // The CPC's are CpcTyping's, whose keys without a character start at $80, function key 0.
        ["cpc"] = new()
        {
            [Key.F1] = 0x81,
            [Key.F2] = 0x82,
            [Key.F3] = 0x83,
            [Key.F4] = 0x84,
            [Key.F5] = 0x85,
            [Key.F6] = 0x86,
            [Key.F7] = 0x87,
            [Key.F8] = 0x88,
            [Key.F9] = 0x89,
            [Key.F10] = 0x80,
            [Key.Enter] = 13,
            [Key.Back] = 8,
            [Key.Tab] = 9,
            [Key.Escape] = 27,
            [Key.Delete] = 127,
            [Key.Insert] = 0x8A,
            [Key.Home] = 0x8B,
            [Key.End] = 0x8C,
            [Key.Right] = 28,
            [Key.Left] = 29,
            [Key.Up] = 30,
            [Key.Down] = 31
        },
    };

    /// <summary>
    ///  Gets the code a key types on a machine, for a key that types no character, or a control letter.
    /// </summary>
    /// <param name="machine">The launch's machine, such as <c>apple2</c>.</param>
    /// <param name="key">The key.</param>
    /// <param name="modifiers">The modifiers held.</param>
    /// <param name="model">The machine's model, as its state names it, or null when it isn't known.</param>
    /// <returns>The ASCII code, or null when the key types a character or nothing.</returns>
    internal static int? Code(string machine, Key key, KeyModifiers modifiers, string? model = null)
    {
        // Ctrl with Alt is AltGr on Windows layouts, which types a character, such as @ on a German keyboard, that
        // comes as text; only Ctrl alone makes a control letter, as the display panel has it.
        if ((modifiers & (KeyModifiers.Control | KeyModifiers.Alt)) == KeyModifiers.Control && key is >= Key.A and <= Key.Z)
        {
            // The Macintosh's shortcuts are Command's, so Ctrl is Command with the letter, for a key HeldKeys doesn't
            // know by its place.
            return key - Key.A + (machine is "mac128k" or "mac512k" or "macplus" or "macse" ? MacKeyboard.CommandA : 1);
        }

        // The Apple II's and III's other control characters, by the keys' places on a United States keyboard: Windows
        // gives no text for them.
        if (machine is "apple2" or "apple3")
        {
            int? control = (key, modifiers) switch
            {
                (Key.D2, KeyModifiers.Control | KeyModifiers.Shift) => 0,
                (Key.OemOpenBrackets, KeyModifiers.Control) => 27,
                (Key.OemPipe, KeyModifiers.Control) => 28,
                (Key.OemCloseBrackets, KeyModifiers.Control) => 29,
                (Key.D6, KeyModifiers.Control | KeyModifiers.Shift) => 30,
                (Key.OemMinus, KeyModifiers.Control | KeyModifiers.Shift) => 31,
                _ => null,
            };

            if (control is not null) { return control; }
        }

        // The Japanese keyboard's kana key with SHIFT, which spells kana in letters.
        if (machine == "msx" && key == Key.F12 && modifiers == KeyModifiers.Shift) { return 0x8E; }

        // The FS-A1ST's PAUSE key.
        if (machine == "msx" && model == "FS-A1ST" && key == Key.Pause && modifiers == KeyModifiers.Shift)
        {
            return 0x91;
        }

        return s_maps.TryGetValue(machine, out Dictionary<Key, int>? map) && map.TryGetValue(key, out int code) ? code : null;
    }
}