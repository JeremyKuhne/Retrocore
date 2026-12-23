// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  The sound of a Color Computer tape: its bytes found in a recording, with where each is, and bytes made into sound.
/// </summary>
/// <remarks>
///  <para>
///   A bit is one cycle, of 2400 Hz for a 1 and 1200 Hz for a 0, and a byte is sent from its least significant bit
///   (<c>CASON</c> and <c>CBOUT</c> in ColorBasic.asm). The <c>$55</c> bytes of a leader fit at any even bit, so a
///   block's <c>$3C</c> sync byte after one says where its bytes begin. The machine stops the motor after a leader's
///   block and waits half a second for its speed before the next leader.
///  </para>
/// </remarks>
internal static class CocoSound
{
    private const int OneHertz = 2400;
    private const int ZeroHertz = 1200;

    // More $55 bytes in a row than end one block and start the next are a leader, which silence comes before.
    private const int LeaderRun = 32;

    /// <summary>
    ///  Finds the bytes in a recording.
    /// </summary>
    /// <param name="tape">The recording.</param>
    /// <returns>
    ///  The bytes as a <c>.cas</c> image has them, but for a block that lost some, which is <c>$FF</c> bytes; the frame that
    ///  each starts at with the end of the last one after them;
    ///  how far the waves of its blocks go to each side of their middle, and whether they are upside down, as some
    ///  recorders make them.
    /// </returns>
    internal static (byte[] Bytes, int[] Frames, int Volume, bool IsInverted) Read(WaveTape tape)
    {
        ulong[] levels = tape.Levels();
        (byte[] Bytes, int[] Frames, int Volume, int Good) upright = Read(tape, levels, isInverted: false);
        (byte[] Bytes, int[] Frames, int Volume, int Good) inverted = Read(tape, levels, isInverted: true);
        return inverted.Good > upright.Good
            ? (inverted.Bytes, inverted.Frames, inverted.Volume, true)
            : (upright.Bytes, upright.Frames, upright.Volume, false);
    }

    private static (byte[] Bytes, int[] Frames, int Volume, int Good) Read(WaveTape tape, ulong[] levels, bool isInverted)
    {
        (List<bool> bits, List<int> frames, List<int> sizes) = Bits(tape, levels, isInverted);
        List<byte> bytes = [];
        List<int> starts = [];
        int level = Level(bits, sizes);
        List<bool> loud = Loud(sizes, frames, tape.SampleRate, level);
        int good = 0;
        int at = 0;
        while (NextBlock(bits, at) is { } block)
        {
            // What is before the block, with its leader's bytes in line with it.
            int leader = block.Start;
            while (leader - 8 >= at && ByteAt(bits, leader - 8) == CocoTape.Leader) { leader -= 8; }
            Take(at + ((leader - at) % 8), leader, isLoose: true);
            Take(leader, block.Start);

            // One that lost some of its sound seems to go on into the next one.
            int end = block.End;
            if (block.IsGood)
            {
                // The wrong way up, a repeated pattern can look like blocks of nothing.
                if (block.End - block.Start > 32) { good++; }
            }
            else if (NextBlock(bits, block.Start + 8, isGood: true, before: end) is { } next)
            {
                end = next.Start - 8;
                while (end - 8 >= block.Start + 8 && ByteAt(bits, end - 8) == CocoTape.Leader)
                {
                    end -= 8;
                }

                // It is given as so many bytes of no block that a reader notes them.
                const int Noted = 32;
                for (int index = 0; index < Math.Max(Noted, (end - block.Start) / 8); index++)
                {
                    bytes.Add(0xFF);
                    starts.Add(frames[Math.Min(block.Start + (index * 8), end)]);
                }

                at = end;
                continue;
            }

            Take(block.Start, end);
            at = end;
        }

        Take(at, bits.Count, isLoose: true);
        starts.Add(starts.Count == 0 ? 0 : frames[Math.Min(at + ((bits.Count - at) / 8 * 8), bits.Count)]);
        return ([.. bytes], [.. starts], level / 2, good);

        void Take(int from, int to, bool isLoose = false)
        {
            for (; from + 8 <= to; from += 8)
            {
                // The noise in silence is nothing that was on the tape.
                if (isLoose && loud.IndexOf(item: false, from, 8) >= 0) { continue; }
                bytes.Add(ByteAt(bits, from));
                starts.Add(frames[from]);
            }
        }
    }

    // Each cycle as a bit, and the frame it starts at, with the end of the last one after them, and how far it goes
    // from its lowest to its highest. Silence is no bit, nor is a cycle that it stretches.
    private static (List<bool> Bits, List<int> Frames, List<int> Sizes) Bits(WaveTape tape, ulong[] levels, bool isInverted)
    {
        const double Longest = 2;
        double one = (double)tape.SampleRate / OneHertz;
        double zero = (double)tape.SampleRate / ZeroHertz;
        List<bool> bits = [];
        List<int> frames = [];
        List<int> sizes = [];
        WaveFile file = tape.Read();
        int lowest = 0;
        int highest = 0;
        int start = -1;
        int end = 0;
        bool was = isInverted;
        for (int frame = 0; frame < tape.Frames; frame++)
        {
            int sample = file.Sample(frame, tape.Channel);
            lowest = Math.Min(lowest, sample);
            highest = Math.Max(highest, sample);
            bool isHigh = ((levels[frame >> 6] >> (frame & 63)) & 1) != 0;
            bool isRise = isHigh != was && isHigh != isInverted;
            was = isHigh;
            if (!isRise) { continue; }
            int length = frame - start;
            if (start >= 0 && length < zero * Longest)
            {
                bits.Add(length < (one + zero) / 2);
                frames.Add(start);
                sizes.Add(highest - lowest);
                end = frame;
            }

            start = frame;
            lowest = sample;
            highest = sample;
        }

        frames.Add(end);
        return (bits, frames, sizes);
    }

    // How far a cycle of the tape goes from its lowest to its highest: the middle one of those in good blocks, or of all
    // when no block is good.
    private static int Level(List<bool> bits, List<int> sizes)
    {
        List<int> tapes = [];
        for (int at = 0; NextBlock(bits, at, isGood: true) is { } block; at = block.End)
        {
            tapes.AddRange(sizes[block.Start..block.End]);
        }

        if (tapes.Count == 0) { tapes.AddRange(sizes); }
        tapes.Sort();
        return tapes.Count == 0 ? 0 : tapes[tapes.Count / 2];
    }

    // Whether each cycle is at least two fifths as large as those within five seconds of it, and a fifth as large as the
    // tape's. A second's size is that of its fiftieth largest, or 0 with fewer, so that a few clicks do not count.
    private static List<bool> Loud(List<int> sizes, List<int> frames, int rate, int level)
    {
        const int Near = 5;
        const int Clicks = 50;
        const double Least = 0.4;
        const double LeastOfTape = 0.2;
        Dictionary<int, int> seconds = sizes
            .Select((size, index) => (Size: size, Second: frames[index] / rate))
            .GroupBy(cycle => cycle.Second, cycle => cycle.Size)
            .ToDictionary(second => second.Key, second => second.OrderDescending().ElementAtOrDefault(Clicks - 1));

        Dictionary<int, int> near = seconds.Keys.ToDictionary(
            second => second,
            second => Enumerable.Range(second - Near, (Near * 2) + 1).Max(each => seconds.GetValueOrDefault(each)));

        double least = level * LeastOfTape;
        return [.. sizes.Select((size, index) => size >= least && size >= near[frames[index] / rate] * Least)];
    }

    private static byte ByteAt(List<bool> bits, int at)
    {
        int value = 0;
        for (int bit = 0; bit < 8; bit++)
        {
            if (bits[at + bit]) { value |= 1 << bit; }
        }

        return (byte)value;
    }

    // The next block, from its sync byte to after its checksum, or null when no whole one starts before the place given.
    private static (int Start, int End, bool IsGood)? NextBlock(List<bool> bits, int at, bool isGood = false, int before = int.MaxValue)
    {
        int window = 0;
        for (int bit = at; bit < bits.Count && bit - 7 < before; bit++)
        {
            window = (window >> 1) | (bits[bit] ? 0x8000 : 0);
            if (window != ((CocoTape.Sync << 8) | CocoTape.Leader) || bit - at < 15) { continue; }
            int start = bit - 7;
            if (start + 32 > bits.Count) { return null; }
            byte type = ByteAt(bits, start + 8);
            int length = ByteAt(bits, start + 16);
            int end = start + 32 + (length * 8);
            if (type is not (CocoTape.NameBlock or CocoTape.DataBlock or CocoTape.EndBlock) || end > bits.Count)
            {
                continue;
            }

            int sum = type + length;
            for (int data = start + 24; data < end - 8; data += 8) { sum += ByteAt(bits, data); }
            bool isRight = (byte)sum == ByteAt(bits, end - 8);
            if (isRight || !isGood) { return (start, end, isRight); }
        }

        return null;
    }

    /// <summary>
    ///  Makes a tape into the sound that the machine records: a 16-bit mono WAV file of 44,100 samples a second.
    /// </summary>
    /// <param name="bytes">The bytes, as a <c>.cas</c> image has them.</param>
    /// <returns>The file.</returns>
    /// <exception cref="InvalidDataException">The tape is too long.</exception>
    internal static byte[] ToWave(ReadOnlySpan<byte> bytes)
    {
        const int Rate = 44100;
        const short High = 20_000;
        List<sbyte> samples = Write(bytes, Rate, isInverted: false, hasSilence: true);
        byte[] wave = WaveFile.Create(samples.Count, Rate);
        for (int sample = 0; sample < samples.Count; sample++)
        {
            WaveFile.Put(wave, sample, (short)(samples[sample] * High));
        }

        return wave;
    }

    /// <summary>
    ///  Makes bytes into the sound that the machine records.
    /// </summary>
    /// <param name="bytes">The bytes, as a <c>.cas</c> image has them.</param>
    /// <param name="rate">The samples a second.</param>
    /// <param name="isInverted">Whether the waves are upside down.</param>
    /// <param name="hasSilence">
    ///  Whether silence is before each leader and at the end, as on a tape, rather than none, as in a part of one.
    /// </param>
    /// <returns>A sample for each frame: 1 for high, -1 for low and 0 for silence.</returns>
    internal static List<sbyte> Write(ReadOnlySpan<byte> bytes, int rate, bool isInverted, bool hasSilence)
    {
        const double SilenceSeconds = 0.5;
        List<sbyte> samples = [];
        double time = 0;
        sbyte high = (sbyte)(isInverted ? -1 : 1);
        bool afterBlock = false;
        int at = 0;
        while (at < bytes.Length)
        {
            // The $55 straight after a block is its last byte, and the motor stops after that.
            int run = 0;
            while (at + run < bytes.Length && bytes[at + run] == CocoTape.Leader) { run++; }
            if (run > LeaderRun)
            {
                if (afterBlock)
                {
                    Byte(CocoTape.Leader);
                    run--;
                    at++;
                }

                Silence();
            }

            // The leader, and the block as it is, whose data can have as many $55 bytes: the sync byte, the type, the
            // length, the data and the checksum.
            int block = at + run;
            int end = block + 2 < bytes.Length ? Math.Min(block + bytes[block + 2] + 4, bytes.Length) : bytes.Length;
            for (; at < end; at++) { Byte(bytes[at]); }
            afterBlock = true;
        }

        Silence();
        return samples;

        void Byte(byte value)
        {
            for (int bit = 0; bit < 8; bit++)
            {
                double half = 0.5 / ((value >> bit & 1) != 0 ? OneHertz : ZeroHertz);
                Level(high, half);
                Level((sbyte)-high, half);
            }
        }

        void Level(sbyte level, double seconds)
        {
            time += seconds * rate;
            if (time > (double)Trs80Sound.Longest * rate) { throw Trs80Sound.TooLong(); }
            while (samples.Count < time) { samples.Add(level); }
        }

        void Silence()
        {
            if (!hasSilence) { return; }

            // A last half cycle ends the cycle before it.
            if (samples.Count != 0) { Level(high, 0.5 / OneHertz); }
            Level(0, SilenceSeconds);
        }
    }
}
