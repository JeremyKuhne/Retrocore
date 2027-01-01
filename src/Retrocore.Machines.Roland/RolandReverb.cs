// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Roland;

/// <summary>
///  The MT-32's digital reverb: three rooms and a delay that repeats from side to side.
/// </summary>
/// <remarks>
///  <para>
///   The module has a gate array, HG61H20R36F, that works through a program in a ROM of its own over 32 KB of memory.
///   That ROM's contents aren't available, so the program isn't run here. This does what it does instead, as measured
///   from its response to a sound: recordings of the Munt emulator, run as a separate program, were divided by what went
///   in, for every mode, time and level. Nothing here is from Munt's source, which is under the LGPL.
///  </para>
///  <para>
///   The rooms have M. R. Schroeder's classic form (<i>Natural Sounding Artificial Reverberation</i>, 1962): three
///   all-pass filters in a row, then three combs side by side with a low-pass filter in each. Each comb's delay is
///   heard at one place on the left and another on the right.
///  </para>
/// </remarks>
public sealed partial class RolandReverb
{
    private const float Pole = 0.375f;
    private const float DelayPole = 0.40625f;
    private const int MemoryLength = 1 << 15;

    private static readonly Room[] s_rooms =
    [
        new([994, 729, 78], [new(2040, 2616, 1595, 1), new(2752, 1263, 2648, 1), new(3629, 2390, 577, 2 / 3f)], 576, 0.34375f),
        new([1324, 809, 176], [new(2619, 3580, 2262, 1), new(3545, 2722, 4494, 1), new(4519, 5480, 3236, 2 / 3f)], 961, 0.28125f),
        new([969, 644, 157], [new(2259, 2376, 1253, 1), new(2839, 835, 2245, 1), new(3539, 1886, 118, 2 / 3f)], 117, 0),
    ];

    // How much of a comb's sound comes around again, by the time setting: the shortest comb's, and the others'.
    private static ReadOnlySpan<float> ShortestReturn => [0.25f, 0.45f, 0.6f, 0.7f, 0.75f, 0.8f, 0.9f, 0.95f];

    private static ReadOnlySpan<float> OtherReturn => [0.25f, 0.45f, 0.6f, 0.75f, 0.8f, 0.85f, 0.9f, 0.95f];

    private static ReadOnlySpan<byte> RoomLevels => [3, 6, 9, 12, 15, 21, 30, 42];

    private static ReadOnlySpan<byte> DelayLevels => [1, 3, 10, 16, 24, 32, 42, 62];

    private static ReadOnlySpan<short> DelayTimes => [801, 1249, 1921, 2977, 4513, 6945, 10561, 16001];

    private readonly Line[] _allPasses = [new(), new(), new()];
    private readonly Line[] _combs = [new(), new(), new()];
    private readonly Line _input = new();
    private readonly float[] _combLast = new float[3];
    private float _inputLast;
    private int _mode = -1;
    private int _time;
    private int _level;

    /// <summary>
    ///  Gets the left level of the last sample.
    /// </summary>
    public float Left { get; private set; }

    /// <summary>
    ///  Gets the right level of the last sample.
    /// </summary>
    public float Right { get; private set; }

    /// <summary>
    ///  Chooses the sound of the reverb.
    /// </summary>
    /// <param name="mode">The mode: 0 is a room, 1 a hall, 2 a plate, and 3 the delay.</param>
    /// <param name="time">The time, 0 to 7.</param>
    /// <param name="level">The level, 0 to 7.</param>
    public void Select(int mode, int time, int level)
    {
        mode &= 3;
        if (mode != _mode) { Clear(); }
        _mode = mode;
        _time = time & 7;
        _level = level & 7;
    }

    /// <summary>
    ///  Forgets every sound.
    /// </summary>
    public void Clear()
    {
        foreach (Line line in _allPasses) { line.Clear(); }
        foreach (Line line in _combs) { line.Clear(); }
        _input.Clear();
        Array.Clear(_combLast);
        _inputLast = 0;
        Left = Right = 0;
    }

    /// <summary>
    ///  Takes a sample and makes the next one.
    /// </summary>
    /// <param name="input">Both sides' levels together.</param>
    public void Sample(float input)
    {
        if (_mode == 3)
        {
            Repeat(input);
        }
        else if (_mode >= 0)
        {
            Fill(input, s_rooms[_mode]);
        }
    }

    private void Repeat(float input)
    {
        int delay = DelayTimes[_time];
        Line line = _combs[0];
        float back = line.Read(delay) * (_time < 6 ? 0.40625f : 0.375f);
        _combLast[0] = input - back + (DelayPole * _combLast[0]);
        line.Write(_combLast[0]);

        float level = DelayLevels[_level] / (_time == 0 ? 2048f : 1024f);
        Left = -level * line.Read(((delay + 3) / 2) + 1);
        Right = -level * line.Read(delay + 2);
    }

    private void Fill(float input, Room room)
    {
        // The input's filter, where there is one, comes on top of the combs'.
        float sound = _inputLast = input + (room.InputPole * _inputLast);
        for (int i = 0; i < _allPasses.Length; i++)
        {
            Line line = _allPasses[i];
            float late = line.Read(room.AllPasses[i]);
            float inside = sound - (0.5f * late);
            line.Write(inside);
            sound = late + (0.5f * inside);
        }

        _input.Write(sound);
        sound = _input.Read(room.Start + 1);

        float left = 0;
        float right = 0;
        for (int i = 0; i < _combs.Length; i++)
        {
            Line line = _combs[i];
            Comb comb = room.Combs[i];
            float gain = (i == 0 ? ShortestReturn : OtherReturn)[_time] * (1 - Pole);
            _combLast[i] = sound - (gain * line.Read(comb.Delay)) + (Pole * _combLast[i]);
            line.Write(_combLast[i]);

            left += comb.Level * line.Read(comb.Left - room.Start + 1);
            right += comb.Level * line.Read(comb.Right - room.Start + 1);
        }

        float level = RoomLevels[_level] / -512f;
        Left = left * level;
        Right = right * level;
    }
}
