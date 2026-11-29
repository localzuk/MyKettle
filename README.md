# ☕ MyKettle

*Version 0.3.0*

A KDE Plasma 6 widget for Tuya-based smart kettles that you'd normally control with the **SETTI+** app, such as the **GÖTZE & JENSEN KT975K**. It controls the kettle directly over your home Wi-Fi, with no cloud involved once it's set up.

<p align="center">
  <img src="docs/screenshots/heating.png" width="300" alt="MyKettle heating water to 80°C">
</p>

## Using it

The kettle in the widget *is* the control panel: tap its parts.

| | |
|---|---|
| <img src="docs/screenshots/ready.png" width="260" alt="Kettle ready, with the target line highlighted"> | **At a glance.** The water rises with the temperature and changes colour as it warms: blue when cold, amber when hot, red at boiling. The dashed line is the temperature you've chosen; hover over it to see the number. Bubbles and steam mean it's heating. |
| <img src="docs/screenshots/temperature.png" width="260" alt="Choosing a temperature"> | **Tap the temperature** to choose how hot you want it. Pick 40, 55, 80, 90 or 100°, or drag the slider. *Save* keeps the setting; *Start* heats straight away. |
| <img src="docs/screenshots/heating.png" width="260" alt="Heating"> | **Tap the handle** to heat to the temperature already set. Tap it again to stop. You'll get a notification when the water is ready. |
| <img src="docs/screenshots/keep-warm.png" width="260" alt="Keep warm"> | **Tap the base** to keep the water warm after it heats, for 30 minutes up to 2 hours, or switch keep-warm off. The light on the base glows amber while it's keeping warm. |
| | **Tap the lid** to open the settings. |
| <img src="docs/screenshots/offline.png" width="260" alt="Offline"> | **"Offline"** just means the kettle is unplugged or out of Wi-Fi range. There's nothing to fix: it reconnects by itself when it's plugged back in. |

**From the panel:** the icon shows the water temperature and pulses while heating. Click it to open the kettle, or **middle-click** to start and stop without opening anything.

**Safety:** only start the kettle when it has water in it and is on its base. To be asked *"Is there water in the kettle?"* every time, turn that on in *Configure MyKettle… → General*.

## Settings

Tap the kettle's lid, or right-click the widget → **Configure MyKettle…**

| | |
|---|---|
| <img src="docs/screenshots/settings-help.png" width="420" alt="Help page"> | **Help**: a quick guide to the controls and what "Offline" means. |
| <img src="docs/screenshots/settings-kettle-setup.png" width="420" alt="Kettle Setup page"> | **Kettle Setup**: connection status, the setup wizard, diagnostics, and the raw data points the kettle reports (for troubleshooting). |

**General** has the panel, notification and safety options, and **Licences** lists every component and its licence.

## Install

You need KDE Plasma 6 and Python 3.9 or newer. Everything installs into your home folder; no root needed.

```bash
./install.sh
```

The installer starts a setup wizard. It walks you through getting the kettle's *Local Key* (which needs a free Tuya developer account), finds the kettle on your network, and works out which button does what. It takes about 10 minutes, once. Then right-click your panel or desktop → **Add or Manage Widgets…** → **MyKettle**.

👉 Full step-by-step guide, with troubleshooting: **[docs/SETUP.md](docs/SETUP.md)**

To update, run `./install.sh` again (your settings are kept), then restart Plasma with `systemctl --user restart plasma-plasmashell`. To remove MyKettle, run `./uninstall.sh`.

## For developers

```
install.sh / uninstall.sh
backend/mykettle.py        service + CLI (tinytuya, HTTP API on 127.0.0.1)
backend/setup_wizard.py    interactive terminal wizard
package/                   the Plasma 6 widget (org.kde.plasma.mykettle)
docs/SETUP.md              user guide
```

The `mykettle` command also works on its own: `mykettle status`, `mykettle set power on`, `mykettle set temp_set 80`, `mykettle doctor`.

Backend API (localhost only; `POST` requests must send the header `X-MyKettle-Token` with the contents of `~/.config/mykettle/api-token`, which the service creates and only your account can read):

* `GET  /api/status`: state, mapped roles and raw data points
* `POST /api/set`: `{"values": {"temp_set": 80, "power": true}}`; keys are role names or data-point numbers
* `POST /api/reload`: re-read the config file

## Licence

Copyright © 2026 Tony Ayre <me@tonyayre.net>

MyKettle is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY. See [LICENSE](LICENSE) for details.

To see the third-party libraries MyKettle uses and their licences, run `mykettle about`, choose *About MyKettle* in the setup wizard, or open *Configure MyKettle… → Licences* in the widget.

MyKettle is not affiliated with Tuya, SETTI+ or GÖTZE & JENSEN. All trademarks belong to their owners.
