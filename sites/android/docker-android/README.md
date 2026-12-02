# Docker Android (local emulator)

Runs an Android emulator in Docker using [budtmo/docker-android](https://github.com/budtmo/docker-android).
Provides noVNC web UI and ADB for installing/pushing APKs. Data is persisted in a Docker volume so app logins survive restarts.

## Why this image

- **Docker Desktop on Windows/Linux/macOS compatible**: runs an emulator inside the container (no binder/ashmem kernel modules required).
- **Redroid was not chosen**: Redroid needs `/dev/binder` support; Docker Desktop's LinuxKit kernel does not expose it.

## Resource warning

Android emulator is heavy. This setup is best with >=4GB RAM allocated to Docker Desktop and KVM acceleration. Without KVM (typical on Docker Desktop Windows/Hyper-V), expect slow boot and high CPU.

**Current machine blocker (Docker Desktop VM ~2GB RAM, no /dev/kvm):** budtmo's emulator checks host RAM and requires >=2048 MiB; on a 2GB Docker Desktop VM it fails with "Available system RAM is not enough...". Increase Docker Desktop VM memory to >=4GB (Docker Desktop Settings > Resources) then `docker compose up -d --force-recreate`.

## Quick start

```bash
cd sites/android/docker-android
cp .env.example .env
docker compose up -d
docker compose logs -f
```

- Web UI (noVNC): http://localhost:6080
- ADB: `adb connect localhost:5555`

## Install an APK (e.g. Twitter/X)

1. Download the APK you want (from a trusted source) to your machine, e.g. `twitter.apk`.
2. Connect ADB and install:

```bash
adb connect localhost:5555
adb devices
adb install -r path/to/twitter.apk
```

Or use the helper:

```bash
python sites/android/docker-android/install_apk.py path/to/twitter.apk
```

3. Open the app in the noVNC UI at http://localhost:6080 and sign in.

## Durability / keeping login

The compose file mounts a named volume `android-emulator-data` at `/home/androidusr`. This preserves emulator/device state across:

- `docker compose stop/start`
- `docker compose down` + `up` (volume kept)
- Container recreation

It is **lost** if you run `docker compose down -v` or delete the `android-emulator-data` volume.

## Useful commands

```bash
docker compose ps
docker compose logs -f
docker compose stop
docker compose start
docker compose down          # keeps data volume
docker compose down -v       # DESTRUCTIVE: deletes login/app data
adb connect localhost:5555
adb shell
adb install -r app.apk
adb push local.file /sdcard/
```

## Notes / limitations

- **No KVM on typical Docker Desktop Windows**: emulator runs in software mode; slow.
- **Memory**: increase Docker Desktop VM memory if boot fails or apps crash.
- **Google Play Services**: depends on image tag; many emulator images do not include Play Store. Install APKs directly via ADB.
- **Graphics**: software rendering; some apps may render poorly.
- **Security**: do not expose ADB port 5555 beyond localhost. APKs are your responsibility; install only trusted APKs.
- **ARM APKs on x86 emulator**: may not work depending on image; prefer x86/x86_64 APKs when available.
