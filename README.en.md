# AI Archive Cleaner

[日本語](README.md)

A Windows 10/11 GUI for deleting local Codex and Claude Code chats, artifacts in dedicated storage, and logs. Japanese OS locales use Japanese; other locales use English.

## Usage

Download and extract the Windows x64 ZIP from [Releases](https://github.com/Lasagnoa/ai-archive-cleaner/releases/latest), then run `AIArchiveCleaner.exe`. Keep the included `AIArchiveCleaner` folder beside the executable.
Click a title or its checkbox, then choose Delete. Shared logs/caches and unused project registrations are included each time. Selecting every local chat, or confirming cleanup with an empty inventory, also removes supported residual history and saved project selections. Hidden chats and chats created during confirmation are retained. No backup is created.

## Cleanup scope

- Codex transcripts, indexes, SQLite records, JSON state and known chat-owned artifacts are matched by ID. The cleaner supports legacy JSON, account-specific state and version 1 of the desktop global SQLite database.
- Codex turn metadata in `turn_metadata_1.sqlite` (format 4096) is also removed by chat ID. If an earlier version stopped during cleanup, select the affected chats again. When only metadata remains and the title is unavailable, the list shows `History: <chat ID>`.
- The selection check includes chats that have only an untitled index entry or turn history. Drafts and descriptions belonging to other chats are kept even when their text mentions a selected chat ID.
- Explicitly mapped chat folders in `Documents/Codex` include any Git repositories and uncommitted files inside them. Registered workspaces, directories shared with retained chats, and external working directories are protected.
- Project registration cleanup checks retained chat IDs, project assignments and working directories. When a retained chat cannot be located, registrations are preserved.
- Claude Code cleanup covers local transcripts, session-specific subagents and tool outputs, prompt history, file checkpoints, attachments and known desktop Code metadata. The default directory and `CLAUDE_CONFIG_DIR` are supported. Project memory, authentication, trust and MCP configuration are preserved. [Anthropic's storage reference](https://code.claude.com/docs/en/claude-directory)
- General settings, plugins, skills, automations and browser login stores are preserved. Cloud conversations and external copies are outside the local cleanup.

## Errors and limits

Readonly files are retried after changing only their readonly attribute. No ACL changes or elevation are used. Links and junctions inside cleanup targets are unlinked without traversing their destinations. Links in ancestor paths, unknown reparse points, and protected directory overlaps are rejected.
Independent cleanup steps continue after failures. Unknown nonempty databases/tables are preserved and reported. Nonempty `cleanup_backups`, `memories_extensions`, and `worktrees` require manual review because they can contain configuration or actual working data.
The result dialog shows all errors, including partial completion. Individual deletion failures are not counted as completely successful.
If an artifact folder cannot be read during selective Codex cleanup, the cleaner keeps the transcript and reports the error. Resolve the error and select the chat again to retry.

This is not a disk sanitization tool. SQLite cleanup uses secure_delete, VACUUM, and WAL truncation, but deallocated sectors, restore points, previous backups, arbitrary exported copies, and cloud history are outside its scope. Whole-disk backup behavior depends on the backup software. Retaining app login allows account-side information to be downloaded again. Future unknown storage formats or mixed authentication stores are not guaranteed to be fully scrubbed.

## Development and build

Run these commands from the repository root. Use Python 3.13 for development and executable builds. Running from source requires Python 3.11 or later, Tkinter, and the dependencies in `requirements.txt`.

```powershell
Set-Location Development
py -3.13 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\run.bat
.\.venv\Scripts\python.exe -B -m unittest -v test_cleanup
.\build_exe.ps1 -InstallDependencies
```

Use `.\build_exe.ps1` when dependencies are already installed. After the tests pass, the build writes `Release/AIArchiveCleaner.exe` and `Release/AIArchiveCleaner/`. Keep both items together when distributing or moving the application. The bundled folder supplies Python and Tcl/Tk.

Search, sorting, and column order last for the current session. Confirmed cleanup updates the targeted Codex and Claude Code data in their original locations. SQLite working files and temporary JSON replacements are created alongside the files being updated.
Tests use isolated dummy data and never delete real chat history.

## License

MIT License. See [LICENSE](LICENSE).
