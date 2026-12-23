#!/bin/bash
# Usage: encode.sh FRAMES_DIR score.wav OUT_DIR   (expects 3840x2160 rgb48 .raw frames 0000-0359)
set -euo pipefail
F=$1; A=$2; O=$3; mkdir -p "$O"; T=$(mktemp -d)
n=$(ls "$F"/[0-9][0-9][0-9][0-9].raw | wc -l); [ "$n" = 360 ] || { echo "expected 360 frames, found $n"; exit 1; }
IN=(-f rawvideo -pix_fmt rgb48le -video_size 3840x2160 -framerate 24 -i -)
C="scale=out_color_matrix=bt709:out_range=tv:flags=lanczos+accurate_rnd+full_chroma_int,format=yuv420p"
TAG=(-color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv)
META=(-metadata title="Claude Opus 6.0 - unofficial concept teaser" -metadata comment="Fan-made concept film. Not an Anthropic release.")
frames() { cat "$F"/[0-9][0-9][0-9][0-9].raw; }
Q="ffmpeg -hide_banner -loglevel error -y"
# 4K master, two-pass so the grain gets an even budget
frames | $Q "${IN[@]}" -vf "$C" -c:v libx264 -preset fast -profile:v high -tune grain -b:v 46M -maxrate 80M -bufsize 80M -pass 1 -passlogfile "$T/p" "${TAG[@]}" -an -f null -
frames | $Q "${IN[@]}" -i "$A" -vf "$C" -c:v libx264 -preset fast -profile:v high -tune grain -b:v 46M -maxrate 80M -bufsize 80M -pass 2 -passlogfile "$T/p" "${TAG[@]}" \
  -c:a aac -b:a 320k -shortest -movflags +faststart "${META[@]}" "$O/claude-opus-6-concept-teaser-4k.mp4" &
frames | $Q "${IN[@]}" -i "$A" -vf "scale=1920:1080:flags=lanczos,$C" -c:v libx264 -preset slow -profile:v high -b:v 14M -maxrate 24M -bufsize 24M "${TAG[@]}" \
  -c:a aac -b:a 256k -shortest -movflags +faststart "${META[@]}" "$O/claude-opus-6-concept-teaser-1080p.mp4" &
wait; rm -rf "$T"
