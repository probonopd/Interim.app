# Interim.app

[Interim](https://github.com/DiegoGomezDeck/Interim), the Xerox Alto emulator, as a Gershwin app.

The emulator is the unchanged `Interim` submodule; everything else is ours.

Pick a disk off the shelf. It runs on an Alto standing on a desk, with a working keyboard, keyset, mouse and disk drive. The pictures in `Art/` are rendered from our own model of the machine; `tools/render-art.py` says how to make them again. No photograph is part of them.

## Build

```bash
git clone --recurse-submodules https://github.com/probonopd/Interim.app
```

```bash
cd Interim.app && make
```

```bash
sudo make install
```

`make install` installs into the System domain. `make check` runs the tests; those that need an X display are skipped without one.

## Requirements

* GNUstep (gui, back, make) and clang with libstdc++
* zlib and libdispatch; on Linux also ALSA (`libasound2-dev`)
* To get disks: bash, git, curl, unzip, uncompress, gunzip, perl, patch, shasum, awk and a C compiler.
  A few demos build their disk on this computer, which also needs make and clang++.

## Disks and ROMs

They are Xerox's and are not part of this project. The app downloads them when a demo
first needs them into `~/Library/ApplicationSupport/Interim`, checking them against
upstream's checksums. Preferences shows their size and removes them.

- Most demos (18 of the 25 highlights among them) get only the PROMs and their own
  disk, about 3 MB.
- The other disks are put together from whole archives. The first such demo downloads
  about 220 MB and needs 2 GB of free space while unpacking. About 550 MB stay, with
  the disks of every demo.

`Sources.txt` lists where single files come from. Regenerate it after updating the
emulator, from a Library that has just run upstream's `fetch-resources.sh`:

```bash
python3 -I tools/list-sources.py FOLDER/resources Interim > Sources.txt
```

## Updating the emulator

```bash
git submodule update --remote Interim
```

Then rebuild and run `make check`.

## License

BSD-2-Clause. The submodule keeps its own license (MIT).
