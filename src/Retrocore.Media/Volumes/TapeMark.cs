// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The comment that says which machine's tape a recording of sound is, for one that has no file yet.
/// </summary>
/// <remarks>
///  <para>
///   Silence is the same for every machine. A WAV file can have a <c>LIST</c> chunk of type <c>INFO</c>, whose
///   <c>ICMT</c> is a comment, and programs that know none pass it over.
///  </para>
/// </remarks>
internal static class TapeMark
{
    private const int ChunkHeader = 8;

    /// <summary>
    ///  Makes a recording of nothing.
    /// </summary>
    /// <param name="tape">What it is of, as the volume's file system says.</param>
    /// <returns>The WAV file.</returns>
    internal static byte[] Blank(string tape)
    {
        const int Rate = 44_100;
        return Add(WaveFile.Create(0, Rate), tape);
    }

    /// <summary>
    ///  Gives a recording that says what tape it is of.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <param name="tape">What it is of.</param>
    /// <returns>The WAV file, which is the same one when it says so already.</returns>
    internal static byte[] Add(byte[] wave, string tape)
    {
        if (Is(wave, tape)) { return wave; }

        // The text ends in a zero, and a chunk has an even length.
        byte[] text = [.. Encoding.ASCII.GetBytes(Text(tape)), 0];
        if (text.Length % 2 != 0) { text = [.. text, 0]; }
        byte[] marked =
        [
            .. wave,
            .. new byte[wave.Length % 2],
            .. "LIST"u8, .. Length(4 + ChunkHeader + text.Length),
            .. "INFOICMT"u8, .. Length(text.Length),
            .. text
        ];

        BinaryPrimitives.WriteInt32LittleEndian(marked.AsSpan(4), marked.Length - ChunkHeader);
        return marked;
    }

    /// <summary>
    ///  Tells whether a recording says that it is of a tape.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <param name="tape">What it would be of.</param>
    /// <returns>Whether it does.</returns>
    internal static bool Is(ReadOnlySpan<byte> wave, string tape)
    {
        ReadOnlySpan<byte> text = Encoding.ASCII.GetBytes(Text(tape));
        for (int at = 12; at + ChunkHeader <= wave.Length;)
        {
            int size = (int)Math.Min(BinaryPrimitives.ReadUInt32LittleEndian(wave[(at + 4)..]), (uint)(wave.Length - at - ChunkHeader));
            ReadOnlySpan<byte> chunk = wave.Slice(at + ChunkHeader, size);
            if (wave[at..].StartsWith("LIST"u8) && chunk.StartsWith("INFO"u8) && chunk.IndexOf(text) >= 0)
            {
                return true;
            }


            at += ChunkHeader + size + (size & 1);
        }

        return false;
    }

    /// <summary>
    ///  Gives a recording with other sound, which says what tape it is of once it has none.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <param name="sound">The sound, in the file's format.</param>
    /// <param name="tape">What it is of.</param>
    /// <returns>The WAV file.</returns>
    internal static byte[] Image(byte[] wave, byte[] sound, string tape)
    {
        byte[] changed = WaveFile.Replace(wave, sound);
        return sound.Length == 0 ? Add(changed, tape) : changed;
    }

    private static string Text(string tape) => $"A {tape} made by Retrocore.";

    private static byte[] Length(int length)
    {
        byte[] bytes = new byte[4];
        BinaryPrimitives.WriteInt32LittleEndian(bytes, length);
        return bytes;
    }
}
