// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Running;

if (args is ["--media-history", .. string[] historyArgs])
{
    Retrocore.Perf.MediaHistoryTiming.Run(historyArgs);
}
else if (args is ["--sdk-index-cold"])
{
    await Retrocore.Perf.SdkIndexBenchmarks.ColdIndex();
}
else
{
    BenchmarkSwitcher.FromAssembly(typeof(Retrocore.Perf.SdkIndexBenchmarks).Assembly).Run(args);
}
