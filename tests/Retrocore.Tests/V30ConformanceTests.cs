// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Text.Json;

namespace Retrocore.Tests;

/// <summary>
///  The V30 core matches the SingleStepTests V30 captures: registers and memory after each instruction, and in every
///  clock the bus's state, LOCK, what leaves the queue, and each bus cycle's kind, address and segment.
/// </summary>
/// <remarks>
///  <para>
///   The fixtures live outside the repository, in the external test cache under their pinned revision, where
///   <c>tools/Fetch-V30Tests.ps1</c> puts them and each file's Git blob hash is checked; without them the tests are
///   inconclusive. They are the suite's <c>minimal</c> selection. It has no 8080 code, which
///   <see cref="V30EmulationTests"/> covers.
///  </para>
/// </remarks>
[TestClass]
public class V30ConformanceTests
{
    /// <summary>
    ///  The pinned MIT SingleStepTests V30 revision, which <c>tools/Fetch-V30Tests.ps1</c> fetches; change both
    ///  together.
    /// </summary>
    private const string Pin = "2ba1d259fa3fc9a334f2825595454d7fc70e539a";

    private const string Folder = "v1/minimal/";
    private const string Extension = ".MOO.gz";

    /// <summary>
    ///  The core passes every test of a suite.
    /// </summary>
    /// <param name="suite">The suite's folder.</param>
    /// <param name="count">The tests in it.</param>
    [TestMethod]
    [DataRow("core", 10_263)]
    [DataRow("tin_cycle", 16_666)]
    [DataRow("tin_instruction", 13_899)]
    [DataRow("tin_rep_prefix", 4_990)]
    [DataRow("wait", 74)]
    [DataRow("supplemental", 1_615)]
    public void CapturesMatch(string suite, int count)
    {
        string manifestPath = Path.Join(ExternalTestData.Cache, Pin, "manifest.json");
        if (!File.Exists(manifestPath))
        {
            Assert.Inconclusive($"V30 fixtures are missing ({manifestPath}). Run tools\\Fetch-V30Tests.ps1 with PowerShell 7.");
        }

        using JsonDocument manifest = JsonDocument.Parse(File.ReadAllBytes(manifestPath));
        string prefix = $"{Folder}{suite}/";
        string[] files = [.. manifest.RootElement.EnumerateArray()
            .Select(entry => entry.GetProperty("path").GetString() ?? "")
            .Where(path => path.StartsWith(prefix, StringComparison.Ordinal) && path.EndsWith(Extension, StringComparison.Ordinal))
            .Order(StringComparer.Ordinal)];

        ConcurrentQueue<string> failures = [];
        int run = 0;
        Parallel.ForEach(files, () => new I8086TestBus(), (path, _, bus) =>
        {
            foreach (I8086SingleStepTest test in I8086SingleStepFile.Read(ExternalTestData.Read(Pin, path)))
            {
                Interlocked.Increment(ref run);
                if (V30SingleStepRunner.Run(bus, test, signalsFromStart: suite == "tin_instruction") is { } failure)
                {
                    failures.Enqueue($"{path[prefix.Length..^Extension.Length]} {test.Name}: {failure}");
                }

                V30SingleStepRunner.Clear(bus, test);
            }

            return bus;
        }, _ => { });

        run.Should().Be(count);
        failures.Should().BeEmpty(
            $"{failures.Count} of {run} failed; first: {string.Join(Environment.NewLine, failures.Order(StringComparer.Ordinal).Take(5))}");
    }
}
