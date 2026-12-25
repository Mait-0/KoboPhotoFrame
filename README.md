# Kobo Clara Colour Photo Frame (v0.21)

A lightweight, standalone shell script that turns your **Kobo Clara Colour** (Kaleido 3 / MediaTek SoC) into a continuous digital photo frame using **FBInk** and **NickelMenu**.

<p align="center">
 <img width="240" height="320" alt="exit button" src="https://github.com/user-attachments/assets/0f612ada-1f7b-455f-860f-73928befda91" />
</p>

---

## Features

* **Infinite Slideshow:** Continuously cycles through images (`.jpg`, `.jpeg`, `.png`) in sequential or shuffled order.
* **Color-Accurate Lighting:** Automatically disables warm/natural light (`Natural Light = 0`) so colors are not tinted yellow, and sets your preferred frontlight brightness.
* **Clean Fullscreen UI:** Temporarily pauses Nickel (`SIGSTOP`) while running to prevent Kobo's clock, status bars, or pop-ups from overlapping your photos.
* **Sleep Prevention:** Uses kernel `wake_lock` to keep the screen awake indefinitely without triggering Kobo's auto-sleep timer.
* **Touch Menu & Safe Exit:**
  * **Tap anywhere** on the screen to reveal an **Exit** button in the top-left corner.
  * **Tap "Exit"** (or press the physical **Power button** once) to cleanly unlock power management and reboot back into the standard Kobo interface.
  * Tapping outside the button (or waiting 8 seconds) hides the menu and resumes the slideshow.

---

## Tested Devices & Compatibility

This script has been tested and verified on the following hardware and software environment:

* **Device:** Kobo Clara Colour (Model N367 / MediaTek SoC / Kaleido 3)
* **Kobo Firmware:** `4.46.23852`
* **FBInk:** Static MTK build (`FBInk-Kobo-c5235d1.tar.gz`, compiled with image and color support)
* **Launcher:** NickelMenu

*Note: Other MediaTek-based Kobo models (such as Kobo Clara BW or Kobo Libra Colour) may work with minor adjustments to screen resolution and touch coordinates.*

---

## Folder Structure

Create the following directory structure inside your Kobo's onboard storage (`/mnt/onboard/`):

```text
/mnt/onboard/.adds/photoframe/
├── photoframe.sh       # Main script (must use Unix LF line endings)
├── fbink               # Static FBInk binary compiled for Kobo MTK (chip 393)
├── config.txt          # User configuration file
├── pictures/           # Place your .jpg, .jpeg, and .png images here
└── resources/
    └── Rebooting.jpg   # (Optional) Custom background image shown on exit/reboot
```

---

## Installation

1. **Prerequisites:** Make sure **NickelMenu** is installed on your Kobo Clara Colour.
2. **Download FBInk:** Obtain a static `fbink` binary compiled with image/color support for MediaTek Kobo devices (chip `393` / MTK) from NiLuJe's GitHub Actions builds (tested with `FBInk-Kobo-c5235d1.tar.gz`). *(Note: Older versions `<= v1.25.0` or KOReader's bundled binary will not work).*
3. **Copy Files:** Place `photoframe.sh`, `fbink`, `config.txt`, and your `pictures/` folder into `/mnt/onboard/.adds/photoframe/`.
4. **Configure NickelMenu:** Add the following line to your NickelMenu configuration file (`/.adds/nm/config`):
   ```text
   menu_item :main :PhotoFrame :cmd_spawn :quiet :/bin/sh -c "tr -d '\r' < /mnt/onboard/.adds/photoframe/photoframe.sh | /bin/sh"
   ```
   *(This command automatically strips Windows `\(\r\)` carriage returns before running the script).*
5. **Safely eject** your Kobo from your computer.

---

## Configuration (`config.txt`)

Edit `config.txt` to customize the slideshow behavior:

| Parameter | Description | Example |
| :--- | :--- | :--- |
| `time_seconds` | Duration (in seconds) each photo stays on screen. | `time_seconds=60` |
| `random_order` | Shuffle photos (`true`) or play alphabetically (`false`). | `random_order=true` |
| `brightness` | Frontlight level from `0` to `100` (leave empty or `-1` to keep current brightness). | `brightness=0` |

*Note: Changes made to `config.txt` take effect the next time you launch Photo Frame.*

---

## Image Recommendations

* **Native Resolution:** `1072 x 1448` pixels (Portrait).
* **Scaling:** Images of any resolution are automatically scaled proportionally and centered on the screen. For best visual results on the Kaleido 3 color screen, pre-crop images to a `3:4` portrait aspect ratio.

---

## Usage

1. On your Kobo home screen, tap **NickelMenu** and select **PhotoFrame**.
2. Your photos will start displaying automatically.
3. **To exit:**
   * **Option A:** Tap anywhere on the screen to bring up the **Exit** button in the top-left corner, then tap **Exit**.
   * **Option B:** Press the physical **Power button** once.
   * The device will display *"Rebooting..."* and restart cleanly into the Kobo library.
