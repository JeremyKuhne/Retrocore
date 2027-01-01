// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

// The codes of the 101-key keyboard, from "Keyboard Scan Codes" in the manual.
public sealed partial class PcKeyboard
{
    // Two shifts around a key's own two codes, with E0h before each, or Pause's six.
    private const int MostCodes = 6;

    private const byte SystemRequest = 0x54;

    // Ctrl and Num Lock going down and up, which was Pause on the first keyboard.
    private static readonly byte[] s_pause =
    [
        PauseStart,
        (byte)PcKey.Control,
        (byte)PcKey.NumLock,
        PauseStart,
        (byte)PcKey.Control | Up,
        (byte)PcKey.NumLock | Up
    ];

    private bool IsAltDown => _down[(int)PcKey.Alt] || _down[(int)PcKey.RightAlt];

    private bool IsControlDown => _down[(int)PcKey.Control] || _down[(int)PcKey.RightControl];

    private bool IsShiftDown => _down[(int)PcKey.LeftShift] || _down[(int)PcKey.RightShift];

    // Writes what a key sends, and returns how many codes that is.
    private int Codes(PcKey key, bool down, Span<byte> codes)
    {
        byte up = down ? (byte)0 : Up;
        byte code = (byte)((byte)key & ~Up);
        switch (key)
        {
            // All of Pause's codes come when it goes down.
            case PcKey.Pause when !down:
                return 0;
            case PcKey.Pause when IsControlDown:
                return Write(codes, Extended, (byte)PcKey.ScrollLock, Extended, (byte)PcKey.ScrollLock | Up);
            case PcKey.Pause:
                return Write(codes, s_pause);
            case PcKey.PrintScreenKey when IsAltDown:
                return Write(codes, (byte)(SystemRequest | up));
            case PcKey.PrintScreenKey when IsControlDown || IsShiftDown:
            case PcKey.RightControl:
            case PcKey.RightAlt:
            case PcKey.KeypadEnter:
                return Write(codes, Extended, (byte)(code | up));
            case PcKey.PrintScreenKey:
                return WithShifts(codes, code, down, [(byte)PcKey.LeftShift]);
            case <= PcKey.F12:
                return Write(codes, (byte)(code | up));
        }

        // These are the older keys without Shift and Num Lock. Shift is let go of for them, and with Num Lock a shift is
        // pressed, as it turns Num Lock around. A cursor key with both needs neither. The slash doesn't mind Num Lock.
        bool isNumLocked = _numLock && key != PcKey.KeypadSlash;
        if (IsShiftDown && !isNumLocked)
        {
            Span<byte> shifts = stackalloc byte[2];
            int count = 0;
            if (_down[(int)PcKey.LeftShift]) { shifts[count++] = (byte)PcKey.LeftShift | Up; }
            if (_down[(int)PcKey.RightShift]) { shifts[count++] = (byte)PcKey.RightShift | Up; }
            return WithShifts(codes, code, down, shifts[..count]);
        }

        return isNumLocked && !IsShiftDown
            ? WithShifts(codes, code, down, [(byte)PcKey.LeftShift])
            : Write(codes, Extended, (byte)(code | up));
    }

    // The shifts change before the key goes down, and back after it comes up.
    private static int WithShifts(Span<byte> codes, byte code, bool down, ReadOnlySpan<byte> shifts)
    {
        int count = down ? 0 : Write(codes, Extended, (byte)(code | Up));
        foreach (byte shift in shifts)
        {
            count += Write(codes[count..], Extended, (byte)(down ? shift : shift ^ Up));
        }

        return down ? count + Write(codes[count..], Extended, code) : count;
    }

    private static int Write(Span<byte> codes, params ReadOnlySpan<byte> values)
    {
        values.CopyTo(codes);
        return values.Length;
    }
}
