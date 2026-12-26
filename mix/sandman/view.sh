# joined small copy, then sheets with the middle picture of every clip
ffmpeg -v error -y -r 24000/1001 -f concat -safe 0 -i list.txt -vf "crop=1440:1080,scale=240:180,setpts=N*1001/24000/TB" -r 24000/1001 -c:v libx264 -preset ultrafast -crf 14 small.mp4
