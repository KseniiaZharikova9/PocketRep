#!/bin/zsh
# Makes the pictures for ExerciseMotion: 20 frames of every clip of the app, 5 in a row. Needs ffmpeg.
set -euo pipefail
cd "${0:a:h}/.."

frames=20 row=5 width=333 height=222 quality=60
clips=PocketRep/Resources/ExerciseDemos
pictures=PocketRepWidgets/Resources/ExerciseMotion
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir -p $pictures
for clip in $clips/*.mp4; do
    name=${clip:t:r}
    seconds=$(ffprobe -v error -show_entries format=duration -of csv=p=0 $clip)
    ffmpeg -v error -y -i $clip -vf "fps=$frames/$seconds,scale=$width:$height,tile=${row}x$((frames / row))" -frames:v 1 $work/$name.png
    sips -s format heic -s formatOptions $quality $work/$name.png --out $pictures/$name.heic > /dev/null
done
