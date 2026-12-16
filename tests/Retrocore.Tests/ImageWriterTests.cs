// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Diagnostics;

namespace Retrocore.Tests;

/// <summary>
///  The image writer's revision checks, external writer window and host lock, with barriers rather than timing guesses.
/// </summary>
[TestClass]
public sealed class ImageWriterTests
{
    private const string ChildMode = "RETROCORE_IMAGE_WRITER_CHILD";
    private const string ChildPath = "RETROCORE_IMAGE_WRITER_PATH";
    private const string ChildResult = "RETROCORE_IMAGE_WRITER_RESULT";
    private const string ChildReady = "RETROCORE_IMAGE_WRITER_READY";
    private const string ChildGo = "RETROCORE_IMAGE_WRITER_GO";
    private const string ChildContended = "RETROCORE_IMAGE_WRITER_CONTENDED";
    private const string ChildLocal = "RETROCORE_IMAGE_WRITER_LOCAL";
    private static readonly TimeSpan s_barrierTimeout = TimeSpan.FromSeconds(60);
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-image-writer-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  An external writer that does not take Retrocore's lock can change the target after the first revision check;
    ///  the final check leaves its bytes and the previous backup untouched.
    /// </summary>
    [TestMethod]
    public void AnExternalWriterAfterTheRevisionCheckIsAConflict()
    {
        string path = Path.Join(s_root, $"external-{Guid.NewGuid():N}.img");
        File.WriteAllBytes(path, [1, 2, 3]);
        FileRevision baseline = FileRevision.Read(path) ?? throw new InvalidOperationException("No revision.");
        string backup = LocalData.BackupFor(path);
        Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
        File.WriteAllBytes(backup, [7, 8]);
        string result = Path.Join(s_root, $"external-result-{Guid.NewGuid():N}");
        string id = Guid.NewGuid().ToString("N");
        string readyName = $"retrocore-image-ready-{id}";
        string goName = $"retrocore-image-go-{id}";
        string contendedName = $"retrocore-image-contended-{id}";
        using EventWaitHandle ready = new(initialState: false, EventResetMode.ManualReset, readyName);
        using EventWaitHandle go = new(initialState: false, EventResetMode.ManualReset, goName);
        using EventWaitHandle contended = new(initialState: false, EventResetMode.ManualReset, contendedName);
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        using Process child = Child("external", path, result, readyName, goName, contendedName);

        ready.WaitOne(s_barrierTimeout).Should().BeTrue("the external writer started");
        Task<ImageWrite> first = Writer(path, baseline, staged, release);

        try
        {
            staged.Wait(s_barrierTimeout).Should().BeTrue("the image was staged before replacement");
            go.Set();
            child.WaitForExit((int)s_barrierTimeout.TotalMilliseconds).Should().BeTrue("the external writer finished");
            child.ExitCode.Should().Be(0);
            File.ReadAllText(result).Should().Be("written");
        }
        finally
        {
            go.Set();
            release.Set();
        }

        ImageWrite answer = first.GetAwaiter().GetResult();
        answer.Outcome.Should().Be("conflict");
        answer.Revision?.Sha256.Should().Be(FileRevision.Read(path)?.Sha256);
        File.ReadAllBytes(path).Should().Equal(9, 8);
        File.ReadAllBytes(backup).Should().Equal([7, 8], "a refused write does not replace the previous backup");
    }

    /// <summary>
    ///  Two fresh hosts serialize on the same image: the second waits for the first and then sees a conflict against its
    ///  old baseline instead of overwriting the first host's commit.
    /// </summary>
    [TestMethod]
    public void TwoHostsSerializeAndTheStaleWriterConflicts()
    {
        string path = Path.Join(s_root, $"hosts-{Guid.NewGuid():N}.img");
        File.WriteAllBytes(path, [1, 2, 3]);
        FileRevision baseline = FileRevision.Read(path) ?? throw new InvalidOperationException("No revision.");
        string result = Path.Join(s_root, $"hosts-result-{Guid.NewGuid():N}");
        string id = Guid.NewGuid().ToString("N");
        string readyName = $"retrocore-image-ready-{id}";
        string goName = $"retrocore-image-go-{id}";
        string contendedName = $"retrocore-image-contended-{id}";
        using EventWaitHandle ready = new(initialState: false, EventResetMode.ManualReset, readyName);
        using EventWaitHandle go = new(initialState: false, EventResetMode.ManualReset, goName);
        using EventWaitHandle contended = new(initialState: false, EventResetMode.ManualReset, contendedName);
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        using Process child = Child("host", path, result, readyName, goName, contendedName);

        Task<ImageWrite> first = Writer(path, baseline, staged, release);

        try
        {
            staged.Wait(s_barrierTimeout).Should().BeTrue("the first host held the image lock");
            ready.WaitOne(s_barrierTimeout).Should().BeTrue("the second host read the old baseline");
            go.Set();
            contended.WaitOne(s_barrierTimeout).Should().BeTrue("the second host reached the held lock");
            child.HasExited.Should().BeFalse("the second host waits for the first");
        }
        finally
        {
            go.Set();
            release.Set();
        }

        first.GetAwaiter().GetResult().Outcome.Should().Be("written");
        child.WaitForExit((int)s_barrierTimeout.TotalMilliseconds).Should().BeTrue("the second host finished");
        child.ExitCode.Should().Be(0);
        File.ReadAllText(result).Should().Be("conflict");
        File.ReadAllBytes(path).Should().Equal(4, 5);
        File.ReadAllBytes(LocalData.BackupFor(path)).Should().Equal(1, 2, 3);
    }

    /// <summary>
    ///  A child host for the race tests; run normally it verifies that a host can take and release its image lock.
    /// </summary>
    [TestMethod]
    public void HostProcess()
    {
        string? mode = Environment.GetEnvironmentVariable(ChildMode);
        if (mode is null)
        {
            string path = Path.Join(s_root, $"lock-{Guid.NewGuid():N}.img");
            using (ImageWriter.Lock(path)) { File.Exists(LocalData.LockFor(path)).Should().BeTrue(); }
            return;
        }

        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, Environment.GetEnvironmentVariable(ChildLocal));
        string target = Environment.GetEnvironmentVariable(ChildPath) ?? throw new InvalidOperationException("No child path.");
        string result = Environment.GetEnvironmentVariable(ChildResult) ?? throw new InvalidOperationException("No child result.");
        using EventWaitHandle ready = EventWaitHandle.OpenExisting(Environment.GetEnvironmentVariable(ChildReady) ?? "");
        using EventWaitHandle go = EventWaitHandle.OpenExisting(Environment.GetEnvironmentVariable(ChildGo) ?? "");
        using EventWaitHandle contended = EventWaitHandle.OpenExisting(Environment.GetEnvironmentVariable(ChildContended) ?? "");
        FileRevision? baseline = mode == "host" ? FileRevision.Read(target) : null;
        ready.Set();
        if (!go.WaitOne(s_barrierTimeout)) { throw new IOException("child barrier timed out"); }

        if (mode == "external")
        {
            File.WriteAllBytes(target, [9, 8]);
            File.WriteAllText(result, "written");
        }
        else
        {
            ImageWrite answer = ImageWriter.Write(target, [2, 3], baseline, lockContended: () => contended.Set());
            File.WriteAllText(result, answer.Outcome);
        }
    }

    private static Task<ImageWrite> Writer(string path, FileRevision baseline, ManualResetEventSlim staged, ManualResetEventSlim release) =>
        Task.Factory.StartNew(() => ImageWriter.Write(path, [4, 5], baseline, beforeCommit: () =>
        {
            staged.Set();
            if (!release.Wait(s_barrierTimeout)) { throw new IOException("image barrier timed out"); }
        }), CancellationToken.None, TaskCreationOptions.LongRunning, TaskScheduler.Default);

    private static Process Child(string mode, string path, string result, string ready, string go, string contended)
    {
        ProcessStartInfo start = new("dotnet")
        {
            UseShellExecute = false,
        };

        start.ArgumentList.Add("vstest");
        start.ArgumentList.Add(typeof(ImageWriterTests).Assembly.Location);
        start.ArgumentList.Add("--TestCaseFilter:FullyQualifiedName=Retrocore.Tests.ImageWriterTests.HostProcess");
        start.Environment[ChildMode] = mode;
        start.Environment[ChildPath] = path;
        start.Environment[ChildResult] = result;
        start.Environment[ChildReady] = ready;
        start.Environment[ChildGo] = go;
        start.Environment[ChildContended] = contended;
        start.Environment[ChildLocal] = LocalData.Root;
        return Process.Start(start) ?? throw new InvalidOperationException("The child host did not start.");
    }
}
