/*
 * Shared shell commands for the widget and its settings pages, so every
 * "Run Setup Wizard…" button behaves the same.
 * SPDX-FileCopyrightText: 2026 Tony Ayre <me@tonyayre.net>
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
.pragma library

// Exit code of setupWizardCommand() when no terminal emulator was found.
var NO_TERMINAL = 127

// Opens `mykettle setup` in the first terminal emulator that is installed.
function setupWizardCommand() {
    return 'export MYKETTLE_FROM_WIDGET=1; M="$HOME/.local/bin/mykettle"; ' +
        'if command -v konsole >/dev/null; then konsole --hide-menubar -p tabtitle=MyKettle -e "$M" setup; ' +
        'elif command -v kgx >/dev/null; then kgx -- "$M" setup; ' +
        'elif command -v gnome-terminal >/dev/null; then gnome-terminal -- "$M" setup; ' +
        'elif command -v x-terminal-emulator >/dev/null; then x-terminal-emulator -e "$M" setup; ' +
        'elif command -v xterm >/dev/null; then xterm -e "$M" setup; ' +
        'else exit ' + NO_TERMINAL + '; fi'
}
