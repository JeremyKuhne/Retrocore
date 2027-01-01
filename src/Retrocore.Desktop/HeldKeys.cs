// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;

namespace Retrocore.Desktop;

/// <summary>
///  The Apple IIgs's, the Macintosh's, the Atari ST's, the IBM PC's, the PCjr's or the Tandy 1000's keys, or the
///  Alto's keyset's, the screen holds down: by a key of the host's while it is down, or, for Caps Lock, from one press to the next.
/// </summary>
/// <remarks>
///  <para>
///   The keys go by their place on the keyboard, as the display panel's <c>iigsKeys</c> have them, so that Open Apple
///   and Option, the Alt keys, work with any key and with the mouse. Caps Lock is a switch, as theirs is: each press
///   turns it over.
///  </para>
///  <para>
///   The Macintosh's Command is Ctrl, whose shortcuts are the host's own, and its Option either Alt; the Macintosh SE's
///   Control is Right Ctrl. A key that a model's keyboard doesn't have isn't held, so that the host's keypad types on
///   the Macintosh 128K and 512K, without theirs.
///  </para>
///  <para>
///   The Atari ST's keys, as the display panel's <c>stKeys</c> have them, are the host's by their place on a United
///   States keyboard. Either Alt is Alternate, Page Up Help and Page Down Undo. Its Caps Lock is a key like the others,
///   which TOS turns over.
///  </para>
///  <para>
///   The Tandy 1000's keys, as the display panel's <c>tandyKeys</c> have them, are the host's by their names. Its
///   keyboard has the backslash and the accent on the keypad's 7 and 2, where NUM LOCK makes them digits; End and the
///   Page keys are the keypad's 1, 9 and 3, Pause is BREAK and Scroll Lock HOLD.
///  </para>
///  <para>
///   The IBM PC's, as the panel's <c>pcKeys</c> have them, are the host's too. Only the 101-key keyboard of a PC XT of
///   1986 has cursor keys, Home, End, the Page keys, Ins and Del beside the keypad, and Pause. On the others the debug
///   host makes them the keypad's, where Num Lock makes them digits, and Pause Scroll Lock, which is Break with Ctrl.
///  </para>
///  <para>
///   The Alto's keyboard is typed, and its keyset's five keys are host keys that type nothing on it, as the display
///   panel's <c>altoKeys</c> have them: Home and the left, up, right and down arrows, from the left. In Maze War they turn
///   around, turn left, go forward, turn right and back up.
///  </para>
///  <para>
///   The MSX's keyboard is typed too. The CX5M's music keyboard is played by the host's while
///   <see cref="PlaysMusic"/> is on: Z to the slash are the white keys from the C below middle C, and Q to the right
///   bracket those from middle C, with the black ones in the rows above them, as the display panel's <c>musicKeys</c>
///   have them.
///  </para>
/// </remarks>
/// <param name="send">Presses or lets go of a key, by the code <see cref="MachineHost.HoldKey"/> takes.</param>
internal sealed class HeldKeys(Action<(byte Code, bool Down)> send)
{
    private static readonly Dictionary<PhysicalKey, byte> s_codes = new()
    {
        [PhysicalKey.A] = 0x00,
        [PhysicalKey.S] = 0x01,
        [PhysicalKey.D] = 0x02,
        [PhysicalKey.F] = 0x03,
        [PhysicalKey.H] = 0x04,
        [PhysicalKey.G] = 0x05,
        [PhysicalKey.Z] = 0x06,
        [PhysicalKey.X] = 0x07,
        [PhysicalKey.C] = 0x08,
        [PhysicalKey.V] = 0x09,
        [PhysicalKey.B] = 0x0B,
        [PhysicalKey.Q] = 0x0C,
        [PhysicalKey.W] = 0x0D,
        [PhysicalKey.E] = 0x0E,
        [PhysicalKey.R] = 0x0F,
        [PhysicalKey.Y] = 0x10,
        [PhysicalKey.T] = 0x11,
        [PhysicalKey.Digit1] = 0x12,
        [PhysicalKey.Digit2] = 0x13,
        [PhysicalKey.Digit3] = 0x14,
        [PhysicalKey.Digit4] = 0x15,
        [PhysicalKey.Digit6] = 0x16,
        [PhysicalKey.Digit5] = 0x17,
        [PhysicalKey.Equal] = 0x18,
        [PhysicalKey.Digit9] = 0x19,
        [PhysicalKey.Digit7] = 0x1A,
        [PhysicalKey.Minus] = 0x1B,
        [PhysicalKey.Digit8] = 0x1C,
        [PhysicalKey.Digit0] = 0x1D,
        [PhysicalKey.BracketRight] = 0x1E,
        [PhysicalKey.O] = 0x1F,
        [PhysicalKey.U] = 0x20,
        [PhysicalKey.BracketLeft] = 0x21,
        [PhysicalKey.I] = 0x22,
        [PhysicalKey.P] = 0x23,
        [PhysicalKey.Enter] = AdbKeyboard.Return,
        [PhysicalKey.L] = 0x25,
        [PhysicalKey.J] = 0x26,
        [PhysicalKey.Quote] = 0x27,
        [PhysicalKey.K] = 0x28,
        [PhysicalKey.Semicolon] = 0x29,
        [PhysicalKey.Backslash] = 0x2A,
        [PhysicalKey.Comma] = 0x2B,
        [PhysicalKey.Slash] = 0x2C,
        [PhysicalKey.N] = 0x2D,
        [PhysicalKey.M] = 0x2E,
        [PhysicalKey.Period] = 0x2F,
        [PhysicalKey.Tab] = 0x30,
        [PhysicalKey.Space] = AdbKeyboard.Space,
        [PhysicalKey.Backquote] = 0x32,
        [PhysicalKey.Backspace] = AdbKeyboard.Delete,
        [PhysicalKey.Delete] = AdbKeyboard.Delete,
        [PhysicalKey.Escape] = AdbKeyboard.Escape,
        [PhysicalKey.ControlLeft] = AdbKeyboard.Control,
        [PhysicalKey.ControlRight] = AdbKeyboard.Control,
        [PhysicalKey.AltLeft] = AdbKeyboard.Command,
        [PhysicalKey.AltRight] = AdbKeyboard.Option,
        [PhysicalKey.ShiftLeft] = AdbKeyboard.Shift,
        [PhysicalKey.ShiftRight] = AdbKeyboard.Shift,
        [PhysicalKey.ArrowLeft] = AdbKeyboard.LeftArrow,
        [PhysicalKey.ArrowRight] = AdbKeyboard.RightArrow,
        [PhysicalKey.ArrowDown] = AdbKeyboard.DownArrow,
        [PhysicalKey.ArrowUp] = AdbKeyboard.UpArrow,
        [PhysicalKey.NumPadDecimal] = 0x41,
        [PhysicalKey.NumPadMultiply] = 0x43,
        [PhysicalKey.NumPadAdd] = 0x45,
        [PhysicalKey.NumLock] = 0x47,
        [PhysicalKey.NumPadDivide] = 0x4B,
        [PhysicalKey.NumPadEnter] = 0x4C,
        [PhysicalKey.NumPadSubtract] = 0x4E,
        [PhysicalKey.NumPadEqual] = 0x51,
        [PhysicalKey.NumPad0] = 0x52,
        [PhysicalKey.NumPad1] = 0x53,
        [PhysicalKey.NumPad2] = 0x54,
        [PhysicalKey.NumPad3] = 0x55,
        [PhysicalKey.NumPad4] = 0x56,
        [PhysicalKey.NumPad5] = 0x57,
        [PhysicalKey.NumPad6] = 0x58,
        [PhysicalKey.NumPad7] = 0x59,
        [PhysicalKey.NumPad8] = 0x5B,
        [PhysicalKey.NumPad9] = 0x5C
    };

    // Where the Macintosh's keys are other ones.
    private static readonly Dictionary<PhysicalKey, byte> s_macintosh = new()
    {
        [PhysicalKey.ControlLeft] = AdbKeyboard.Command,
        [PhysicalKey.ControlRight] = AdbKeyboard.Command,
        [PhysicalKey.AltLeft] = AdbKeyboard.Option
    };

    private static readonly Dictionary<PhysicalKey, StKey> s_atariSt = new()
    {
        [PhysicalKey.Escape] = StKey.Escape,
        [PhysicalKey.Digit0] = StKey.D0,
        [PhysicalKey.Digit1] = StKey.D1,
        [PhysicalKey.Digit2] = StKey.D2,
        [PhysicalKey.Digit3] = StKey.D3,
        [PhysicalKey.Digit4] = StKey.D4,
        [PhysicalKey.Digit5] = StKey.D5,
        [PhysicalKey.Digit6] = StKey.D6,
        [PhysicalKey.Digit7] = StKey.D7,
        [PhysicalKey.Digit8] = StKey.D8,
        [PhysicalKey.Digit9] = StKey.D9,
        [PhysicalKey.Minus] = StKey.Minus,
        [PhysicalKey.Equal] = StKey.Equals,
        [PhysicalKey.Backspace] = StKey.Backspace,
        [PhysicalKey.Tab] = StKey.Tab,
        [PhysicalKey.A] = StKey.A,
        [PhysicalKey.B] = StKey.B,
        [PhysicalKey.C] = StKey.C,
        [PhysicalKey.D] = StKey.D,
        [PhysicalKey.E] = StKey.E,
        [PhysicalKey.F] = StKey.F,
        [PhysicalKey.G] = StKey.G,
        [PhysicalKey.H] = StKey.H,
        [PhysicalKey.I] = StKey.I,
        [PhysicalKey.J] = StKey.J,
        [PhysicalKey.K] = StKey.K,
        [PhysicalKey.L] = StKey.L,
        [PhysicalKey.M] = StKey.M,
        [PhysicalKey.N] = StKey.N,
        [PhysicalKey.O] = StKey.O,
        [PhysicalKey.P] = StKey.P,
        [PhysicalKey.Q] = StKey.Q,
        [PhysicalKey.R] = StKey.R,
        [PhysicalKey.S] = StKey.S,
        [PhysicalKey.T] = StKey.T,
        [PhysicalKey.U] = StKey.U,
        [PhysicalKey.V] = StKey.V,
        [PhysicalKey.W] = StKey.W,
        [PhysicalKey.X] = StKey.X,
        [PhysicalKey.Y] = StKey.Y,
        [PhysicalKey.Z] = StKey.Z,
        [PhysicalKey.BracketLeft] = StKey.LeftBracket,
        [PhysicalKey.BracketRight] = StKey.RightBracket,
        [PhysicalKey.Enter] = StKey.Return,
        [PhysicalKey.ControlLeft] = StKey.Control,
        [PhysicalKey.ControlRight] = StKey.Control,
        [PhysicalKey.Semicolon] = StKey.Semicolon,
        [PhysicalKey.Quote] = StKey.Apostrophe,
        [PhysicalKey.Backquote] = StKey.Backquote,
        [PhysicalKey.ShiftLeft] = StKey.LeftShift,
        [PhysicalKey.Backslash] = StKey.Backslash,
        [PhysicalKey.Comma] = StKey.Comma,
        [PhysicalKey.Period] = StKey.Period,
        [PhysicalKey.Slash] = StKey.Slash,
        [PhysicalKey.ShiftRight] = StKey.RightShift,
        [PhysicalKey.AltLeft] = StKey.Alternate,
        [PhysicalKey.AltRight] = StKey.Alternate,
        [PhysicalKey.Space] = StKey.Space,
        [PhysicalKey.CapsLock] = StKey.CapsLock,
        [PhysicalKey.F1] = StKey.F1,
        [PhysicalKey.F2] = StKey.F2,
        [PhysicalKey.F3] = StKey.F3,
        [PhysicalKey.F4] = StKey.F4,
        [PhysicalKey.F5] = StKey.F5,
        [PhysicalKey.F6] = StKey.F6,
        [PhysicalKey.F7] = StKey.F7,
        [PhysicalKey.F8] = StKey.F8,
        [PhysicalKey.F9] = StKey.F9,
        [PhysicalKey.F10] = StKey.F10,
        [PhysicalKey.Home] = StKey.Home,
        [PhysicalKey.ArrowUp] = StKey.Up,
        [PhysicalKey.ArrowLeft] = StKey.Left,
        [PhysicalKey.ArrowRight] = StKey.Right,
        [PhysicalKey.ArrowDown] = StKey.Down,
        [PhysicalKey.Insert] = StKey.Insert,
        [PhysicalKey.Delete] = StKey.Delete,
        [PhysicalKey.IntlBackslash] = StKey.International,
        [PhysicalKey.PageUp] = StKey.Help,
        [PhysicalKey.PageDown] = StKey.Undo,
        [PhysicalKey.NumPadParenLeft] = StKey.KeypadLeftParenthesis,
        [PhysicalKey.NumPadParenRight] = StKey.KeypadRightParenthesis,
        [PhysicalKey.NumPadDivide] = StKey.KeypadSlash,
        [PhysicalKey.NumPadMultiply] = StKey.KeypadMultiply,
        [PhysicalKey.NumPadSubtract] = StKey.KeypadMinus,
        [PhysicalKey.NumPadAdd] = StKey.KeypadPlus,
        [PhysicalKey.NumPadDecimal] = StKey.KeypadPeriod,
        [PhysicalKey.NumPadEnter] = StKey.KeypadEnter,
        [PhysicalKey.NumPad0] = StKey.Keypad0,
        [PhysicalKey.NumPad1] = StKey.Keypad1,
        [PhysicalKey.NumPad2] = StKey.Keypad2,
        [PhysicalKey.NumPad3] = StKey.Keypad3,
        [PhysicalKey.NumPad4] = StKey.Keypad4,
        [PhysicalKey.NumPad5] = StKey.Keypad5,
        [PhysicalKey.NumPad6] = StKey.Keypad6,
        [PhysicalKey.NumPad7] = StKey.Keypad7,
        [PhysicalKey.NumPad8] = StKey.Keypad8,
        [PhysicalKey.NumPad9] = StKey.Keypad9
    };

    private static readonly Dictionary<PhysicalKey, Tandy1000Key> s_tandy1000 = new()
    {
        [PhysicalKey.Escape] = Tandy1000Key.Escape,
        [PhysicalKey.Digit0] = Tandy1000Key.D0,
        [PhysicalKey.Digit1] = Tandy1000Key.D1,
        [PhysicalKey.Digit2] = Tandy1000Key.D2,
        [PhysicalKey.Digit3] = Tandy1000Key.D3,
        [PhysicalKey.Digit4] = Tandy1000Key.D4,
        [PhysicalKey.Digit5] = Tandy1000Key.D5,
        [PhysicalKey.Digit6] = Tandy1000Key.D6,
        [PhysicalKey.Digit7] = Tandy1000Key.D7,
        [PhysicalKey.Digit8] = Tandy1000Key.D8,
        [PhysicalKey.Digit9] = Tandy1000Key.D9,
        [PhysicalKey.Minus] = Tandy1000Key.Minus,
        [PhysicalKey.Equal] = Tandy1000Key.EqualSign,
        [PhysicalKey.Backspace] = Tandy1000Key.Backspace,
        [PhysicalKey.Tab] = Tandy1000Key.Tab,
        [PhysicalKey.A] = Tandy1000Key.A,
        [PhysicalKey.B] = Tandy1000Key.B,
        [PhysicalKey.C] = Tandy1000Key.C,
        [PhysicalKey.D] = Tandy1000Key.D,
        [PhysicalKey.E] = Tandy1000Key.E,
        [PhysicalKey.F] = Tandy1000Key.F,
        [PhysicalKey.G] = Tandy1000Key.G,
        [PhysicalKey.H] = Tandy1000Key.H,
        [PhysicalKey.I] = Tandy1000Key.I,
        [PhysicalKey.J] = Tandy1000Key.J,
        [PhysicalKey.K] = Tandy1000Key.K,
        [PhysicalKey.L] = Tandy1000Key.L,
        [PhysicalKey.M] = Tandy1000Key.M,
        [PhysicalKey.N] = Tandy1000Key.N,
        [PhysicalKey.O] = Tandy1000Key.O,
        [PhysicalKey.P] = Tandy1000Key.P,
        [PhysicalKey.Q] = Tandy1000Key.Q,
        [PhysicalKey.R] = Tandy1000Key.R,
        [PhysicalKey.S] = Tandy1000Key.S,
        [PhysicalKey.T] = Tandy1000Key.T,
        [PhysicalKey.U] = Tandy1000Key.U,
        [PhysicalKey.V] = Tandy1000Key.V,
        [PhysicalKey.W] = Tandy1000Key.W,
        [PhysicalKey.X] = Tandy1000Key.X,
        [PhysicalKey.Y] = Tandy1000Key.Y,
        [PhysicalKey.Z] = Tandy1000Key.Z,
        [PhysicalKey.BracketLeft] = Tandy1000Key.LeftBracket,
        [PhysicalKey.BracketRight] = Tandy1000Key.RightBracket,
        [PhysicalKey.Enter] = Tandy1000Key.Enter,
        [PhysicalKey.ControlLeft] = Tandy1000Key.Control,
        [PhysicalKey.ControlRight] = Tandy1000Key.Control,
        [PhysicalKey.Semicolon] = Tandy1000Key.Semicolon,
        [PhysicalKey.Quote] = Tandy1000Key.Quote,
        [PhysicalKey.Comma] = Tandy1000Key.Comma,
        [PhysicalKey.Period] = Tandy1000Key.Period,
        [PhysicalKey.Slash] = Tandy1000Key.Slash,
        [PhysicalKey.ShiftLeft] = Tandy1000Key.LeftShift,
        [PhysicalKey.ShiftRight] = Tandy1000Key.RightShift,
        [PhysicalKey.AltLeft] = Tandy1000Key.Alt,
        [PhysicalKey.AltRight] = Tandy1000Key.Alt,
        [PhysicalKey.Space] = Tandy1000Key.Space,
        [PhysicalKey.CapsLock] = Tandy1000Key.CapsLock,
        [PhysicalKey.F1] = Tandy1000Key.F1,
        [PhysicalKey.F2] = Tandy1000Key.F2,
        [PhysicalKey.F3] = Tandy1000Key.F3,
        [PhysicalKey.F4] = Tandy1000Key.F4,
        [PhysicalKey.F5] = Tandy1000Key.F5,
        [PhysicalKey.F6] = Tandy1000Key.F6,
        [PhysicalKey.F7] = Tandy1000Key.F7,
        [PhysicalKey.F8] = Tandy1000Key.F8,
        [PhysicalKey.F9] = Tandy1000Key.F9,
        [PhysicalKey.F10] = Tandy1000Key.F10,
        [PhysicalKey.F11] = Tandy1000Key.F11,
        [PhysicalKey.F12] = Tandy1000Key.F12,
        [PhysicalKey.NumLock] = Tandy1000Key.NumLock,
        [PhysicalKey.ScrollLock] = Tandy1000Key.Hold,
        [PhysicalKey.Pause] = Tandy1000Key.Break,
        [PhysicalKey.PrintScreen] = Tandy1000Key.Print,
        [PhysicalKey.Insert] = Tandy1000Key.Insert,
        [PhysicalKey.Delete] = Tandy1000Key.Delete,
        [PhysicalKey.Home] = Tandy1000Key.Home,
        [PhysicalKey.End] = Tandy1000Key.Keypad1,
        [PhysicalKey.PageUp] = Tandy1000Key.Keypad9,
        [PhysicalKey.PageDown] = Tandy1000Key.Keypad3,
        [PhysicalKey.ArrowUp] = Tandy1000Key.Up,
        [PhysicalKey.ArrowDown] = Tandy1000Key.Down,
        [PhysicalKey.ArrowLeft] = Tandy1000Key.Left,
        [PhysicalKey.ArrowRight] = Tandy1000Key.Right,
        [PhysicalKey.Backslash] = Tandy1000Key.Keypad7,
        [PhysicalKey.Backquote] = Tandy1000Key.Keypad2,
        [PhysicalKey.NumPad0] = Tandy1000Key.Keypad0,
        [PhysicalKey.NumPad1] = Tandy1000Key.Keypad1,
        [PhysicalKey.NumPad2] = Tandy1000Key.Keypad2,
        [PhysicalKey.NumPad3] = Tandy1000Key.Keypad3,
        [PhysicalKey.NumPad4] = Tandy1000Key.Keypad4,
        [PhysicalKey.NumPad5] = Tandy1000Key.Keypad5,
        [PhysicalKey.NumPad6] = Tandy1000Key.Keypad6,
        [PhysicalKey.NumPad7] = Tandy1000Key.Keypad7,
        [PhysicalKey.NumPad8] = Tandy1000Key.Keypad8,
        [PhysicalKey.NumPad9] = Tandy1000Key.Keypad9,
        [PhysicalKey.NumPadDecimal] = Tandy1000Key.KeypadPeriod,
        [PhysicalKey.NumPadEnter] = Tandy1000Key.KeypadEnter
    };

    private static readonly Dictionary<PhysicalKey, PcKey> s_ibmPc = new()
    {
        [PhysicalKey.Escape] = PcKey.Escape,
        [PhysicalKey.Digit0] = PcKey.D0,
        [PhysicalKey.Digit1] = PcKey.D1,
        [PhysicalKey.Digit2] = PcKey.D2,
        [PhysicalKey.Digit3] = PcKey.D3,
        [PhysicalKey.Digit4] = PcKey.D4,
        [PhysicalKey.Digit5] = PcKey.D5,
        [PhysicalKey.Digit6] = PcKey.D6,
        [PhysicalKey.Digit7] = PcKey.D7,
        [PhysicalKey.Digit8] = PcKey.D8,
        [PhysicalKey.Digit9] = PcKey.D9,
        [PhysicalKey.Minus] = PcKey.Minus,
        [PhysicalKey.Equal] = PcKey.Equals,
        [PhysicalKey.Backspace] = PcKey.Backspace,
        [PhysicalKey.Tab] = PcKey.Tab,
        [PhysicalKey.A] = PcKey.A,
        [PhysicalKey.B] = PcKey.B,
        [PhysicalKey.C] = PcKey.C,
        [PhysicalKey.D] = PcKey.D,
        [PhysicalKey.E] = PcKey.E,
        [PhysicalKey.F] = PcKey.F,
        [PhysicalKey.G] = PcKey.G,
        [PhysicalKey.H] = PcKey.H,
        [PhysicalKey.I] = PcKey.I,
        [PhysicalKey.J] = PcKey.J,
        [PhysicalKey.K] = PcKey.K,
        [PhysicalKey.L] = PcKey.L,
        [PhysicalKey.M] = PcKey.M,
        [PhysicalKey.N] = PcKey.N,
        [PhysicalKey.O] = PcKey.O,
        [PhysicalKey.P] = PcKey.P,
        [PhysicalKey.Q] = PcKey.Q,
        [PhysicalKey.R] = PcKey.R,
        [PhysicalKey.S] = PcKey.S,
        [PhysicalKey.T] = PcKey.T,
        [PhysicalKey.U] = PcKey.U,
        [PhysicalKey.V] = PcKey.V,
        [PhysicalKey.W] = PcKey.W,
        [PhysicalKey.X] = PcKey.X,
        [PhysicalKey.Y] = PcKey.Y,
        [PhysicalKey.Z] = PcKey.Z,
        [PhysicalKey.BracketLeft] = PcKey.LeftBracket,
        [PhysicalKey.BracketRight] = PcKey.RightBracket,
        [PhysicalKey.Enter] = PcKey.Enter,
        [PhysicalKey.ControlLeft] = PcKey.Control,
        [PhysicalKey.ControlRight] = PcKey.RightControl,
        [PhysicalKey.Semicolon] = PcKey.Semicolon,
        [PhysicalKey.Quote] = PcKey.Quote,
        [PhysicalKey.Comma] = PcKey.Comma,
        [PhysicalKey.Period] = PcKey.Period,
        [PhysicalKey.Slash] = PcKey.Slash,
        [PhysicalKey.ShiftLeft] = PcKey.LeftShift,
        [PhysicalKey.ShiftRight] = PcKey.RightShift,
        [PhysicalKey.AltLeft] = PcKey.Alt,
        [PhysicalKey.AltRight] = PcKey.RightAlt,
        [PhysicalKey.Space] = PcKey.Space,
        [PhysicalKey.CapsLock] = PcKey.CapsLock,
        [PhysicalKey.F1] = PcKey.F1,
        [PhysicalKey.F2] = PcKey.F2,
        [PhysicalKey.F3] = PcKey.F3,
        [PhysicalKey.F4] = PcKey.F4,
        [PhysicalKey.F5] = PcKey.F5,
        [PhysicalKey.F6] = PcKey.F6,
        [PhysicalKey.F7] = PcKey.F7,
        [PhysicalKey.F8] = PcKey.F8,
        [PhysicalKey.F9] = PcKey.F9,
        [PhysicalKey.F10] = PcKey.F10,
        [PhysicalKey.F11] = PcKey.F11,
        [PhysicalKey.F12] = PcKey.F12,
        [PhysicalKey.NumLock] = PcKey.NumLock,
        [PhysicalKey.ScrollLock] = PcKey.ScrollLock,
        [PhysicalKey.Pause] = PcKey.Pause,
        [PhysicalKey.PrintScreen] = PcKey.PrintScreenKey,
        [PhysicalKey.Insert] = PcKey.Insert,
        [PhysicalKey.Delete] = PcKey.Delete,
        [PhysicalKey.Home] = PcKey.Home,
        [PhysicalKey.End] = PcKey.End,
        [PhysicalKey.PageUp] = PcKey.PageUp,
        [PhysicalKey.PageDown] = PcKey.PageDown,
        [PhysicalKey.ArrowUp] = PcKey.Up,
        [PhysicalKey.ArrowDown] = PcKey.Down,
        [PhysicalKey.ArrowLeft] = PcKey.Left,
        [PhysicalKey.ArrowRight] = PcKey.Right,
        [PhysicalKey.Backslash] = PcKey.Backslash,
        [PhysicalKey.Backquote] = PcKey.Backquote,
        [PhysicalKey.NumPad0] = PcKey.Keypad0,
        [PhysicalKey.NumPad1] = PcKey.Keypad1,
        [PhysicalKey.NumPad2] = PcKey.Keypad2,
        [PhysicalKey.NumPad3] = PcKey.Keypad3,
        [PhysicalKey.NumPad4] = PcKey.Keypad4,
        [PhysicalKey.NumPad5] = PcKey.Keypad5,
        [PhysicalKey.NumPad6] = PcKey.Keypad6,
        [PhysicalKey.NumPad7] = PcKey.Keypad7,
        [PhysicalKey.NumPad8] = PcKey.Keypad8,
        [PhysicalKey.NumPad9] = PcKey.Keypad9,
        [PhysicalKey.NumPadSubtract] = PcKey.KeypadMinus,
        [PhysicalKey.NumPadAdd] = PcKey.KeypadPlus,
        [PhysicalKey.NumPadMultiply] = PcKey.PrintScreen,
        [PhysicalKey.NumPadDecimal] = PcKey.KeypadPeriod,
        [PhysicalKey.NumPadEnter] = PcKey.KeypadEnter,
        [PhysicalKey.NumPadDivide] = PcKey.KeypadSlash
    };

    private static readonly Dictionary<PhysicalKey, byte> s_altoKeyset = new()
    {
        [PhysicalKey.Home] = 0,
        [PhysicalKey.ArrowLeft] = 1,
        [PhysicalKey.ArrowUp] = 2,
        [PhysicalKey.ArrowRight] = 3,
        [PhysicalKey.ArrowDown] = 4
    };

    // The keys of the CX5M's music keyboard, 24 of which is middle C.
    private static readonly Dictionary<PhysicalKey, byte> s_music = new()
    {
        [PhysicalKey.Z] = 12,
        [PhysicalKey.S] = 13,
        [PhysicalKey.X] = 14,
        [PhysicalKey.D] = 15,
        [PhysicalKey.C] = 16,
        [PhysicalKey.V] = 17,
        [PhysicalKey.G] = 18,
        [PhysicalKey.B] = 19,
        [PhysicalKey.H] = 20,
        [PhysicalKey.N] = 21,
        [PhysicalKey.J] = 22,
        [PhysicalKey.M] = 23,
        [PhysicalKey.Comma] = 24,
        [PhysicalKey.L] = 25,
        [PhysicalKey.Period] = 26,
        [PhysicalKey.Semicolon] = 27,
        [PhysicalKey.Slash] = 28,
        [PhysicalKey.Q] = 24,
        [PhysicalKey.Digit2] = 25,
        [PhysicalKey.W] = 26,
        [PhysicalKey.Digit3] = 27,
        [PhysicalKey.E] = 28,
        [PhysicalKey.R] = 29,
        [PhysicalKey.Digit5] = 30,
        [PhysicalKey.T] = 31,
        [PhysicalKey.Digit6] = 32,
        [PhysicalKey.Y] = 33,
        [PhysicalKey.Digit7] = 34,
        [PhysicalKey.U] = 35,
        [PhysicalKey.I] = 36,
        [PhysicalKey.Digit9] = 37,
        [PhysicalKey.O] = 38,
        [PhysicalKey.Digit0] = 39,
        [PhysicalKey.P] = 40,
        [PhysicalKey.BracketLeft] = 41,
        [PhysicalKey.Equal] = 42,
        [PhysicalKey.BracketRight] = 43
    };

    private readonly Dictionary<PhysicalKey, byte> _down = [];
    private readonly HashSet<byte> _latched = [];
    private bool _capsLockDown;

    // F12 while it is down, whose repeats don't turn the music keys on and off.
    private bool _musicKeyDown;

    /// <summary>
    ///  Gets whether the host's keys play the CX5M's music keyboard, rather than type.
    /// </summary>
    internal bool PlaysMusic { get; private set; }

    /// <summary>
    ///  Turns playing the CX5M's music keyboard on or off, letting go of what is held.
    /// </summary>
    private void ToggleMusic()
    {
        ReleaseAll();
        PlaysMusic = !PlaysMusic;
    }

    /// <summary>
    ///  Presses a key of the host's keyboard on a CX5M, whose music keyboard the keys play between one F12 and the next.
    /// </summary>
    /// <param name="key">The host's key.</param>
    /// <param name="modifiers">
    ///  The modifiers down with it. With Ctrl or Alt a key is the computer's, such as Ctrl+C, CTRL+STOP.
    /// </param>
    /// <returns>Whether the key was for the music keyboard, rather than typed.</returns>
    internal bool PressMusic(PhysicalKey key, KeyModifiers modifiers)
    {
        if (key == PhysicalKey.F12 && modifiers == KeyModifiers.None)
        {
            if (!_musicKeyDown) { ToggleMusic(); }
            _musicKeyDown = true;
            return true;
        }

        // A note's repeats stay its own when Ctrl or Alt joins it.
        return _down.ContainsKey(key)
            || ((modifiers & (KeyModifiers.Control | KeyModifiers.Alt)) == KeyModifiers.None && Press(key, "msx"));
    }

    /// <summary>
    ///  Holds a key the host's keyboard has pressed; its repeats hold nothing more.
    /// </summary>
    /// <param name="key">The host's key.</param>
    /// <param name="machine">
    ///  The launch's machine, <c>apple2gs</c>, <c>atarist</c>, <c>ibmpc</c>, <c>pcjr</c>, <c>tandy1000</c>,
    ///  <c>alto</c>, <c>msx</c> or a Macintosh's such as <c>mac128k</c>.
    /// </param>
    /// <returns>Whether the machine has the key.</returns>
    internal bool Press(PhysicalKey key, string machine)
    {
        if (key == PhysicalKey.CapsLock && machine is not ("atarist" or "ibmpc" or "pcjr" or "tandy1000" or "alto" or "msx"))
        {
            if (_capsLockDown) { return true; }
            _capsLockDown = true;
            ToggleLatch(AdbKeyboard.CapsLock);
            return true;
        }

        if (machine == "msx" && !PlaysMusic) { return false; }
        if (_down.ContainsKey(key)) { return true; }
        if (Code(key, machine) is not { } code) { return false; }
        bool was = IsDown(code);
        _down[key] = code;
        if (!was) { send((code, Down: true)); }
        return true;
    }

    private static byte? Code(PhysicalKey key, string machine)
    {
        if (machine == "alto") { return s_altoKeyset.TryGetValue(key, out byte keyset) ? keyset : null; }
        if (machine == "msx") { return s_music.TryGetValue(key, out byte note) ? note : null; }
        if (machine == "atarist") { return s_atariSt.TryGetValue(key, out StKey st) ? (byte)st : null; }

        // F11 is the PCjr's Fn, and the keys that only a PC has are its own combinations (PcjrKeyboard).
        if (machine == "pcjr" && key == PhysicalKey.F11) { return (byte)PcjrKeyboard.FunctionKey; }
        if (machine is "ibmpc" or "pcjr") { return s_ibmPc.TryGetValue(key, out PcKey pc) ? (byte)pc : null; }
        if (machine == "tandy1000")
        {
            return s_tandy1000.TryGetValue(key, out Tandy1000Key tandy) ? (byte)tandy : null;
        }

        if (!s_codes.TryGetValue(key, out byte code)) { return null; }
        if (machine == "apple2gs" || (machine == "macse" && key == PhysicalKey.ControlRight)) { return code; }
        if (s_macintosh.TryGetValue(key, out byte other)) { return other; }

        // Only the Plus and the SE have the arrow keys and the keypad, and only the SE Escape.
        return code switch
        {
            AdbKeyboard.Escape => machine == "macse" ? code : null,
            >= AdbKeyboard.LeftArrow => machine is "macse" or "macplus" ? code : null,
            _ => code
        };
    }

    /// <summary>
    ///  Lets go of a key, unless another of the host's keys or a latch still holds it.
    /// </summary>
    /// <param name="key">The host's key.</param>
    /// <returns>Whether the key was held.</returns>
    internal bool Release(PhysicalKey key)
    {
        if (key == PhysicalKey.F12) { _musicKeyDown = false; }
        if (key == PhysicalKey.CapsLock && !_down.ContainsKey(key))
        {
            bool was = _capsLockDown;
            _capsLockDown = false;
            return was;
        }

        if (!_down.Remove(key, out byte code)) { return false; }
        if (!IsDown(code)) { send((code, Down: false)); }
        return true;
    }

    // Latches a key down, or lets go of its latch.
    private void ToggleLatch(byte code)
    {
        bool was = IsDown(code);
        if (!_latched.Remove(code)) { _latched.Add(code); }
        bool now = IsDown(code);
        if (now != was) { send((code, now)); }
    }

    /// <summary>
    ///  Gets whether a key is down, held or latched.
    /// </summary>
    /// <param name="code">The key's code.</param>
    /// <returns><see langword="true"/> while it is down.</returns>
    internal bool IsDown(byte code) => _latched.Contains(code) || _down.ContainsValue(code);

    /// <summary>
    ///  Lets go of the keys the host's keyboard holds, as when the screen loses it; the latched ones stay down.
    /// </summary>
    internal void ReleaseAll()
    {
        _musicKeyDown = false;
        _capsLockDown = false;
        foreach (PhysicalKey key in _down.Keys.ToArray()) { Release(key); }
    }

    /// <summary>
    ///  Forgets every key and latch, sending nothing, for another machine.
    /// </summary>
    internal void Clear()
    {
        PlaysMusic = false;
        _musicKeyDown = false;
        _down.Clear();
        _capsLockDown = false;
        _latched.Clear();
    }
}
