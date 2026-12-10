pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Starts applications on the dock's behalf, minus whatever the dock's own
// environment picked up that an app shouldn't inherit.
//
// The dock inherits the environment of whatever started it, and when that is
// VS Code -- a terminal, a task, an extension -- it includes
// ELECTRON_RUN_AS_NODE=1. Every Electron app the dock then launches (VS Code
// itself, Discord, Slack) comes up as a bare Node.js instead, rejects its own
// flags and exits without a window: `code --new-window` just dies with "bad
// option". CHROME_DESKTOP leaks the same way, and Electron and Chromium apps
// take it as their own desktop file name, which would file them under VS Code.
//
// DesktopEntry.execute() and the task manager's requestNewInstance both pass
// the dock's environment straight through, so launches come here instead.
Singleton {
    id: root

    // Unset (null) for every launch. The VSCODE_* ones are what an editor
    // session leaves behind; a stale VSCODE_IPC_HOOK_CLI, for one, sends `code`
    // typed in a terminal opened from the dock to a window that may be gone.
    readonly property var scrubbed: ({
        ELECTRON_RUN_AS_NODE: null,
        CHROME_DESKTOP: null,
        VSCODE_CODE_CACHE_PATH: null,
        VSCODE_CRASH_REPORTER_PROCESS_TYPE: null,
        VSCODE_CWD: null,
        VSCODE_ESM_ENTRYPOINT: null,
        VSCODE_HANDLES_UNCAUGHT_ERRORS: null,
        VSCODE_IPC_HOOK: null,
        VSCODE_IPC_HOOK_CLI: null,
        VSCODE_NLS_CONFIG: null,
        VSCODE_PID: null
    })

    // Runs a DesktopEntry or DesktopAction -- anything carrying a `command`
    // list. Starts in the entry's Path= if it names one, otherwise in $HOME
    // rather than wherever the dock itself happens to be running from.
    function run(target) {
        const command = target && target.command ? Array.from(target.command) : [];
        if (command.length === 0) return false;

        proc.command = command;
        proc.workingDirectory = target.workingDirectory || Quickshell.env("HOME");
        proc.startDetached();
        return true;
    }

    // Detached children aren't tracked, so one instance serves every launch.
    Process {
        id: proc
        environment: root.scrubbed
    }
}
