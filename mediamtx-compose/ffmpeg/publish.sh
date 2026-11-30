#!/bin/sh
# 카메라 입력을 H.264 로 인코딩해 MediaMTX 로 RTSP(TCP) publish 한다.
# MediaMTX 가 같은 스트림을 WebRTC/HLS/RTSP 로 재배포한다.
#
# 환경변수:
#   INPUT_MODE    v4l2 | rtsp                         (기본 v4l2)
#   V4L2_DEVICE   /dev/video0                          (v4l2 모드)
#   RTSP_SOURCE   rtsp://user:pass@ip:554/stream       (rtsp 모드)
#   VIDEO_SIZE    640x480
#   FRAMERATE     30
#   BITRATE       2000k
#   STREAM_PATH   cam1
#   MEDIAMTX_HOST mediamtx
set -eu

INPUT_MODE="${INPUT_MODE:-v4l2}"
VIDEO_SIZE="${VIDEO_SIZE:-640x480}"
FRAMERATE="${FRAMERATE:-30}"
BITRATE="${BITRATE:-2000k}"
STREAM_PATH="${STREAM_PATH:-cam1}"
MEDIAMTX_HOST="${MEDIAMTX_HOST:-mediamtx}"
TARGET="rtsp://${MEDIAMTX_HOST}:8554/${STREAM_PATH}"

# WebRTC 호환: H.264 baseline, B-frame 없음, 키프레임 주기 짧게.
ENC="-c:v libx264 -preset ultrafast -tune zerolatency -profile:v baseline -pix_fmt yuv420p \
-b:v ${BITRATE} -maxrate ${BITRATE} -bufsize ${BITRATE} -g $((FRAMERATE * 2)) -bf 0 -an"

while true; do
  echo "[publish] mode=${INPUT_MODE} -> ${TARGET}"
  if [ "$INPUT_MODE" = "rtsp" ]; then
    : "${RTSP_SOURCE:?RTSP_SOURCE 가 필요합니다}"
    # shellcheck disable=SC2086
    ffmpeg -hide_banner -loglevel warning -rtsp_transport tcp -i "$RTSP_SOURCE" \
      $ENC -f rtsp -rtsp_transport tcp "$TARGET" || true
  else
    V4L2_DEVICE="${V4L2_DEVICE:-/dev/video0}"
    # shellcheck disable=SC2086
    ffmpeg -hide_banner -loglevel warning -f v4l2 -framerate "$FRAMERATE" \
      -video_size "$VIDEO_SIZE" -i "$V4L2_DEVICE" \
      $ENC -f rtsp -rtsp_transport tcp "$TARGET" || true
  fi
  echo "[publish] ffmpeg 종료. 3초 후 재시도"
  sleep 3
done
