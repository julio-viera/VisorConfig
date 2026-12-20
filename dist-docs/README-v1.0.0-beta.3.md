# Visor Config 1.0.0-beta.3

This beta makes large configuration files easier to open, edit and navigate.

## Opening and editing large files

A new tab shows a loading indicator while the file is being read, including on slow network drives.

| File size | What happens when you open it |
| --- | --- |
| Up to 32 MiB | The full document opens automatically. |
| Over 32 MiB through 256 MiB | A read-only preview opens first. Choose **Enable editing and views** to load the full file. You can cancel the load and keep browsing. |
| Over 256 MiB | Read-only browsing and text search remain available. |

In the preview, use the slider or page buttons to move around. Line numbers restart on each page. Text search covers the entire file, including matches across page boundaries. Saving is disabled so a single page cannot overwrite the original.

For fully loaded documents over one million UTF-16 code units, the virtualized editor lays out visible lines and tracks edits in a piece table. You can select and edit multiple lines, undo and redo. If a line exceeds 65,536 code units, use the pencil beside a section to edit it. Full editing and validation still require memory for the complete document.

## Navigation and closing

- Press **Ctrl+F** (**⌘F** on macOS) to focus search. Press **Enter** repeatedly to cycle through matches. The search lists up to 10,000 results.
- Turn on **Show minimap** in settings to navigate by clicking or dragging alongside the text.
- Each tab remembers its cursor, selection and scroll position. Table view also remembers the selected table.
- When quitting, **Discard all changes** skips the remaining prompts and discards unsaved edits across tabs. **Discard** applies only to the document named in the dialog. On Linux, you can retry closing after choosing **Cancel**.

## Validation

Large documents over 8,388,608 UTF-16 code units now have a parsing budget of one million nodes. Smaller documents retain the 100,000-node budget. Parsing limits and timeouts appear without a misleading line number. Syntax errors with a known location still show the line and column.

[Release history and downloads](../RELEASES.md)
