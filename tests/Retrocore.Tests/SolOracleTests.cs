// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using Retrocore.Machines;
using Retrocore.Machines.Sol;
using Retrocore.Media;
using SolOracleAssets = (string Mame, string SolosPath, string Font6574Path, string Font6575Path, string KeyboardPath);

namespace Retrocore.Tests;

/// <summary>
///  The Sol-20 against MAME's <c>sol20</c>: compares the rendered 576×208 dot matrix pixel-for-pixel against MAME
///  snapshots taken via <c>tools/SolOracle.lua</c>.
/// </summary>
[TestClass]
public class SolOracleTests
{
    private const double BootEndSeconds = 1.5;
    private const double PostSeconds = 0.5;
    private const double DumpEndSeconds = 5.5;
    private const string DumpInput = "DUMP C000 C00F\r,;gjpqy\r";

    /// <summary>
    ///  1.5 seconds from power-on, the boot prompt and blinking cursor match MAME dot for dot.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void BootPromptScreenMatchesMame()
    {
        SolOracleAssets assets = LocateOrSkip();
        PngImage expected = CaptureMame(assets, BootEndSeconds, post: null, PostSeconds);

        SolMachine machine = CreateMachine(File.ReadAllBytes(assets.SolosPath), File.ReadAllBytes(assets.Font6574Path));
        RunToFirstFrameAtOrAfter(machine, BootEndSeconds);
        AssertScreenMatches(machine, expected);
    }

    /// <summary>
    ///  Posting a <c>DUMP C000 C00F</c> command followed by all seven descender glyphs (<c>,;gjpqy</c>) matches MAME
    ///  dot for dot after 5.5 emulated seconds.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void DumpAndDescendersScreenMatchesMame()
    {
        SolOracleAssets assets = LocateOrSkip();
        PngImage expected = CaptureMame(assets, DumpEndSeconds, DumpInput, PostSeconds);

        SolMachine machine = CreateMachine(File.ReadAllBytes(assets.SolosPath), File.ReadAllBytes(assets.Font6574Path));
        RunToFirstFrameAtOrAfter(machine, PostSeconds);

        IKeyboard keyboard = machine;
        foreach (char ch in "DUMP C000 C00F\r")
        {
            keyboard.Type(ch).Should().BeTrue($"character '{ch}' should type");
        }

        // Wait for DUMP to finish (its HBOUT polls CharacterIn for SPACE/MODE between bytes) before typing the next line.
        RunToFirstFrameAtOrAfter(machine, 1.5);
        foreach (char ch in ",;gjpqy\r")
        {
            keyboard.Type(ch).Should().BeTrue($"character '{ch}' should type");
        }

        RunToFirstFrameAtOrAfter(machine, DumpEndSeconds);
        AssertScreenMatches(machine, expected);
    }

    /// <summary>
    ///  Records a small machine-code program via SOLOS <c>SAVE</c> on <see cref="SolMachine"/> to a <c>.wav</c> file,
    ///  loads and executes it via <c>XEQ</c> in MAME <c>sol20</c>, and verifies the program's output marker appears on
    ///  MAME's screen.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void SolCassetteWaveLoadsAndRunsInMame()
    {
        SolOracleAssets assets = LocateOrSkip();

        // Program at $0200: writes 'M','A','M','E' into display RAM ($CC00-$CC03) and returns to SOLOS.
        byte[] program =
        [
            0x21, 0x00, 0xCC,       // LXI H,$CC00
            0x36, (byte)'M',        // MVI M,'M'
            0x23,                   // INX H
            0x36, (byte)'A',        // MVI M,'A'
            0x23,                   // INX H
            0x36, (byte)'M',        // MVI M,'M'
            0x23,                   // INX H
            0x36, (byte)'E',        // MVI M,'E'
            0xC9,                   // RET
        ];

        SolMachine writer = CreateMachine(File.ReadAllBytes(assets.SolosPath), File.ReadAllBytes(assets.Font6574Path));
        RunToFirstFrameAtOrAfter(writer, 0.5);
        IMemoryInspection mem = writer;
        for (int index = 0; index < program.Length; index++)
        {
            mem.Poke((uint)(0x0200 + index), program[index]);
        }

        writer.Cassette1.Record("sol-to-mame.wav");
        IKeyboard kb = writer;
        foreach (char ch in "SET XEQ 0200\r")
        {
            kb.Type(ch).Should().BeTrue();
        }

        RunToFirstFrameAtOrAfter(writer, 1.5);
        foreach (char ch in "SAVE T1/1 0200 020E\r")
        {
            kb.Type(ch).Should().BeTrue();
        }

        RunToFirstFrameAtOrAfter(writer, 10.5);
        LevelTape recorded = writer.Cassette1.Eject() ?? throw new InvalidOperationException("No tape recorded.");
        byte[] wav = recorded.ToWave();

        string work = Directory.CreateTempSubdirectory("retrocore-sol-mame-load").FullName;
        try
        {
            string wavPath = Path.Join(work, "sol-to-mame.wav");
            File.WriteAllBytes(wavPath, wav);

            string lua = """
                local cass = manager.machine.cassettes[":cassette"]
                local posted = false
                local done = false
                sub = emu.add_machine_frame_notifier(function()
                  if not posted and manager.machine.time >= emu.attotime.from_double(0.5) then
                    posted = true
                    cass:seek(0, "set")
                    cass:play()
                    manager.machine.natkeyboard:post("XEQ T1/1\r")
                  end
                  if not done and manager.machine.time >= emu.attotime.from_double(12.0) then
                    done = true
                    local cpu = manager.machine.devices[":maincpu"]
                    local sp = cpu.spaces["program"]
                    local out = ""
                    for i = 0, 3 do
                      out = out .. string.char(sp:read_u8(0xCC00 + i) & 0x7F)
                    end
                    print("SOL_MARKER=" .. out)
                    manager.machine:exit()
                  end
                end)
                """;

            string output = RunMameWithTape(assets, wavPath, lua, secondsToRun: 20);
            output.Should().Contain("SOL_MARKER=MAME");
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    /// <summary>
    ///  Has MAME <c>sol20</c> record a small machine-code program via SOLOS <c>SAVE</c> to a <c>.wav</c> file, plays
    ///  that file back on <see cref="SolMachine"/> via SOLOS <c>XEQ</c>, and verifies <see cref="SolMachine"/> loads
    ///  and executes it cleanly.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void MameCassetteWaveLoadsAndRunsInSolMachine()
    {
        SolOracleAssets assets = LocateOrSkip();

        string work = Directory.CreateTempSubdirectory("retrocore-sol-mame-save").FullName;
        try
        {
            string wavPath = Path.Join(work, "mame-to-sol.wav");
            // Seed a valid empty 44.1 kHz WAV file so MAME attaches it as writable tape media.
            File.WriteAllBytes(wavPath, WaveFile.Create(44_100 * 12, 44_100));

            string lua = """
                local cass = manager.machine.cassettes[":cassette"]
                local stage = 0
                sub = emu.add_machine_frame_notifier(function()
                  local t = manager.machine.time
                  if stage == 0 and t >= emu.attotime.from_double(0.5) then
                    stage = 1
                    local cpu = manager.machine.devices[":maincpu"]
                    local sp = cpu.spaces["program"]
                    local bytes = { 0x21, 0x00, 0xCC, 0x36, 0x4F, 0x23, 0x36, 0x4B, 0xC9 }
                    for i, b in ipairs(bytes) do
                      sp:write_u8(0x0200 + i - 1, b)
                    end
                    manager.machine.natkeyboard:post("SET XEQ 0200\r")
                  elseif stage == 1 and t >= emu.attotime.from_double(1.5) then
                    stage = 2
                    cass:seek(0, "set")
                    cass:record()
                    manager.machine.natkeyboard:post("SAVE M1/1 0200 0208\r")
                  elseif stage == 2 and t >= emu.attotime.from_double(11.0) then
                    stage = 3
                    cass:stop()
                    manager.machine:exit()
                  end
                end)
                """;

            RunMameWithTape(assets, wavPath, lua, secondsToRun: 20);
            byte[] mameWav = File.ReadAllBytes(wavPath);
            mameWav.Length.Should().BeGreaterThan(1000);

            SolMachine reader = CreateMachine(File.ReadAllBytes(assets.SolosPath), File.ReadAllBytes(assets.Font6574Path));
            RunToFirstFrameAtOrAfter(reader, 0.5);
            reader.Cassette1.PlayWave(mameWav, "mame-to-sol.wav");

            IKeyboard kb = reader;
            foreach (char ch in "XEQ M1/1\r")
            {
                kb.Type(ch).Should().BeTrue();
            }

            RunToFirstFrameAtOrAfter(reader, 12.0);
            reader.Bus.Peek(0xCC00).Should().Be((byte)'O');
            reader.Bus.Peek(0xCC01).Should().Be((byte)'K');
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    private static void RunToFirstFrameAtOrAfter(SolMachine machine, double seconds)
    {
        ulong targetFrames = (ulong)Math.Ceiling((seconds * SolTiming.CrystalRate.Hertz) / SolTiming.DotsPerFrame);
        ulong targetDots = (targetFrames * SolTiming.DotsPerFrame) + (SolTiming.ActiveHeight * SolTiming.DotsPerLine);
        while (machine.Display.TotalDots < targetDots)
        {
            ulong remainingDots = targetDots - machine.Display.TotalDots;
            ulong cycles = Math.Max(1UL, (remainingDots + SolTiming.DotsPerCpuCycle - 1) / SolTiming.DotsPerCpuCycle);
            machine.Run(cycles);
        }
    }

    private static SolMachine CreateMachine(byte[] solos, byte[] font6574) =>
        new(
            new SolConfiguration
            {
                Model = SolModel.Sol20,
                Cursor = SolCursorMode.Blinking,
            },
            new SolRoms
            {
                Personality = solos,
                CharacterGenerator = font6574,
            });

    private static void AssertScreenMatches(SolMachine machine, PngImage expected)
    {
        expected.Width.Should().Be(SolTiming.ActiveWidth);
        expected.Height.Should().Be(SolTiming.ActiveHeight);

        byte[] pixels = new byte[SolTiming.ActiveWidth * SolTiming.ActiveHeight * 4];
        byte[] scannedPixels = new byte[pixels.Length];
        machine.Display.Render(pixels, scanned: false);
        machine.Display.Render(scannedPixels, scanned: true);
        scannedPixels.SequenceEqual(pixels).Should().BeTrue("the scanned frame at rest should match the immediate frame");

        int litCount = 0;
        int differences = 0;
        string firstDifference = string.Empty;

        for (int y = 0; y < SolTiming.ActiveHeight; y++)
        {
            for (int x = 0; x < SolTiming.ActiveWidth; x++)
            {
                int offset = ((y * SolTiming.ActiveWidth) + x) * 4;
                bool expectedLit = expected[x, y] != 0;
                bool actualLit = pixels[offset] > 0x80;
                if (actualLit)
                {
                    litCount++;
                }

                if (expectedLit != actualLit)
                {
                    if (differences == 0)
                    {
                        firstDifference = $"({x},{y}) expected={(expectedLit ? 1 : 0)} actual={(actualLit ? 1 : 0)}";
                    }

                    differences++;
                }
            }
        }

        litCount.Should().BeGreaterThan(0, "the Sol-20 screen should contain lit dots");
        differences.Should().Be(0, $"screen should match MAME dot for dot; first diff at {firstDifference}");
    }

    private static SolOracleAssets LocateOrSkip()
    {
        string mame = Environment.GetEnvironmentVariable("RETROCORE_MAME")
            ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

        string? romFolder = Environment.GetEnvironmentVariable("RETROCORE_SOL_ROMS");
        if (!File.Exists(mame) || string.IsNullOrWhiteSpace(romFolder) || !Directory.Exists(romFolder))
        {
            Assert.Inconclusive("MAME or RETROCORE_SOL_ROMS is missing.");
        }

        string? solosPath = ResolveRomFile(romFolder, "solos.bin");
        string? font6574Path = ResolveRomFile(romFolder, "6574.bin");
        string? font6575Path = ResolveRomFile(romFolder, "6575.bin");
        string? keyboardPath = ResolveRomFile(romFolder, "keyboard.bin")
            ?? ResolveRomFile(romFolder, "8574.u18");

        if (solosPath is null || font6574Path is null || font6575Path is null || keyboardPath is null)
        {
            Assert.Inconclusive("One or more Sol-20 ROM files (solos.bin, 6574.bin, 6575.bin, keyboard.bin) are missing.");
        }

        return new(mame, solosPath, font6574Path, font6575Path, keyboardPath);
    }

    private static string? ResolveRomFile(string romFolder, string fileName)
    {
        string flat = Path.Join(romFolder, fileName);
        if (File.Exists(flat))
        {
            return flat;
        }

        string nested = Path.Join(romFolder, "sol20", fileName);
        return File.Exists(nested) ? nested : null;
    }

    private static PngImage CaptureMame(
        SolOracleAssets assets,
        double seconds,
        string? post,
        double postSeconds)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-sol-mame").FullName;
        try
        {
            string romRoot = Path.Join(work, "roms");
            string sol20Dir = Path.Join(romRoot, "sol20");
            string snapDir = Path.Join(work, "snap");
            Directory.CreateDirectory(sol20Dir);
            Directory.CreateDirectory(snapDir);

            File.Copy(assets.SolosPath, Path.Join(sol20Dir, "solos.bin"));
            File.Copy(assets.Font6574Path, Path.Join(sol20Dir, "6574.bin"));
            File.Copy(assets.Font6575Path, Path.Join(sol20Dir, "6575.bin"));
            File.Copy(assets.KeyboardPath, Path.Join(sol20Dir, "8574.u18"));

            ProcessStartInfo start = new(assets.Mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true,
            };

            string[] arguments =
            [
                "sol20",
                "-rompath", romRoot,
                "-snapshot_directory", snapDir,
                "-cfg_directory", work,
                "-nvram_directory", work,
                "-video", "none",
                "-sound", "none",
                "-nothrottle",
                "-skip_gameinfo",
                "-autoboot_script", PetOracleTests.FindTool("SolOracle.lua"),
                "-autoboot_delay", "0",
                "-seconds_to_run", ((int)Math.Ceiling(seconds) + 5).ToString(CultureInfo.InvariantCulture),
            ];

            foreach (string argument in arguments)
            {
                start.ArgumentList.Add(argument);
            }

            start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
            if (!string.IsNullOrEmpty(post))
            {
                start.Environment["RETRO_POST"] = post;
                start.Environment["RETRO_POST_TIME"] = postSeconds.ToString(CultureInfo.InvariantCulture);
            }

            PetOracleTests.RunToExit(start);
            string snapshot = Path.Join(snapDir, "sol20", "0000.png");
            File.Exists(snapshot).Should().BeTrue("SolOracle.lua should capture a snapshot");
            return PngImage.Load(snapshot);
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    private static string RunMameWithTape(
        SolOracleAssets assets,
        string wavPath,
        string luaScript,
        int secondsToRun)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-sol-mame-tape").FullName;
        try
        {
            string romRoot = Path.Join(work, "roms");
            string sol20Dir = Path.Join(romRoot, "sol20");
            Directory.CreateDirectory(sol20Dir);

            File.Copy(assets.SolosPath, Path.Join(sol20Dir, "solos.bin"));
            File.Copy(assets.Font6574Path, Path.Join(sol20Dir, "6574.bin"));
            File.Copy(assets.Font6575Path, Path.Join(sol20Dir, "6575.bin"));
            File.Copy(assets.KeyboardPath, Path.Join(sol20Dir, "8574.u18"));

            string luaPath = Path.Join(work, "tape.lua");
            File.WriteAllText(luaPath, luaScript);

            ProcessStartInfo start = new(assets.Mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true,
            };

            string[] arguments =
            [
                "sol20",
                "-rompath", romRoot,
                "-cass1", wavPath,
                "-cfg_directory", work,
                "-nvram_directory", work,
                "-video", "none",
                "-sound", "none",
                "-nothrottle",
                "-skip_gameinfo",
                "-autoboot_script", luaPath,
                "-autoboot_delay", "0",
                "-seconds_to_run", secondsToRun.ToString(CultureInfo.InvariantCulture),
            ];

            foreach (string argument in arguments)
            {
                start.ArgumentList.Add(argument);
            }

            using Process process = Process.Start(start)
                ?? throw new InvalidOperationException("Failed to start MAME.");

            try
            {
                Task<string> stdoutTask = process.StandardOutput.ReadToEndAsync();
                Task<string> stderrTask = process.StandardError.ReadToEndAsync();
                if (!process.WaitForExit(TimeSpan.FromSeconds(60)))
                {
                    KillProcessTree(process);
                    Assert.Fail("MAME timed out after 60 seconds.");
                }

                string stdout = stdoutTask.GetAwaiter().GetResult();
                string stderr = stderrTask.GetAwaiter().GetResult();
                process.ExitCode.Should().Be(0, $"MAME exited with {process.ExitCode}. stderr:\n{stderr}\nstdout:\n{stdout}");
                return stdout;
            }
            catch
            {
                KillProcessTree(process);
                throw;
            }
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    private static void KillProcessTree(Process process)
    {
        try
        {
            if (!process.HasExited)
            {
                process.Kill(entireProcessTree: true);
                process.WaitForExit();
            }
        }
        catch (InvalidOperationException)
        {
        }
    }
}
