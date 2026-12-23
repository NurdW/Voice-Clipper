// SPDX-License-Identifier: GPL-3.0-or-later
//! The mute flag and the recorder switches.
//!
//! A file existing == muted. That is intentionally dumb: it means `clipctl
//! mute`, the GUI button, and a KDE keyboard shortcut can all flip the same
//! switch without any of them having to talk to the listener process. Every
//! other toggle here uses the same trick for the same reason.

use std::fs;
use std::io::ErrorKind;
use std::path::Path;

use anyhow::Result;

use crate::config::{self, muted_flag};

/// Write or remove a flag file — presence of the file *is* the switch. Every
/// toggle here uses this trick so the CLI, the GUI, and a keyboard shortcut can
/// flip the same switch without talking to the listener process.
/// Removing a file that is already gone is success, not an error.
fn set_flag(path: &Path, body: &[u8], flagged: bool) -> Result<()> {
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
    }
    if flagged {
        fs::write(path, body)?;
    } else if let Err(e) = fs::remove_file(path) {
        // Removing a file that is already gone is success, not an error.
        if e.kind() != ErrorKind::NotFound {
            return Err(e.into());
        }
    }
    Ok(())
}

pub fn is_muted() -> Result<bool> {
    Ok(muted_flag()?.try_exists()?)
}

pub fn set_muted(muted: bool) -> Result<()> {
    set_flag(&muted_flag()?, b"muted\n", muted)
}

pub fn toggle() -> Result<bool> {
    let now = !is_muted()?;
    set_muted(now)?;
    Ok(now)
}

/// Whether the microphone goes on the recording. On unless you turn it off,
/// so the flag file records the exception and the default needs no file.
pub fn gsr_mic_enabled() -> Result<bool> {
    Ok(!config::gsr_no_mic_flag()?.try_exists()?)
}

pub fn set_gsr_mic(on: bool) -> Result<()> {
    set_flag(&config::gsr_no_mic_flag()?, b"no mic\n", !on)
}

/// Whether desktop and game audio goes on the recording.
pub fn gsr_desktop_enabled() -> Result<bool> {
    Ok(!config::gsr_no_desktop_flag()?.try_exists()?)
}

pub fn set_gsr_desktop(on: bool) -> Result<()> {
    set_flag(&config::gsr_no_desktop_flag()?, b"no desktop audio\n", !on)
}

/// Human label for the two audio switches, shared by the CLI status and the GUI
/// so the two can never disagree about what the flags mean.
pub fn audio_label(mic: bool, desktop: bool) -> &'static str {
    match (mic, desktop) {
        (true, true) => "mic + desktop",
        (true, false) => "mic only",
        (false, true) => "desktop only",
        (false, false) => "none (silent video)",
    }
}

/// Whether the listener should keep GPU Screen Recorder running. Off unless
/// you turn it on — see `config::gsr_auto_flag` for why it is opt-in.
pub fn gsr_auto_enabled() -> Result<bool> {
    Ok(config::gsr_auto_flag()?.exists())
}

pub fn set_gsr_auto(on: bool) -> Result<()> {
    set_flag(&config::gsr_auto_flag()?, b"keep gsr running\n", on)
}

/// The clip length chosen for GPU Screen Recorder, if one ever has been.
/// `None` means never set, so the caller falls back to the default.
pub fn gsr_seconds() -> Option<u32> {
    let raw = fs::read_to_string(config::gsr_seconds_file().ok()?).ok()?;
    raw.trim().parse().ok()
}

pub fn set_gsr_seconds(secs: u32) -> Result<()> {
    let path = config::gsr_seconds_file()?;
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
    }
    fs::write(&path, format!("{secs}\n"))?;
    Ok(())
}
