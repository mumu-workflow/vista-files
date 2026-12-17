<p align="center">
  <img src="Assets/vista-icon.png" width="168" alt="Vista" />
</p>

<h1 align="center">Vista</h1>

<p align="center">
  <strong>Two folders, one window. Move files while both paths stay in sight.</strong><br/>
  <sub>Native macOS File Manager · Dual Pane · Quick Look</sub>
</p>

<p align="center"><a href="README.md">简体中文</a> · <b>English</b></p>

<p align="center">
  <a href="https://github.com/mumu-workflow/vista-files/releases/download/v0.3.3/Vista-v0.3.3-macOS-arm64.zip"><b>Download Vista v0.3.3</b></a> · <a href="https://github.com/mumu-workflow/vista-files/releases/tag/v0.3.3">Release notes and checksums</a><br/>
  <sub>Apple Silicon · macOS 26+ · Ad hoc signed, not notarized by Apple</sub>
</p>

---

## Why Vista?

When preparing a booklet, keep incoming files on the left and the delivery folder on the right. Press **⌘2** to open both panes. Select a PDF, press Space to check the contents, then click **复制 →**. The copy appears on the right and the original stays on the left.

![Vista with a booklet selected in the inbox and the delivery folder on the right](Assets/vista-dual.png)

*Native Vista interface with sample files and paths. The app interface is currently in Simplified Chinese.*

## Working alongside Finder

Vista leaves Finder settings intact. Use the context menu to reveal a file in Finder.

| Task | Finder | Vista |
| --- | --- | --- |
| Organize two folders | Switch tabs or arrange windows side by side | Navigate two independent panes and copy or move in the direction of the arrow |
| Find archives | Search by name and choose a scope | Browse archives from Downloads, Desktop and Documents together with their source paths |
| Check contents | Press Space for Quick Look | Click for a sidebar preview or press Space for Quick Look |

## Everyday tools

- **Folder tree and tabs** — Expand folders or enter a path directly. Main pane tab paths are stored locally and accessible folders reopen at launch.
- **Preview and filtering** — Filter the current list by name and sort by size or date. Dedicated previews support images, PDFs and the first 64 KiB of plain text. Other formats depend on Quick Look.
- **Batch copy and move** — Select multiple files or folders in split view, then choose the batch copy or move button. You can also use ⌘C to copy, ⌘V to paste, or ⌥⌘V to move items to the current folder.
- **Batch rename** — Select files and enter a prefix from the context menu. Vista sorts by original name and preserves extensions, producing names like Booklet-001.pdf and Booklet-002.pdf.
- **Archive collection** — Recursively lists ZIP, 7z, RAR, tar.gz and other archives. Creating folders and pasting are disabled here. Moving or deleting affects the original files.

## File safety and privacy

Vista checks the entire selection before copying or moving. A missing source, name conflict, or attempt to put a folder inside itself stops the batch before it starts. If a disk or permission error happens during transfer, Vista stops and reports which items completed, failed, or were not attempted. Completed operations remain in place. Vista displays paths and asks for confirmation before moving items to Trash. If Trash is unavailable, the operation stops without permanently deleting the item.

Undo history lasts for the current session. Undoing a copy sends the copy and subsequent edits to Trash. Wait for transfers to finish before quitting. Network volumes, cross-volume moves and large transfers have not been fully tested. Back up important files first.

## Download and install

Download the [Apple Silicon ZIP](https://github.com/mumu-workflow/vista-files/releases/download/v0.3.3/Vista-v0.3.3-macOS-arm64.zip), extract it and drag Vista.app to Applications. The app is ad hoc signed and has not been notarized by Apple. macOS may block launch. You can also build from source below.

Download `SHA256SUMS` from the [same release](https://github.com/mumu-workflow/vista-files/releases/tag/v0.3.3) and run `shasum -a 256 -c SHA256SUMS` in the folder containing both files.

## Keyboard shortcuts

| Keys | Action |
| --- | --- |
| ⌘2 / ⌘I | Toggle dual pane / inspector |
| Space | Toggle Quick Look |
| ⌘T / ⌘R | New tab / refresh |
| ⌘X / ⌘C / ⌘V | Cut / copy / paste |
| ⌘⌫ / ⌘Z | Move to Trash / request undo |

## Build from source

With Swift 6.4 command line tools installed on macOS 26, run the following from the repository root.

```sh
./build.sh
open build/Vista.app
```

## Tests

```sh
mkdir -p build
swiftc Model.swift Transfer.swift Tests/Verify.swift -o build/verify
build/verify
# Optional Trash and restore test with a disposable sample
build/verify --trash
swiftc -parse-as-library Model.swift Transfer.swift Tests/TransferCheck.swift -o build/transfer-check
build/transfer-check
swiftc -parse-as-library Model.swift Transfer.swift Browser.swift Preview.swift Tests/PreviewCheck.swift -o build/preview-check
build/preview-check
```

## License

[MIT](LICENSE)
