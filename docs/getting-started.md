# Getting started

## Prerequisites

- Docker and GNU make
- A NUCLEO-F767ZI board
- A checkout of `bootloader` next to this repository (its `tools/bootctl.py` and signing key are used by `make flash`)

## Build

```bash
scripts/docker-dev.sh build   # build the container image once
scripts/build.sh              # build inside the container
```

## Run

```bash
make flash PORT=/dev/ttyACM0  # sign and upload through the bootloader
make serial                   # ST-LINK virtual COM port console
```

## Test

```bash
make test-host       # HWLINK framing tests on the host
make boot-contract
make image-check
```

## Troubleshooting

- On Windows with Docker Desktop, targets that need the ST-LINK over USB (flashing over SWD, debug, serial) cannot run in the container. Flash with `make flash PORT=COM3` or the bootloader GUI instead.
