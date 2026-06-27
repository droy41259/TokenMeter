# Installing TokenMeter

This guide is written so **anyone** can get TokenMeter running on a Mac — even if
you've never used the Terminal. Follow it top to bottom.

> TokenMeter is a small menu bar app. It has no installer/`.dmg` yet (that's on the
> roadmap), so you build it once on your own Mac from the source. It takes ~2
> minutes and you only do it once.

---

## What you need

- A Mac running **macOS 13 (Ventura) or newer**.
  Check: Apple menu  → **About This Mac**. The version must be 13.x or higher.
- About **5 minutes** and an internet connection.
- For each AI provider you want to track: an **API key** (details in
  [PROVIDERS.md](PROVIDERS.md)).

---

## Step 1 — Install the Swift build tools (one time)

TokenMeter is compiled on your machine using Apple's free developer tools. If you
already have **Xcode**, skip this step.

Open the **Terminal** app (press `Cmd + Space`, type "Terminal", press Return),
then paste this and press Return:

```bash
xcode-select --install
```

A dialog pops up — click **Install** and wait for it to finish. This downloads
Apple's "Command Line Tools" (a few hundred MB).

Verify it worked:

```bash
swift --version
```

You should see something like `Apple Swift version 6.x`. If you do, you're set.

---

## Step 2 — Get the TokenMeter files

If you received a `TokenMeter` folder, just note where it is (e.g. in your
**Documents** folder).

If it's on GitHub, download it:

```bash
# Option A: clone with git
git clone https://github.com/<your-username>/TokenMeter.git
cd TokenMeter

# Option B: download the ZIP from the GitHub page ("Code" → "Download ZIP"),
# unzip it, then in Terminal:  cd ~/Downloads/TokenMeter
```

---

## Step 3 — Build the app

In Terminal, make sure you're inside the `TokenMeter` folder (the one containing
`build.sh`), then run:

```bash
cd /path/to/TokenMeter   # e.g. cd ~/Documents/TokenMeter
./build.sh
```

You'll see it compile and finish with:

```
✅ Built TokenMeter.app
   Run it with:  open TokenMeter.app
```

This creates **`TokenMeter.app`** right inside the folder.

> If `./build.sh` says *"permission denied"*, run `chmod +x build.sh` once, then
> try again.

---

## Step 4 — Run it

```bash
open TokenMeter.app
```

A small **gauge icon** appears in your menu bar (top-right of the screen). That's
TokenMeter. Click it to open the popover.

> **Tip:** Move `TokenMeter.app` to your **Applications** folder so it's easy to
> find later — drag it there in Finder, or:
> ```bash
> mv TokenMeter.app /Applications/
> open /Applications/TokenMeter.app
> ```

---

## Step 5 — Add your providers

Click the gauge icon → click the **gear (⚙)** → enable a provider, paste its API
key, and click **Save**. Full instructions for every provider are in
**[PROVIDERS.md](PROVIDERS.md)**.

---

## Make it start automatically at login (optional)

So it's always there after a reboot:

**System Settings → General → Login Items → Open at Login → “+” →** choose
`TokenMeter.app`.

---

## Updating to a newer version

Pull/download the new source, then rebuild:

```bash
cd /path/to/TokenMeter
git pull           # if you cloned it
./build.sh
```

Your API keys and settings are preserved (keys live in the macOS Keychain,
settings in your user preferences) — they are **not** stored inside the app
bundle, so rebuilding doesn't wipe them.

---

## Uninstalling

1. Quit the app (click the gauge → **Quit**).
2. Delete `TokenMeter.app`.
3. (Optional) Remove its stored data:
   ```bash
   defaults delete com.tokenmeter.app 2>/dev/null
   ```
   And open **Keychain Access**, search for **tokenmeter**, and delete the entries
   to remove saved API keys.

---

## Troubleshooting the install

**"`swift: command not found`"**
The build tools didn't install. Re-run Step 1 (`xcode-select --install`). If it
says they're already installed but Swift still isn't found, run:
`sudo xcode-select --reset`.

**"App can't be opened because Apple cannot check it for malicious software."**
Because the app is built locally and not notarized, Gatekeeper is cautious. Fix
it one of these ways:
- **Right-click** `TokenMeter.app` → **Open** → **Open** in the dialog, or
- Strip the quarantine flag:
  ```bash
  xattr -dr com.apple.quarantine TokenMeter.app
  ```

**The gauge icon never appears.**
Your menu bar may be full (especially on laptops with a notch). Quit another menu
bar app to make room, or check the process is alive:
```bash
pgrep -x TokenMeter   # prints a number if it's running
```

**`./build.sh` fails with a compiler error.**
Make sure you're on macOS 13+ and that `swift --version` works. Then try a clean
build:
```bash
rm -rf .build TokenMeter.app
./build.sh
```

Still stuck? Open an issue with the full output of `./build.sh` and your
`sw_vers` / `swift --version`.
