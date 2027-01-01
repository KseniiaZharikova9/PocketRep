#!/bin/zsh
# Makes the pictures for ExerciseMotion: 50 small frames of every clip of the app, 10 in a row. Needs ffmpeg.
# JPEG, because an iPhone denies widgets the video decoder that HEIC needs. Grey, because the clips have no colour.
set -euo pipefail
cd "${0:a:h}/.."

frames=50 row=10 width=222 height=148 quality=6
clips=PocketRep/Resources/ExerciseDemos
pictures=PocketRepWidgets/Resources/ExerciseMotion

mkdir -p $pictures
for clip in $clips/*.mp4; do
    name=${clip:t:r}
    seconds=$(ffprobe -v error -show_entries format=duration -of csv=p=0 $clip)
    ffmpeg -v error -y -i $clip -vf "fps=$frames/$seconds,scale=$width:$height,tile=${row}x$((frames / row)),format=rgb24,format=gray" \
        -frames:v 1 -q:v $quality $pictures/$name.jpg
done
