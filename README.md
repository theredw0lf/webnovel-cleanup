# Universal Web Novel → Audiblez TTS Pipeline

A compartmentalized, Windows-based preprocessing pipeline that converts translated web novel `.txt` files into clean, pronunciation-corrected `.epub` files and chaptered `.m4b` audiobooks using **Pandoc** and **Audiblez (Kokoro-82M)**.

Your original `.txt` files are never modified. All intermediate and final outputs are written to a separate `out\` directory organized by series/IP.

---

## Folder Structure

```text
├── 1-Clean.ps1              # Generic TTS cleanup (punctuation, markdown, numbers, stutters, caps)
├── 2-Glossary.ps1           # Applies IP-specific phonetic respellings & honorifics
├── Run-Pipeline.bat         # Drag-and-drop / CLI runner (Clean -> Glossary -> EPUB -> Audiblez)
├── README.md                # This file
├── glossaries/
│   ├── rezero.json          # Re:Zero pronunciation dictionary
│   └── _template.json       # Blank template for adding new series
└── out/                     # Auto-generated output folder (grouped by glossary name)
    └── rezero/
        ├── <name>.clean.txt
        ├── <name>.tts.txt
        ├── <name>.epub
        └── <name>.m4b
```

---

## Prerequisites

1. **Windows PowerShell 5.1+** (Built into Windows 10/11).
2. **Pandoc** — Used to convert the cleaned text into a chaptered `.epub`.
   * Install via winget: `winget install JohnMacFarlane.Pandoc`
3. **Audiblez** (with `ffmpeg` and `espeak-ng`) — Used to synthesize the `.epub` into a chaptered `.m4b` audiobook.
   * Make sure `audiblez` is available in your system `PATH` (or activate your Python virtual environment before running from the command line).
   * *Note:* If `pandoc` or `audiblez` is not found in your `PATH`, the pipeline will still complete the earlier steps and save your `.tts.txt` (and `.epub`) in `out\`.

---

## Quick Start

### Option 1: Drag-and-Drop (Easiest)
1. Drag any translated `.txt` file onto `Run-Pipeline.bat` (or double-click `Run-Pipeline.bat` if you have a `master.txt` in the same folder).
2. Choose your series glossary from the interactive menu (or enter `0` for generic cleanup with no glossary).
3. Wait for the pipeline to finish. Your `.clean.txt`, `.tts.txt`, `.epub`, and `.m4b` will appear in `out\<glossary_name>\`.

### Option 2: Command Line (Skip the Menu)
Pass the input file and the glossary filename (without `.json`) as arguments:

```bat
Run-Pipeline.bat "arc9_ch1.txt" rezero
```

To run generic cleanup without a glossary:

```bat
Run-Pipeline.bat "my_novel.txt" none
```

---

## Managing IP Glossaries

Each intellectual property (IP) lives in its own JSON file inside the `glossaries\` folder. Any file starting with `_` (like `_template.json`) is ignored by the interactive menu.

### Adding a New Series
1. Duplicate `glossaries\_template.json` and rename it (e.g., `mushoku.json`).
2. Fill in the `ip`, `author` (used automatically for EPUB metadata), `terms`, and `honorifics`:

```json
{
  "ip": "My Series Name",
  "author": "Author Name",
  "terms": {
    "Full Name": "Phoh-neh-tik Spel-ing",
    "Short Name": "Phoh-neh-tik"
  },
  "honorifics": [
    ["sama", "sah-mah"],
    ["san", "sahn"],
    ["kun", "koon"]
  ]
}
```

### Pronunciation Tips
* **Only add words Kokoro mispronounces:** Leave standard English/Western names alone—respelling them usually makes them sound robotic.
* **Avoid short English-word collisions:** Don't add standalone words like `Al` (unless necessary), `El`, `Ul`, or `Od` if they collide with common prose. Instead, pair them with the full phrase (e.g., `"Ol Shamak": "Ohl Shah-mahk"`).
* **Order doesn't matter:** `2-Glossary.ps1` automatically sorts terms longest-first and processes honorifics before names, so `Subaru-kun` and `Subaru's` are both handled cleanly.

---

## Customizing Audiblez Settings

Open `Run-Pipeline.bat` in any text editor to adjust the default Audiblez settings near the top of the file:

* **Voice (`-v`):** Default is `af_sky`. Swap to any supported Kokoro voice (e.g., `af_bella`, `am_adam`, `bf_emma`).
* **Speed (`-s`):** Default is `1.0`. Increase to `1.1` or `1.15` for faster narration.
* **GPU Acceleration (`--cuda`):** Enabled by default. Remove `--cuda` if you are running on CPU only.

---

## Troubleshooting

* **Chapters aren't splitting in the EPUB:** `1-Clean.ps1` detects headings matching `Prologue`, `Epilogue`, `Chapter`, `Episode`, or `Intermission` followed by a number (e.g., `Chapter 12: Title`). You can override this by passing `-HeadingRegex` directly to `1-Clean.ps1`.
* **Tweaking a mispronounced word:** You don't need to re-run `1-Clean.ps1`. Edit your `glossaries\<ip>.json` file and re-run `2-Glossary.ps1` directly on `out\<ip>\<name>.clean.txt` to test changes quickly.
* **Audiblez not found (Python venv):** If Audiblez is installed inside a virtual environment, open a terminal, activate your venv (`.\venv\Scripts\activate`), and then run `Run-Pipeline.bat "your_file.txt" rezero`.