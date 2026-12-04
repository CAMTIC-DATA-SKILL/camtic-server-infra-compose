#!/bin/bash

# 설정 변수
DEVICE="/dev/video0"
RTSP_URL="rtsp://218.158.231.110:8554/cam1"

# FFmpeg 실행
ffmpeg -f v4l2 \
  -input_format mjpeg \
  -video_size 1280x720 \
  -framerate 30 \
  -i "$DEVICE" \
  -c:v h264_nvenc \
  -preset p1 \
  -tune ll \
  -profile:v baseline \
  -pix_fmt yuv420p \
  -b:v 2500k \
  -g 30 \
  -bf 0 \
  -f rtsp \
  -rtsp_transport tcp \
  "$RTSP_URL"
