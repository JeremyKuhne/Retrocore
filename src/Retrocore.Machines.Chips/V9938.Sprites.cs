// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

// The sprites: mode 1, the TMS9918A's, in GRAPHIC 1, GRAPHIC 2 and MULTICOLOR, and mode 2, with eight to a line and a
// color for each of a sprite's lines, in GRAPHIC 3 to 7.
public partial class V9938
{
    private const int SpriteCount = 32;

    // A color table byte's bits, the first of which mode 1 has in the attributes.
    private const int EarlyClock = 0x80;
    private const int CancelPriority = 0x40;
    private const int IgnoreCollisions = 0x20;

    // What a collision's coordinates have added to them.
    private const int CollisionOffsetX = 12;
    private const int CollisionOffsetY = 8;

    // The sprites' colors in GRAPHIC 7, which the palette doesn't change (the data book's "Setting the Sprite Colors").
    private static readonly ushort[] s_graphic7SpriteColors =
    [
        Color(0, 0, 0), Color(0, 0, 2), Color(3, 0, 0), Color(3, 0, 2),
        Color(0, 3, 0), Color(0, 3, 2), Color(3, 3, 0), Color(3, 3, 2),
        Color(7, 4, 2), Color(0, 0, 7), Color(7, 0, 0), Color(7, 0, 7),
        Color(0, 7, 0), Color(0, 7, 7), Color(7, 7, 0), Color(7, 7, 7)
    ];

    // Draws the sprites on a picture line over it, and with updateStatus sets the sprites' flags.
    private void DrawSprites(V9938Mode mode, int line, Span<ushort> picture, bool updateStatus)
    {
        if ((_registers[8] & 0x02) != 0) { return; }

        bool mode2 = mode is not (V9938Mode.Graphic1 or V9938Mode.Graphic2 or V9938Mode.Multicolor);
        int table = ((_registers[11] << 15) | (_registers[5] << 7) | 0x7F) & AllBits;
        int patterns = (_registers[6] << 11) & AllBits;
        int size = (_registers[1] & 0x02) != 0 ? 16 : 8;
        int magnify = _registers[1] & 0x01;
        int limit = mode2 ? 8 : 4;
        int y = (line + _registers[23]) & 0xFF;

        // The colors of the dots the sprites so far cover, those of the sprite being drawn and of the ones after it
        // that share its priority, and whether a sprite that can collide has a dot there. A covered dot has bit 7 set.
        Span<byte> covered = stackalloc byte[256];
        Span<byte> group = stackalloc byte[256];
        Span<bool> solid = stackalloc bool[256];
        covered.Clear();
        group.Clear();
        solid.Clear();

        bool hasGroup = false;
        int onLine = 0;
        int number = 0;
        for (; number < SpriteCount; number++)
        {
            int entry = table & ((mode2 ? 0x1_FE00 : ~0x7F) | (number << 2));
            int top = ReadMemory(entry);
            if (top == (mode2 ? 216 : 208)) { break; }

            // A sprite shows from the line after its coordinate.
            int spriteLine = (y - top - 1) & 0xFF;
            if (spriteLine >= size << magnify) { continue; }
            if (++onLine > limit) { break; }

            spriteLine >>= magnify;
            int x = ReadMemory(entry + 1);
            int name = ReadMemory(entry + 2);
            if (size == 16) { name &= ~3; }

            // Mode 2's color table is the 512 bytes below the attributes: the same address with bit 9 clear.
            int attributes = ReadMemory(mode2 ? table & (0x1_FC00 | (number << 4) | spriteLine) : entry + 3);
            if (!mode2) { attributes &= ~(CancelPriority | IgnoreCollisions); }
            if ((attributes & EarlyClock) != 0) { x -= 32; }

            if ((attributes & CancelPriority) == 0)
            {
                Merge(covered, group);
                hasGroup = true;
            }
            else if (!hasGroup)
            {
                // A sprite without a priority of its own shows only on a line with an earlier one that has one.
                continue;
            }

            int color = attributes & 15;
            bool visible = color != 0 || IsColor0Solid;
            bool collides = visible && (attributes & (CancelPriority | IgnoreCollisions)) == 0;
            int address = patterns + (name << 3) + spriteLine;
            int pattern = ReadMemory(address) << 8;
            if (size == 16) { pattern |= ReadMemory(address + 16); }
            for (int dot = 0; dot < size << magnify; dot++)
            {
                int column = x + dot;
                if ((pattern & (0x8000 >> (dot >> magnify))) == 0 || column is < 0 or > 255) { continue; }
                if (visible) { group[column] |= (byte)(0x80 | color); }
                if (!collides) { continue; }
                if (solid[column] && updateStatus) { Collide(column, line, mode2); }
                solid[column] = true;
            }
        }

        Merge(covered, group);

        // Without a sprite too many the number is the last one looked at.
        if (updateStatus && !_tooManySprites)
        {
            _spriteNumber = Math.Min(number, SpriteCount - 1);
            _tooManySprites = onLine > limit;
        }

        for (int column = 0; column < 256; column++)
        {
            int color = covered[column] & 15;
            if (covered[column] == 0) { continue; }
            (picture[column * 2], picture[(column * 2) + 1]) = mode switch
            {
                // A sprite's dot covers two of GRAPHIC 5's, with a color of four for each.
                V9938Mode.Graphic5 => (_palette[color >> 2], _palette[color & 3]),
                V9938Mode.Graphic7 when !IsYjk => (s_graphic7SpriteColors[color], s_graphic7SpriteColors[color]),
                _ => (_palette[color], _palette[color])
            };
        }
    }

    // Puts a group's dots behind those already covered.
    private static void Merge(Span<byte> covered, Span<byte> group)
    {
        for (int column = 0; column < covered.Length; column++)
        {
            if (covered[column] == 0) { covered[column] = group[column]; }
        }

        group.Clear();
    }

    // Two sprites touch: in mode 2 status registers 3-6 have where, unless they serve the mouse or the light pen.
    private void Collide(int column, int line, bool mode2)
    {
        if (_collision) { return; }
        _collision = true;
        if (!mode2 || (_registers[8] & 0xC0) != 0) { return; }
        _collisionX = column + CollisionOffsetX;
        _collisionY = line + CollisionOffsetY;
    }
}
