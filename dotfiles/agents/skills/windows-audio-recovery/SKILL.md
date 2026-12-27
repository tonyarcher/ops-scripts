---
name: windows-audio-recovery
description: Diagnose and recover broken Windows audio (Realtek codec wedged or disabled) without guessing or repeated device recycling
---

# Windows audio recovery

Use when audio stops working on this machine after a device or service
restart, or when a test sound "plays" but nothing is heard. The usual cause is
a wedged or disabled Realtek codec, not a wrong default device.

## Diagnose in this order

1. Confirm the default playback endpoint and the render devices:
    ```powershell
    Get-PnpDevice -Class AudioEndpoint | Format-Table Status, FriendlyName
    Get-PnpDevice -Class MEDIA | Format-Table Status, Problem, FriendlyName
    ```
    The expected output device is **Speakers (Realtek(R) Audio)**.
2. Check the services:
    ```powershell
    Get-Service Audiosrv, AudioEndpointBuilder
    ```
    Both should be Running.
3. Read the System event log around the time the audio stopped. An event
   saying `audiodg.exe` blocked removal of the Realtek driver means the
   restart script recycled the codec while the engine held it.

## Fix

- **Problem code 22** means the device is disabled, not dead. In an
  elevated shell:
    ```powershell
    Get-PnpDevice -Class MEDIA -FriendlyName 'Realtek(R) Audio' |
      Enable-PnpDevice -Confirm:$false
    ```
    Or by instance ID: `pnputil /enable-device "<instance id>"`.
- If the endpoint and services are fine but the amp stays silent, reboot.
  That is the reliable fix for a wedged amp.
- `windows/scripts/restart-audio.ps1` in ops-scripts is the intended
  restart helper (`-NoPause` for unattended runs). Run it at most once per
  attempt. After suspend, the Cirrus amp often dies and the tiny
  motherboard speaker takes over ("no speaker found" on boot); this recurs
  on every resume, so a logon-triggered elevated task `RestartAudioOnResume`
  can automate the fix. It needs admin to register.

## Guardrails

- Do not disable/enable the codec repeatedly. Each cycle can leave it
  disabled again and adds event-log noise.
- Do not conclude "hardware failed" from silence alone. Check the PnP problem
  code first.
- Do not kill `audiodg.exe` by hand.
- A non-elevated shell cannot restart the audio services. Report that instead
  of retrying.
