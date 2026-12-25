// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Perf;

/// <summary>
///  Builds an off machine from SDK ROM sources, with no media or boot.
/// </summary>
[MemoryDiagnoser]
public class MachineBuildBenchmarks
{
    private JsonObject _configuration = [];

    /// <summary>
    ///  Gets or sets the machine's launch id.
    /// </summary>
    [Params("apple2", "c64", "apple2gs", "atarist", "macplus")]
    public string Machine { get; set; } = "";

    /// <summary>
    ///  Prepares the launch configuration without building a machine.
    /// </summary>
    [GlobalSetup]
    public void SetUp()
    {
        _configuration = new() { ["machine"] = Machine, ["roms"] = "sdk" };
        if (Machine == "c64") { _configuration["diskUnits"] = new JsonArray(8); }
    }

    /// <summary>
    ///  Builds and disposes a machine without running it.
    /// </summary>
    /// <returns>The built machine's clock rate.</returns>
    [Benchmark]
    public int Build()
    {
        IDebugTarget target = OffMachine.Build(_configuration);
        using IDisposable? lifetime = target as IDisposable;
        return target.ClockHertz;
    }
}
