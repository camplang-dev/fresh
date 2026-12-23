const childProcess = require("child_process");
const fs = require("fs");
const path = require("path");

function executableName(name, platform = process.platform) {
  return platform === "win32" ? `${name}.exe` : name;
}

function deriveSiblingTool(configuredPath, sourceToolName, targetToolName, platform = process.platform) {
  const pathImpl = platform === "win32" ? path.win32 : path.posix;
  const sourceBase = executableName(sourceToolName, platform).toLowerCase();
  const targetBase = executableName(targetToolName, platform);
  if (pathImpl.basename(configuredPath).toLowerCase() === sourceBase) {
    const directory = pathImpl.dirname(configuredPath);
    if (directory && directory !== ".") {
      return pathImpl.join(directory, targetBase);
    }
  }
  return targetBase;
}

function getCompilerPath(serverPath, platform = process.platform) {
  return deriveSiblingTool(serverPath || executableName("camp-lsp", platform), "camp-lsp", "campc", platform);
}

function getDebugAdapterPath(configuredDebugPath, serverPath, platform = process.platform) {
  if (typeof configuredDebugPath === "string" && configuredDebugPath.trim().length > 0) {
    return configuredDebugPath.trim();
  }
  return deriveSiblingTool(serverPath || executableName("camp-lsp", platform), "camp-lsp", "camp-dap", platform);
}

function findNearestCampBuild(filePath, fsImpl = fs, pathImpl = path) {
  let directory = fsImpl.statSync(filePath).isDirectory() ? filePath : pathImpl.dirname(filePath);
  while (true) {
    const preferred = pathImpl.join(directory, `${pathImpl.basename(directory)}.campbuild`);
    if (fsImpl.existsSync(preferred)) {
      return preferred;
    }

    const candidates = fsImpl.readdirSync(directory)
      .filter(file => file.toLowerCase().endsWith(".campbuild"))
      .sort();
    if (candidates.length === 1) {
      return pathImpl.join(directory, candidates[0]);
    }

    const parent = pathImpl.dirname(directory);
    if (parent === directory) {
      return undefined;
    }
    directory = parent;
  }
}

function createDebugConfiguration(documentPath, languageId, nativeBackend, fsImpl = fs, pathImpl = path) {
  const projectPath = languageId === "campbuild"
    ? documentPath
    : findNearestCampBuild(documentPath, fsImpl, pathImpl);
  const targetPath = projectPath || documentPath;
  const cwd = projectPath
    ? pathImpl.dirname(projectPath)
    : pathImpl.dirname(documentPath);
  return {
    name: "Debug Camp",
    type: "camp",
    request: "launch",
    project: targetPath,
    cwd,
    args: [],
    stopOnEntry: false,
    backend: nativeBackend || "auto"
  };
}

function normalizeTestCommandArgument(argument = {}) {
  return {
    project: argument.project || argument.Project || "",
    cwd: argument.cwd || argument.Cwd || "",
    filter: argument.filter || argument.Filter || "",
    sourcefile: argument.sourcefile || argument.Sourcefile || "",
    sourceline: argument.sourceline || argument.Sourceline || 0
  };
}

function createTestDebugConfiguration(argument, nativeBackend) {
  const normalized = normalizeTestCommandArgument(argument);
  return {
    name: normalized.filter ? `Debug Camp Test ${normalized.filter}` : "Debug Camp Test",
    type: "camp",
    request: "launch",
    project: normalized.project,
    cwd: normalized.cwd || path.dirname(normalized.project),
    args: [],
    stopOnEntry: false,
    backend: nativeBackend || "auto",
    testFilter: normalized.filter
  };
}

// Beta's campc prints "Usage: campc COMMAND ..." for --help; the bootstrap compiler prints a
// System.CommandLine description. Anything that is not recognisably beta is treated as bootstrap.
function flavorFromHelp(helpText) {
  return /^Usage: campc COMMAND\b/m.test(helpText || "") ? "beta" : "bootstrap";
}

const flavorCache = new Map();

function detectCompilerFlavor(compilerPath, execFileImpl = childProcess.execFile) {
  if (!flavorCache.has(compilerPath)) {
    flavorCache.set(compilerPath, new Promise(resolve => {
      execFileImpl(compilerPath, ["--help"], { timeout: 15000, windowsHide: true }, (error, stdout, stderr) => {
        resolve(flavorFromHelp(`${stdout || ""}\n${stderr || ""}`));
      });
    }));
  }
  return flavorCache.get(compilerPath);
}

function forgetCompilerFlavor(compilerPath) {
  if (compilerPath === undefined) {
    flavorCache.clear();
  } else {
    flavorCache.delete(compilerPath);
  }
}

// Describes the campc command line for a build, run, test or cover button.
// Returns { args, outputDirectory } or { unsupported } when the compiler has no such command.
// `outputDirectory` names a directory the caller must create first (beta's -o does not).
function createCompilerInvocation(flavor, command, project, cwd, pathImpl = path) {
  if (flavor !== "beta") {
    const args = [command, project];
    if (command === "cover") {
      args.push("--coverage-format", "json");
    }
    return { args };
  }
  if (command === "cover") {
    return { args: [command, project, "--coverage-format", "json"] };
  }
  if (command === "build") {
    const outputDirectory = pathImpl.join(cwd, "bin");
    const name = pathImpl.basename(project).replace(/\.[^.]*$/, "") || "out";
    return { args: [command, project, "-o", pathImpl.join(outputDirectory, `${name}.wir`)], outputDirectory };
  }
  return { args: [command, project] };
}

module.exports = {
  createCompilerInvocation,
  createDebugConfiguration,
  detectCompilerFlavor,
  flavorFromHelp,
  forgetCompilerFlavor,
  createTestDebugConfiguration,
  deriveSiblingTool,
  executableName,
  findNearestCampBuild,
  getCompilerPath,
  getDebugAdapterPath,
  normalizeTestCommandArgument
};
