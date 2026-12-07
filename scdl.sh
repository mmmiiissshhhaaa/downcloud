#!/usr/bin/env bash
# Download one SoundCloud track as an MP3.
# Usage: scdl.sh <link> [output-folder]   (default folder: ~/Downloads)
# <link> can be a track URL, share/short link, private link, API URL,
# soundcloud:tracks:<id>, embed code, or share text containing one of these.
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "usage: $(basename "$0") <soundcloud-link> [output-folder]" >&2
  exit 1
fi

input=$1
dest=${2:-$HOME/Downloads}

for tool in yt-dlp ffmpeg curl; do
  command -v "$tool" >/dev/null || die "$tool is not installed"
done

# Pull the link out of whatever was pasted (plain link, share text, <iframe>).
link_re='(https?://)?([A-Za-z0-9-]+\.)*([Ss]ound[Cc]loud\.com|soundcloud\.app\.goo\.gl)/[^[:space:]"'\''<>]+'
if [[ ! $input =~ $link_re && $input =~ soundcloud:tracks:([0-9]+) ]]; then
  url="https://api.soundcloud.com/tracks/${BASH_REMATCH[1]}"
elif [[ $input =~ (^|[[:space:]\"\'\<\(])($link_re) ]]; then
  url=${BASH_REMATCH[2]}
else
  die "no SoundCloud link found in: $input"
fi

# Normalise: force https, lowercase the host, drop #fragment and trailing slash.
url=${url#http://}
url=${url#https://}
host=$(printf '%s' "${url%%/*}" | tr '[:upper:]' '[:lower:]')
url="https://$host/${url#*/}"
url=${url%%#*}
path=${url%%\?*}
query=${url#"$path"}
url="${path%/}$query"
# The player's URL needs the slash before its query string.
url=${url/\/player\?/\/player\/?}

# Short links from the app's Share button redirect to the real track URL.
if [[ $host == on.soundcloud.com || $host == soundcloud.app.goo.gl ]]; then
  url=$(curl -fsSL --max-time 30 -o /dev/null -w '%{url_effective}' "$url") ||
    die "couldn't open that short link (expired or mistyped?)"
  path=${url%%\?*}
  query=${url#"$path"}
  url="${path%/}$query"
fi

# Only the single-track and embed extractors are enabled, so playlists, albums
# and profiles are rejected. The query string is kept: it can hold the
# secret_token of a private track.
# The format filter skips 30-second previews, so paywalled tracks fail loudly
# instead of saving a snippet.
yt-dlp \
  --use-extractors 'soundcloud,SoundcloudEmbed' \
  -f 'bestaudio[format_id!*=preview]' \
  -x --audio-format mp3 --audio-quality 0 \
  --embed-metadata --embed-thumbnail \
  -P "$dest" -o '%(uploader)s - %(title)s.%(ext)s' \
  --print after_move:filepath --no-simulate \
  ${SCDL_PROGRESS:+--progress --newline --progress-template "download:PROG %(progress._percent_str)s"} \
  -- "$url" ||
  die "download failed. This needs a single track link (not a playlist, album or profile)"
