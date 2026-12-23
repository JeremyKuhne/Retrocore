// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Media.Trs80;

/// <summary>
///  The sound of a TRS-80 tape: the bytes of the recordings found in it, with where each is, and bytes made into sound.
/// </summary>
/// <remarks>
///  <para>
///   At 500 baud a bit is a cell of 2 ms that starts with a pulse, the clock, and a 1 has another halfway
///   (<c>CASSETTE_WRITE</c> in Level2.asm). Level I's cell is 4 ms, for 250 baud. The machine waits as long as it takes
///   for the next cell, so a pause between two bytes is no part of either. At the Model III's 1500 baud a bit is one
///   cycle, a short one for a 1 and one about twice as long for a 0, with a 0 before each byte after the leader and sync
///   byte (<c>DATAW</c> and <c>BITOUT</c> in Model3.asm). A byte is sent from its most significant bit.
///  </para>
///  <para>
///   A recording is found by its leader and sync byte, so nothing else in the sound is taken for one. Each speed is
///   looked for in the whole sound, as a tape can have recordings of more than one.
///  </para>
/// </remarks>
internal static class Trs80Sound
{
    /// <summary>
    ///  The samples a second of the sound that <see cref="Write"/> makes.
    /// </summary>
    internal const int SampleRate = 44100;

    /// <summary>
    ///  The most seconds of sound that a tape is made into.
    /// </summary>
    internal const int Longest = 45 * 60;

    private const double Cell = 1 / 500.0;
    private const double Level1Cell = 1 / 250.0;

    // The cycles of 1500 baud, whose halves are 380 and 768 T-states at 2.02752 MHz.
    private const double OneCycle = 2 * 380 / 2_027_520.0;
    private const double ZeroCycle = 2 * 768 / 2_027_520.0;

    // The Model III's ROM waits for 64 zero bits before it takes a sync byte, and 128 cycles of a leader at 1500 baud.
    private const int LeastLeader = 64;

    // The least bytes of a leader that a recording after another one has in a CAS image.
    private const int LaterLeader = 32;

    // In seconds. A longer silence ends a recording, whatever follows but another leader.
    private const double LongestPause = 0.3;

    /// <summary>
    ///  Finds the recordings in a sound.
    /// </summary>
    /// <param name="tape">The sound.</param>
    /// <returns>
    ///  The bytes as a <c>.cas</c> image has them; the frame that each starts at with the end of the last one after them;
    ///  and the byte that each part starts at, which has one
    ///  recording or more.
    /// </returns>
    internal static (byte[] Bytes, int[] Frames, int[] Starts) Read(WaveTape tape)
    {
        ulong[] levels = tape.Levels();
        List<int> pulses = Pulses(tape);
        List<SoundPart> found =
        [
            .. Runs(tape, pulses, Cell).SelectMany(Slow),
            .. Runs(tape, pulses, Level1Cell).SelectMany(Slow),
            .. Cycles(tape, levels, Edges(tape, levels, isRise: true)).SelectMany(Fast).Select(part => WithoutNoise(tape, part)),
            .. Cycles(tape, levels, Edges(tape, levels, isRise: false)).SelectMany(Fast).Select(part => WithoutNoise(tape, part))
        ];

        // A part that starts in another's leader is the same recording upside down, and one that starts later ends the
        // other, which took its sound for more bytes.
        List<SoundPart> parts = [];
        foreach (SoundPart part in found.OrderBy(part => part.From))
        {
            if (parts.Count != 0 && part.From < parts[^1].To)
            {
                SoundPart other = parts[^1];
                if (part.From <= other.Sync)
                {
                    if (part.Bytes.Count > other.Bytes.Count) { parts[^1] = part; }
                    continue;
                }

                // The pulses of a slower leader read as wrong start bits, which end a part of 1500 baud. So what starts
                // inside one is no recording but its own bytes, and is left out.
                if (other.Bytes[0] == Trs80TapeReader.FastLeader && part.Bytes[0] != Trs80TapeReader.FastLeader)
                {
                    continue;
                }

                // A last byte whose sound goes on into this part, by more than the cycle that its start can miss, is none.
                int kept = other.Frames.Count;
                while (other.Frames[kept - 1] >= part.From) { kept--; }
                int to = kept < other.Frames.Count ? other.Frames[kept] : other.To;
                if (to > part.From + (Cell * tape.SampleRate))
                {
                    kept--;
                    to = other.Frames[kept];
                }

                other.Bytes.RemoveRange(kept, other.Bytes.Count - kept);
                other.Frames.RemoveRange(kept, other.Frames.Count - kept);
                parts[^1] = other with { To = Math.Min(to, part.From) };
            }

            parts.Add(part);
        }

        int[] starts = new int[parts.Count];
        for (int index = 1; index < starts.Length; index++)
        {
            starts[index] = starts[index - 1] + parts[index - 1].Bytes.Count;
        }

        return
        (
            [.. parts.SelectMany(part => part.Bytes)],
            [.. parts.SelectMany(part => part.Frames), parts.Count == 0 ? 0 : parts[^1].To],
            starts
        );
    }

    private static bool IsHigh(ulong[] levels, int frame) => ((levels[frame >> 6] >> (frame & 63)) & 1) != 0;

    private static List<int> Edges(WaveTape tape, ulong[] levels, bool isRise)
    {
        List<int> edges = [];
        for (int frame = 1; frame < tape.Frames; frame++)
        {
            if (IsHigh(levels, frame) == isRise && IsHigh(levels, frame - 1) != isRise)
            {
                edges.Add(frame);
            }
        }

        return edges;
    }

    // Where the sound goes to either side by two fifths of the tape's level or more, but not again while it stays there.
    // The level is that of the loudest tenth of the fiftieths of a second within half a second, so that neither a few
    // clicks nor a pause between two bytes changes it. A pulse takes a quarter of a millisecond, and what stays there for
    // over a millisecond, as cycles of 1500 baud in a row can, is none.
    private static List<int> Pulses(WaveTape tape)
    {
        const double CutoffHertz = 500;
        const int BlocksPerSecond = 50;
        const double LongestPulse = 0.001;
        const double Threshold = 0.4;
        const int Least = 300;
        WaveFile file = tape.Read();
        int channel = tape.Channel;
        double keep = Math.Exp(-2 * Math.PI * CutoffHertz / tape.SampleRate);
        int length = Math.Max(1, tape.SampleRate / BlocksPerSecond);
        double[] blocks = new double[(tape.Frames / length) + 1];
        int first = tape.Frames == 0 ? 0 : file.Sample(0, channel);
        int last = first;
        double passed = 0;
        for (int frame = 0; frame < tape.Frames; frame++)
        {
            int sample = file.Sample(frame, channel);
            passed = keep * (passed + sample - last);
            last = sample;
            blocks[frame / length] = Math.Max(blocks[frame / length], Math.Abs(passed));
        }

        last = first;
        passed = 0;
        List<int> pulses = [];
        bool wasHigh = false;
        int start = 0;
        double least = 0;
        for (int frame = 0; frame < tape.Frames; frame++)
        {
            if (frame % length == 0)
            {
                int block = frame / length;
                double[] near = blocks[Math.Max(0, block - (BlocksPerSecond / 2))..Math.Min(blocks.Length, block + (BlocksPerSecond / 2) + 1)];
                Array.Sort(near);
                least = Math.Max(Least, near[near.Length - 1 - (near.Length / 10)] * Threshold);
            }

            int sample = file.Sample(frame, channel);
            passed = keep * (passed + sample - last);
            last = sample;
            bool isHigh = Math.Abs(passed) >= least;
            if (isHigh && !wasHigh)
            {
                pulses.Add(frame);
                start = frame;
            }
            else if (wasHigh && !isHigh && frame - start > LongestPulse * tape.SampleRate)
            {
                pulses.RemoveAt(pulses.Count - 1);
            }

            wasHigh = isHigh;
        }

        return pulses;
    }

    // The bits of pulses, as the ROM reads them: the first one after a bit is the next one's clock, whenever it comes.
    private static List<SoundBits> Runs(WaveTape tape, List<int> pulses, double cell)
    {
        double length = cell * tape.SampleRate;
        List<SoundBits> runs = [];
        List<(bool IsOne, int Frame, bool IsLate)> bits = [];
        int clock = -1;
        int last = -1;
        bool isOne = false;
        bool isLate = false;
        foreach (int pulse in pulses)
        {
            // What a pulse leaves behind it is no other one.
            if (last >= 0 && pulse - last < length / 4) { continue; }
            last = pulse;
            int since = pulse - clock;
            if (clock >= 0 && !isOne && since < length * 3 / 4)
            {
                isOne = true;
                continue;
            }

            if (clock >= 0)
            {
                bits.Add((isOne, clock, isLate));
                isLate = since > length * 3 / 2;
                if (since > LongestPause * tape.SampleRate)
                {
                    runs.Add(new(bits, clock + (int)length));
                    bits = [];
                }
            }

            clock = pulse;
            isOne = false;
        }

        if (clock >= 0)
        {
            bits.Add((isOne, clock, isLate));
            runs.Add(new(bits, Math.Min(tape.Frames, clock + (int)length)));
        }

        return runs;
    }

    // The bits of cycles that each start at an edge.
    private static List<SoundBits> Cycles(WaveTape tape, ulong[] levels, List<int> edges)
    {
        const double Threshold = (OneCycle + ZeroCycle) / 2;
        const double Longest = ZeroCycle * 1.5;
        double most = Longest * tape.SampleRate;
        List<SoundBits> runs = [];
        List<(bool IsOne, int Frame, bool IsLate)> bits = [];
        for (int index = 0; index < edges.Count; index++)
        {
            int edge = edges[index];
            int next = index + 1 < edges.Count ? edges[index + 1] : tape.Frames;
            double length = next - edge;
            bool isLong = length > most;
            if (isLong)
            {
                // The machine paused after this cycle, which its first half tells the length of.
                bool isHigh = IsHigh(levels, edge);
                int half = edge + 1;
                while (half < next && IsHigh(levels, half) == isHigh) { half++; }
                length = 2 * (half - edge);
            }

            bits.Add((length < Threshold * tape.SampleRate, edge, false));
            if (index + 1 == edges.Count || next - edge > LongestPause * tape.SampleRate)
            {
                runs.Add(new(bits, (int)Math.Min(next, edge + length)));
                bits = [];
            }
        }

        return runs;
    }

    // The recordings at 500 or 250 baud in a run: each from its leader's zeros on, up to those after a stop.
    private static IEnumerable<SoundPart> Slow(SoundBits run)
    {
        List<(int Leader, int Sync)> found = [];
        int zeros = 0;
        int late = -1;
        for (int sync = 0; sync + 8 <= run.Bits.Count; sync++)
        {
            if (run.Bits[sync].IsLate) { late = sync; }
            if (!run.Bits[sync].IsOne)
            {
                zeros++;
                continue;
            }

            // Zeros after a recording's start are another's leader only when there are as many as one has and a pause is
            // before them. Without one they are in line, and what reads the bytes tells a leader from a file's zeros.
            bool isLeader = zeros >= LeastLeader && run.ByteAt(sync) == Trs80TapeReader.Sync;
            if (isLeader && found.Count != 0)
            {
                isLeader = zeros >= LaterLeader * 8 && late >= sync - zeros - 8;
            }

            if (isLeader) { found.Add((sync - (zeros / 8 * 8), sync)); }
            zeros = 0;
        }

        for (int index = 0; index < found.Count; index++)
        {
            (int leader, int sync) = found[index];
            int end = index + 1 < found.Count ? found[index + 1].Leader : run.Bits.Count;
            List<byte> bytes = [];
            List<int> frames = [];
            Lead(run, bytes, frames, leader, sync, value: 0);
            int at = sync;
            for (; at + 8 <= end; at += 8)
            {
                bytes.Add(run.ByteAt(at));
                frames.Add(run.FrameAt(at));
            }

            yield return new(run.FrameAt(leader), run.FrameAt(sync), run.FrameAt(at), bytes, frames);
        }
    }

    // The recordings at 1500 baud in a run: each from its leader's first whole byte on, up to a byte without its 0.
    private static IEnumerable<SoundPart> Fast(SoundBits run)
    {
        int turns = 0;
        for (int bit = 1; bit + 7 <= run.Bits.Count; bit++)
        {
            turns = run.Bits[bit].IsOne != run.Bits[bit - 1].IsOne ? turns + 1 : 0;

            // The sync byte's first two bits are more of the leader's.
            int sync = bit - 1;
            if (turns < LeastLeader || run.ByteAt(sync) != Trs80TapeReader.FastSync) { continue; }
            List<byte> bytes = [];
            List<int> frames = [];

            // The first edge after a silence can go unseen, as the signal can rest on its side.
            int leader = sync - (turns / 8 * 8);
            Lead(run, bytes, frames, leader, sync, Trs80TapeReader.FastLeader);
            bytes.Add(Trs80TapeReader.FastSync);
            frames.Add(run.FrameAt(sync));
            int at = sync + 8;
            for (; at + 9 <= run.Bits.Count && !run.Bits[at].IsOne; at += 9)
            {
                bytes.Add(run.ByteAt(at + 1));
                frames.Add(run.FrameAt(at));
            }

            yield return new(run.FrameAt(leader), run.FrameAt(sync), run.FrameAt(at), bytes, frames);
            bit = at;
            turns = 0;
        }
    }

    // A 1500 baud recording without the few bytes that the noise after it can read as: those at its end that are at most a
    // quarter as loud as its sync byte. More of them are a recording that grows quiet.
    private static SoundPart WithoutNoise(WaveTape tape, SoundPart part)
    {
        const int Most = 8;
        const int Quiet = 4;
        WaveFile file = tape.Read();
        int channel = tape.Channel;
        int sync = part.Frames.IndexOf(part.Sync);
        int least = Loudness(file, sync) / Quiet;
        int kept = part.Bytes.Count;
        while (kept > sync + 1 && Loudness(file, kept - 1) <= least)
        {
            if (part.Bytes.Count - kept == Most) { return part; }
            kept--;
        }

        if (kept == part.Bytes.Count) { return part; }
        int to = part.Frames[kept];
        return part with { To = to, Bytes = part.Bytes[..kept], Frames = part.Frames[..kept] };

        // How far the second half of a byte's sound goes from its lowest to its highest. The first can have the cycle
        // that ends the recording.
        int Loudness(WaveFile file, int at)
        {
            int lowest = int.MaxValue;
            int highest = int.MinValue;
            int end = at + 1 < part.Frames.Count ? part.Frames[at + 1] : part.To;
            for (int frame = (part.Frames[at] + end) / 2; frame < end; frame++)
            {
                int sample = file.Sample(frame, channel);
                lowest = Math.Min(lowest, sample);
                highest = Math.Max(highest, sample);
            }

            return highest - lowest;
        }
    }

    // A leader's bytes, and more where the sound has fewer than a later recording's has in a CAS image.
    private static void Lead(SoundBits run, List<byte> bytes, List<int> frames, int leader, int sync, byte value)
    {
        for (int more = LaterLeader - ((sync - leader) / 8); more > 0; more--)
        {
            bytes.Add(value);
            frames.Add(run.FrameAt(leader));
        }

        for (int at = leader; at < sync; at += 8)
        {
            bytes.Add(value);
            frames.Add(run.FrameAt(at));
        }
    }

    /// <summary>
    ///  Says that a tape is not made into sound.
    /// </summary>
    /// <returns>The exception.</returns>
    internal static InvalidDataException TooLong() => new("The tape plays for more than 45 minutes, and a longer one is not written as sound.");

    /// <summary>
    ///  Makes a tape into the sound that the machine records: a 16-bit mono WAV file of <see cref="SampleRate"/>.
    /// </summary>
    /// <param name="tape">The bytes, as a <c>.cas</c> image has them.</param>
    /// <returns>The file.</returns>
    /// <exception cref="InvalidDataException">The bytes are no tape, or too long a one.</exception>
    internal static byte[] Write(byte[] tape)
    {
        const double Silence = 1;
        const short High = 20_000;
        List<(int Start, int Sync, int End, bool IsLevel1)> parts = Trs80TapeReader.Leaders(tape);
        if (parts.Count == 0) { throw new InvalidDataException("The image is no TRS-80 tape."); }

        // Where each level starts, in seconds.
        List<(double Time, short Level)> levels = [];
        double time = 0;
        foreach ((int start, int sync, int end, bool isLevel1) in parts)
        {
            time += Silence;
            if (time > Longest) { throw TooLong(); }
            bool isFast = tape[sync] == Trs80TapeReader.FastSync;
            for (int at = start; at < end; at++)
            {
                if (time > Longest) { throw TooLong(); }
                if (isFast)
                {
                    if (at > sync) { Cycle(isOne: false); }
                    for (int bit = 7; bit >= 0; bit--) { Cycle((tape[at] >> bit & 1) != 0); }
                    continue;
                }

                for (int bit = 7; bit >= 0; bit--)
                {
                    Pulse((tape[at] >> bit & 1) != 0, isLevel1 ? Level1Cell : Cell);
                }
            }

            // The ROM times the last bit by the edge after it.
            if (isFast) { Cycle(isOne: true); }
            levels.Add((time, 0));
        }

        time += Silence;
        byte[] wave = WaveFile.Create((long)(time * SampleRate), SampleRate);
        for (int index = 0; index < levels.Count; index++)
        {
            double end = index + 1 < levels.Count ? levels[index + 1].Time : time;
            for (long sample = Sample(levels[index].Time); sample < Sample(end); sample++)
            {
                WaveFile.Put(wave, sample, levels[index].Level);
            }
        }

        return wave;

        static long Sample(double time) => (long)(time * SampleRate);

        void Cycle(bool isOne)
        {
            double half = (isOne ? OneCycle : ZeroCycle) / 2;
            levels.Add((time, High));
            levels.Add((time + half, -High));
            time += half * 2;
        }

        // The ROM's pulse is high, then low, an eighth of a millisecond each.
        void Pulse(bool isOne, double cell)
        {
            const double Width = 0.000125;
            for (int pulse = 0; pulse < (isOne ? 2 : 1); pulse++)
            {
                double start = time + (pulse * cell / 2);
                levels.Add((start, High));
                levels.Add((start + Width, -High));
                levels.Add((start + (Width * 2), 0));
            }

            time += cell;
        }
    }
}
