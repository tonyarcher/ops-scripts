# Docker maintenance

Host-level Docker upkeep, not application code. Docker never garbage-collects
build cache, dangling images, stopped containers, or unused volumes, so repeated
deploys grow the daemon's disk until something prunes it.

This folder is the ops-scripts home for that maintenance. The webapp-workbench
repo documents the trigger in `deploy/AGENTS.md` but does not own the script:
the same cleanup applies to every project on the machine.

## Script

```
python cron/docker/cleanup.py                  # cache older than 7 days + dangling images
python cron/docker/cleanup.py --dry-run        # print what would run
python cron/docker/cleanup.py --max-image-gb 40
```

Safe by default: it only removes build cache older than `--days` and dangling
images. `--containers` and `--volumes` are opt-in and destructive. Every Docker
command has a hard timeout, so a wedged daemon fails the run instead of hanging
it.

## Cron (prod)

The prod box (`thinkpad.lan`) keeps the stack and its images, so it runs the
job weekly with a month of cache and a generous image cap:

```
15 4 * * 0 /home/tony/bin/docker-cleanup.py --days 30 --max-image-gb 40 >> /home/tony/.local/state/docker-cleanup.log 2>&1
```

Install: copy `cleanup.py` to `/home/tony/bin/docker-cleanup.py`, `chmod +x` it,
then add the line with `crontab -e`. A user crontab needs no service restart;
cron picks it up on its next minute. Keep the cap above the stack's real image
set so routine deploys are never pruned.

## Our code vs not our code

- Our code: `webapp-workbench` apps, the deploy tasks, and the S3 publish
  timeout in `buildSrc/.../S3Publish.kt`. Bugs there get code fixes and tests.
- Not our code: Docker, SeaweedFS, and Postgres. Do not patch them. Configure
  them, prune their state, and pin versions.
