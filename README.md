# app-rust-embassy

LED, button and serial demo in Rust on Embassy for the NUCLEO-F767ZI, running under the Lyra A/B bootloader.

It is `no_std` Rust without an allocator, and it behaves like the C FreeRTOS demo. Use it to see how a Rust application fits under a bootloader written in C.

## Features

- Rust 1.99.1 and the Embassy async executor (`embassy-stm32` 0.6)
- Async tasks for health, communication, button and LEDs, plus a debug log task
- Runs from either bootloader slot; the build also writes a bootloader image
- Seven LED patterns on LD1 and LD2; LD3 shows faults and failed health checks
- User button B1: a short press changes the pattern, a two-second press restores the defaults
- HWLINK serial protocol at 115200 or 921600 baud: status, LED control, baud rate, reset and entry to the bootloader
- After start-up only the health check feeds the watchdog; it confirms a new image after five seconds
- FlatBuffers codec that works in fixed buffers, without an allocator
- Crate versions locked in `Cargo.lock`
- Build fails above 128 KB of flash or 64 KB of RAM

## Status

A debug log recorded from a board is in the [overview](docs/overview.md). It shows version 0.1.0 starting on trial under BOOT and confirming itself after five seconds. The boot-contract check passes. No other bench results are recorded.

Known gaps:

- `make test` and the pipeline test stage do nothing here. Run `make test-host` instead.

## Requirements

- A NUCLEO-F767ZI board that already runs the Lyra [bootloader](https://github.com/soccentric-lyra/bootloader)
- A Linux host with Docker (usable without `sudo`), GNU Make, Git and Python 3
- A checkout of `bootloader` next to this repository, for the signing and upload tools
- `pyserial` and `cryptography` for Python, used by those tools
- Network access for the first build, which creates the container image

## Quick start

```bash
git clone https://github.com/soccentric-lyra/bootloader.git
git clone https://github.com/soccentric-lyra/app-rust-embassy.git
python3 -m pip install -r bootloader/tools/requirements.txt
cd app-rust-embassy
make setup    # check Docker; installs it if it is missing
make build
```

Connect the board over USB, then sign the image and upload it through the bootloader:

```bash
make flash PORT=/dev/ttyACM0
```

Leave out `PORT` to let the tool find the board. The build writes `build/embassy-app.elf`, `.bin` and `.hex`, and the bootloader image `build/embassy-app.img`.

## Usage

### Serial ports

| Port | Setting | Content |
|---|---|---|
| ST-LINK virtual COM port (USART3) | 115200 8N1 | HWLINK, a binary protocol used by the host tools |
| PG14, Arduino pin D1 (USART6) | 115200 8N1 | Readable debug log; needs a USB serial adapter |

`make serial` opens the ST-LINK port, so it does not show the debug log.

### Signing

`make flash` uses the bootloader's published development key. Anyone can sign with that key, so use it on the bench only. For a product, build the bootloader with your own key and pass `SIGN_KEY=/path/to/key.pem`.

### Settings

| Variable | Default | Purpose |
|---|---|---|
| `PORT` | found automatically | Serial port for `make flash` |
| `BOOTCTL` | `../bootloader/tools/bootctl.py` | Upload tool; the signing tool is taken from the same checkout |
| `SIGN_KEY` | development key | Key that signs the image |
| `SECURITY_COUNTER` | `3` | Anti-rollback value; must not be lower than that of the confirmed image on the board |
| `STM32_IMAGE` | `stm32-dev-rust:latest` | Container image |

To test rollback, build with the Cargo feature `fail-health`. The health check then fails on a trial start and the bootloader returns to the previous image.

## Commands

| Command | Purpose |
|---|---|
| `make build` | Build the firmware |
| `make rebuild` | Clean, then build |
| `make flash` | Build, sign, upload and activate |
| `make erase-all` | Erase the whole flash, bootloader included; asks first |
| `make reset` | Reset the board |
| `make probe` | Detect the ST-LINK and the chip |
| `make debug` | Build, load the ELF and open GDB at reset |
| `make gdbserver` | Start OpenOCD with GDB on port 3333 |
| `make serial` | Open the ST-LINK serial port |
| `make lint` | Run clippy with warnings as errors |
| `make fmt` | Format the code with rustfmt |
| `make docs` | Build rustdoc, private items included |
| `make size` | Show the firmware size |
| `make image` | Build the container image again |
| `make help` | List the main targets |

`make debug` writes the program without the bootloader's image records. Run `make flash` afterwards to return to a normal installation.

On Windows with Docker Desktop, commands that need the ST-LINK over USB do not work in the container. `make flash PORT=COM3` runs on the host, so it does not have this limit.

## Testing

```bash
make test-host       # HWLINK framing tests, run in the container
make boot-contract   # slot and metadata addresses against the BOOT layout
make image-check     # header of the built image; run make build first
```

## Repository layout

| Path | Contents |
|---|---|
| `src/main.rs` | Entry point and task wiring |
| `src/app/` | Health, comms, button and LED tasks |
| `src/board/` | Clock, bootloader hand-over, fault handler and identity |
| `src/protocol/` | HWLINK framing and FlatBuffers codec |
| `src/system/` | Task channels, debug log and build information |
| `linker/` | Memory layout |
| `protocol/` | HWLINK schema and the host test crate |
| `docker/`, `scripts/`, `ci/` | Build containers, build and check scripts, release packaging |

## How it fits

![How app-rust-embassy fits in](docs/diagrams/system.drawio.svg)

It runs under `bootloader`, whose tools sign and upload the image, and `bootloader-gui` clones, builds and flashes it. `validation-gui` can also control the demo over HWLINK; the two desktop tool links are not drawn.

## Documentation

- [Getting started](docs/getting-started.md)
- [Overview](docs/overview.md)
- [Build container](docker/README.md)
- [Changelog](CHANGELOG.md)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems as described in [SECURITY.md](SECURITY.md), not in a public issue.

## License

Dual licensed: AGPL-3.0-only ([LICENSE](LICENSE)) or a [proprietary license](LICENSE-PROPRIETARY.md). Third-party code keeps its own license.
