#!/bin/sh
# dead_voices.sh <folder with moan1.mp3 .. breath3.mp3>: the raw ElevenLabs takes (2026-12-27) made ready for the game.
# The rumble under a man's voice is cut (70 Hz), the silent lead is cut so the sound lands with its moment, the end fades,
# and every take is brought to the same peak (0.7), so that configs/Audio's volumes mean the same thing for each.
#   out: assets/Audio/Dead/dead_moan_1..3, dead_hurt_1..3, dead_last_1..2 (.ogg)
IN="$1"; OUT="$(dirname "$0")/../../assets/Audio/Dead"; mkdir -p "$OUT"
one() { # take, name, lead to cut, length, fade
	F="highpass=f=70,highpass=f=70,atrim=start=$3:duration=$4,asetpts=PTS-STARTPTS,afade=t=in:d=0.012,afade=t=out:st=$(awk "BEGIN{print $4-$5}"):d=$5"
	PEAK=$(ffmpeg -i "$IN/$1.mp3" -af "$F,volumedetect" -f null - 2>&1 | sed -n 's/.*max_volume: \(.*\) dB/\1/p')
	GAIN=$(awk "BEGIN{print -3.1-($PEAK)}")
	ffmpeg -y -loglevel error -i "$IN/$1.mp3" -af "$F,volume=${GAIN}dB" -ac 1 -c:a libvorbis -q:a 6 "$OUT/$2.ogg"
	echo "$2 peak was $PEAK dB"
}
one moan1 dead_moan_1 0.38 2.2 0.7
one moan3 dead_moan_2 0.50 2.2 0.7
one moan4 dead_moan_3 0.32 2.0 0.7
one grunt2 dead_hurt_1 0.16 0.5 0.2
one grunt3 dead_hurt_2 0.33 0.5 0.2
one grunt4 dead_hurt_3 0.37 0.55 0.2
one breath2 dead_last_1 0.24 1.7 0.8
one breath3 dead_last_2 0.18 1.7 0.8
