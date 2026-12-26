# Guide: home automation and cameras

## Use this for
Home Assistant, Mosquitto, Frigate and Wyze Bridge, and how they work together.

## What it is
- **Home Assistant** runs the home: lights, sensors, schedules. Many devices reach it through **Mosquitto**,
  the message broker (a post office for small messages between devices and apps, using MQTT on port 1883).
- **Frigate** records cameras and spots people and cars. It sends what it sees through Mosquitto, and Home
  Assistant reacts to it.
- **Wyze Bridge** turns Wyze cameras into normal video streams that Frigate can record.
- If Mosquitto is down, sensors and camera events stop reaching Home Assistant even though each app looks fine.

Facts for safe keeping (each app's profile has the details):
- Home Assistant makes its own backups (Settings > System > Backups) into its `backups` folder. They are
  encrypted by Home Assistant; that key belongs with the owner's recovery keys. `secrets.yaml` and `.storage`
  hold tokens and passwords, so the helper always encrypts its copy.
- Home Assistant's history database (`home-assistant_v2.db`) and Frigate's (`frigate.db`) are never copied live.
- Frigate's `config.yml` often holds camera passwords inside camera links. Its recordings live in the media
  folder, a shared folder the owner decides about (usually not worth keeping).
- Wyze Bridge keeps its sign-in in template variables; nothing in its folder needs keeping.

## How to tell
- Images or names match `home-assistant`, `mosquitto`, `frigate`, `wyze-bridge` profiles.
- Port 1883 (MQTT) open on Mosquitto; Frigate on 5000; Home Assistant on 8123.

## When something is wrong: look first
1. Which apps does the helper show failing? If Mosquitto fails, start there.
2. Home Assistant's own view: Settings > System > Repairs, and Settings > System > Logs.
3. Mosquitto: `docker logs --tail 50 mosquitto` shows clients connecting or being refused.
4. A camera missing in Frigate: does its stream work in Wyze Bridge's own page first?
5. Home Assistant backups: Settings > System > Backups shows the date of the newest one.

## Never suggest
- Turning off Mosquitto's passwords, or opening port 1883 or camera streams to the internet.
- Deleting the history database to save space. Home Assistant has its own keep setting (`recorder`) the owner can change.
- Sharing camera links, which can hold passwords.

## Sources
`containers/apps/home-assistant.conf`, `mosquitto.conf`, `frigate.conf`, `wyze-bridge.conf` (sources inside each).
