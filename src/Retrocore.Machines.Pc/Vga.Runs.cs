// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Runtime.Intrinsics;

namespace Retrocore.Machines.Pc;

/// <content>Scanout between CRT controller transitions.</content>
public sealed partial class Vga
{
    private bool DrawRun(int count, int width)
    {
        int dots = count * width;
        if (dots > VgaFrame.MaximumWidth) { return false; }
        Span<int> target = _scanned.At(in _beam, dots);
        if (target.IsEmpty) { return false; }
        if (_crtc.IsBlank)
        {
            target.Clear();
            _output = 0;
            return true;
        }

        if ((_memory.Sequencer[1] & ScreenOff) != 0) { return false; }
        if (!_crtc.IsDisplaying || !IsPictureOn)
        {
            _scanned.Measure(in _beam, dots);
            _output = _attributes[Overscan];
            target.Fill(_dac.Look(_output));
            return true;
        }

        if (!Vector256.IsHardwareAccelerated || !BitConverter.IsLittleEndian || !IsSimpleSerializer) { return false; }
        int pixels = CharacterPixels;
        bool wide = (_attributes[AttributeMode] & WidePixel) != 0;
        (int characters, int panning) = PanningAt(_crtc);
        if (pixels == 9 ? panning < 8 : (panning & (wide ? 6 : 7)) != 0) { return false; }

        _scanned.Measure(in _beam, dots);
        int cell = _crtc.Cell + characters;
        bool doubleDots = width != pixels;
        if ((_memory.Graphics[6] & GraphicsMode) == 0)
        {
            _output = DrawTextRun(target, cell, width, pixels, doubleDots);
        }
        else
        {
            _output = wide
                ? DrawWideRun(target, cell, width, pixels, doubleDots)
                : DrawPlanarRun(target, cell, width, pixels, doubleDots);
        }

        return true;
    }

    private byte DrawTextRun(Span<int> target, int cell, int width, int pixels, bool doubleDots)
    {
        Vector256<int> bits = Vector256.Create(0x100, 0x80, 0x40, 0x20, 0x10, 8, 4, 2);
        byte output = 0;
        while (!target.IsEmpty)
        {
            uint planes = _memory.Fetch(_crtc.AddressAt(cell));
            (int shape, byte on, byte off) = Character(_crtc, planes, _crtc.IsCursorAt(cell));
            int fore = _dac.Look(on);
            int back = _dac.Look(off);
            Vector256<int> lit = Vector256.Equals(Vector256.Create(shape) & bits, bits);
            StoreDots(target, Vector256.ConditionalSelect(lit, Vector256.Create(fore), Vector256.Create(back)),
                pixels, doubleDots, (shape & 1) != 0 ? fore : back);

            output = (shape & 0x100) != 0 ? on : off;
            cell++;
            target = target[width..];
        }

        return output;
    }

    private byte DrawWideRun(Span<int> target, int cell, int width, int pixels, bool doubleDots)
    {
        int enable = _attributes[PlaneEnable] & 15;
        int ninth = _dac.Look(_outputs[0]);
        byte output = 0;
        while (!target.IsEmpty)
        {
            uint planes = _memory.Fetch(_crtc.AddressAt(cell++));
            output = WideColor(planes, enable);
            Vector128<int> colors = Vector128.Create(
                _dac.Look(output),
                _dac.Look(WideColor(planes >> 8, enable)),
                _dac.Look(WideColor(planes >> 16, enable)),
                _dac.Look(WideColor(planes >> 24, enable)));

            Vector256<int> dots = Vector256.Shuffle(colors.ToVector256Unsafe(), Vector256.Create(0, 0, 1, 1, 2, 2, 3, 3));
            StoreDots(target, dots, pixels, doubleDots, ninth);
            target = target[width..];
        }

        return output;
    }

    private byte DrawPlanarRun(Span<int> target, int cell, int width, int pixels, bool doubleDots)
    {
        int enable = _attributes[PlaneEnable] & 15;
        Span<int> colors = stackalloc int[16];
        for (int color = 0; color < colors.Length; color++) { colors[color] = _dac.Look(_outputs[color & enable]); }
        Vector256<int> low = Vector256.Create<int>(colors[..8]);
        Vector256<int> high = Vector256.Create<int>(colors[8..]);
        Vector256<int> seven = Vector256.Create(7);
        ulong indices = 0;
        while (!target.IsEmpty)
        {
            indices = PlanarPixels(_memory.Fetch(_crtc.AddressAt(cell++)));
            Vector128<ushort> words = Vector128.WidenLower(Vector128.CreateScalarUnsafe(indices).AsByte());
            Vector256<int> index = Vector256.WidenLower(words.ToVector256Unsafe()).AsInt32();
            Vector256<int> bank = Vector256.GreaterThan(index, seven);
            index &= seven;
            Vector256<int> dots = Vector256.ConditionalSelect(
                bank, Vector256.Shuffle(high, index), Vector256.Shuffle(low, index));

            StoreDots(target, dots, pixels, doubleDots, colors[0]);
            target = target[width..];
        }

        return _outputs[(int)indices & enable];
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private static void StoreDots(Span<int> target, Vector256<int> dots, int pixels, bool doubleDots, int ninth)
    {
        ref int start = ref MemoryMarshal.GetReference(target);
        if (doubleDots)
        {
            Vector256.Shuffle(dots, Vector256.Create(0, 0, 1, 1, 2, 2, 3, 3)).StoreUnsafe(ref start);
            Vector256.Shuffle(dots, Vector256.Create(4, 4, 5, 5, 6, 6, 7, 7)).StoreUnsafe(ref start, 8);
            if (pixels == 9) { target[16] = target[17] = ninth; }
        }
        else
        {
            dots.StoreUnsafe(ref start);
            if (pixels == 9) { target[8] = ninth; }
        }
    }
}
