<p align="center">
  <img src="docs/icon.png" width="128" alt="DownCloud icon: a white USB stick with a download arrow on orange">
</p>

# DownCloud

A macOS menu bar app that saves a SoundCloud track as an MP3.

## Requirements

- macOS 26 or later
- Xcode 26 or later (to build)
- `brew install yt-dlp ffmpeg`

## Build and install

```sh
./build.sh
cp -R build/DownCloud.app /Applications/
```

If DownCloud is already installed, quit it and remove the old copy first.

## Using it

Click the USB icon in the menu bar, paste a track link and press Download.
Pull the "Saved" card to the left to clear it.

The downloader also works on its own:

```sh
./scdl.sh 'https://soundcloud.com/artist/track' [output-folder]
```

It accepts track, share, private, API and embed links. Playlists, albums and
profiles are refused, as are tracks that only offer a preview.

If downloads start failing, run `brew upgrade yt-dlp`.

Only download tracks you have the right to, such as your own uploads or ones
the artist allows. SoundCloud's terms restrict downloading otherwise.
