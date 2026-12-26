#!/bin/bash
# calm.sh TAKES OUT: the seven takes of the opening made calmer (docs/systems/Opening.md, "The words")
T="$1"; O="$2"; mkdir -p "$O"
make() { n=$1; tempo=$2; soft=$3; shift 3; k=0; in=""; f=""
 for p in "$@"; do IFS='-:' read a b w <<< "$p"
  f="$f[0:a]atrim=$a:$b,asetpts=PTS-STARTPTS,afade=t=in:d=0.03,areverse,afade=t=in:d=0.06,areverse,rubberband=tempo=$tempo:pitch=0.985:transients=smooth:formant=preserved:pitchq=quality,apad=pad_dur=$w[s$k];"; in="$in[s$k]"; k=$((k+1)); done
 # the edge of the voice taken down, a little warmth under it, the loud words brought nearer the quiet ones, a small stone room
 ffmpeg -v error -y -i "$T/$n.mp3" -filter_complex "$f${in}concat=n=$k:v=0:a=1,highpass=f=65,equalizer=f=170:t=q:w=0.9:g=1.8,equalizer=f=3100:t=q:w=1.0:g=-$soft,highshelf=f=6500:g=-3,deesser=i=0.25,acompressor=threshold=-26dB:ratio=2:attack=25:release=260,aecho=0.8:0.5:90|170:0.10|0.06[o]" -map "[o]" -ar 44100 "$O/_$n.wav"
 L=$(ffmpeg -hide_banner -i "$O/_$n.wav" -af ebur128 -f null - 2>&1 | grep -E "^ +I:" | tail -1 | awk '{print $2}')
 G=$(awk -v l=$L 'BEGIN{print -25.4-l}')
 ffmpeg -v error -y -i "$O/_$n.wav" -af "volume=${G}dB,alimiter=limit=0.7:level=disabled" -ar 44100 -b:a 192k "$O/opening_$n.mp3"; rm "$O/_$n.wav"; }
# line, how fast, how much of the edge is taken, then the pieces: from-to:rest after it
make 1 0.92 2.5 0.10-1.42:0.42 1.42-3.76:0.6 &
make 2 0.93 2.5 0.02-5.28:0.6 &
make 3 0.92 2 0.12-1.76:0.6 &
make 4 0.95 3 0.12-2.19:0.20 2.19-5.28:0.6 &
make 5 0.94 3 0.04-2.64:0.6 &
make 6 0.90 4 0.10-2.16:0.6 &
make 7 0.92 2.5 0.10-2.68:0.30 2.68-5.60:0.7 &
wait
