// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import { downloadAndUnzipVSCode, runTests } from "@vscode/test-electron";
import * as path from "node:path";
import { mkdirSync, rmSync } from "node:fs";

// The VS Code the tests download when RETROCORE_VSCODE names none, pinned so every run tests against the same build.
// It must satisfy the "engines" field in package.json.
const vscodeVersion = "1.146.0";

async function main(): Promise<void> {
    const extension = path.resolve(__dirname, "../..");
    const workspace = path.resolve(extension, "..");
    const profile = path.join(workspace, "artifacts", "vscode-m1-tests");
    mkdirSync(profile, { recursive: true });
    // RETROCORE_VSCODE runs an installed VS Code; otherwise the pinned one is downloaded once, into .vscode-test.
    const executable = process.env.RETROCORE_VSCODE
        || await downloadAndUnzipVSCode({ version: vscodeVersion, cachePath: path.join(extension, ".vscode-test") });
    const localData = path.join(profile, "local-data");
    rmSync(localData, { recursive: true, force: true });
    mkdirSync(localData, { recursive: true });
    // The machine files they make, and the stars and data folders they set, are theirs too.
    const dataFolder = path.join(profile, "data-folder");
    const settings = path.join(profile, "roaming", "settings.json");
    rmSync(dataFolder, { recursive: true, force: true });
    rmSync(path.dirname(settings), { recursive: true, force: true });
    const memoryOnly = process.argv.includes("--memory-only");
    const languageOnly = process.argv.includes("--language-only");
    const cartridgeOnly = process.argv.includes("--cartridge-only");
    const drivesOnly = process.argv.includes("--drives-only");
    await runTests({
        vscodeExecutablePath: executable,
        extensionDevelopmentPath: extension,
        extensionTestsPath: path.join(__dirname, "suite.js"),
        extensionTestsEnv: {
            // The hosts the tests start keep their local data, the media history among it, their data folder and their
            // roaming settings apart from the user's.
            RETROCORE_LOCAL_DATA: localData,
            RETROCORE_DATA_FOLDER: dataFolder,
            RETROCORE_SETTINGS: settings,
            RETROCORE_TEST_LANGUAGE_ONLY: languageOnly ? "1" : "0",
            RETROCORE_TEST_MEMORY_ONLY: memoryOnly ? "1" : "0",
            RETROCORE_TEST_CARTRIDGE_ONLY: cartridgeOnly ? "1" : "0",
            RETROCORE_TEST_DRIVES_ONLY: drivesOnly ? "1" : "0",
            RETROCORE_TEST_PROJECT_ONLY: "0"
        },
        launchArgs: [
            workspace, "--user-data-dir", path.join(profile, "profile"),
            "--extensions-dir", path.join(profile, "extensions"),
            "--skip-welcome", "--skip-release-notes", "--disable-workspace-trust", "--disable-extensions",
            ...(memoryOnly ? ["--disable-telemetry"] : [])
        ]
    });
    if (memoryOnly || languageOnly || cartridgeOnly || drivesOnly) return;
    // A project folder opened by itself, with no launch.json, where F5 debugs the active target.
    await runTests({
        vscodeExecutablePath: executable,
        extensionDevelopmentPath: extension,
        extensionTestsPath: path.join(__dirname, "suite.js"),
        extensionTestsEnv: {
            RETROCORE_LOCAL_DATA: localData,
            RETROCORE_DATA_FOLDER: dataFolder,
            RETROCORE_SETTINGS: settings,
            RETROCORE_TEST_LANGUAGE_ONLY: "0",
            RETROCORE_TEST_MEMORY_ONLY: "0",
            RETROCORE_TEST_DRIVES_ONLY: "0",
            RETROCORE_TEST_PROJECT_ONLY: "1"
        },
        launchArgs: [
            path.join(workspace, "sample", "project"), "--user-data-dir", path.join(profile, "project-profile"),
            "--extensions-dir", path.join(profile, "extensions"),
            "--skip-welcome", "--skip-release-notes", "--disable-workspace-trust", "--disable-extensions"
        ]
    });
}
void main().catch(error => { console.error(error); process.exitCode = 1; });
