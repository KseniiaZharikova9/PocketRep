#!/bin/zsh
# Makes the pictures for ExerciseMotion: 20 frames of every clip of the app, 5 in a row. Needs ffmpeg.
# Grey JPEG, because it takes the least memory to open: the clips have no colour, and iOS gives a widget only about 30 MB.
set -euo pipefail
cd "${0:a:h}/.."

frames=20 row=5 width=333 height=222 quality=3
clips=PocketRep/Resources/ExerciseDemos
pictures=PocketRepWidgets/Resources/ExerciseMotion

mkdir -p $pictures
for clip in $clips/*.mp4; do
    name=${clip:t:r}
    seconds=$(ffprobe -v error -show_entries format=duration -of csv=p=0 $clip)
    ffmpeg -v error -y -i $clip -vf "fps=$frames/$seconds,scale=$width:$height,tile=${row}x$((frames / row)),format=rgb24,format=gray" \
        -frames:v 1 -q:v $quality $pictures/$name.jpg
done
