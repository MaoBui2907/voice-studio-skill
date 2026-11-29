# voice-studio

Skill cho agent dùng **TTS của runner** để làm voiceover: `VI = VieNeu v3 Nano` (Apache-2.0, 24 kHz), `EN = Supertonic 3` (code MIT + weights OpenRAIL-M, 44,1 kHz). Cả hai chạy offline trong image runner — không API cloud, không key.

## Trạng thái

**v1 — dùng được.** `SKILL.md` + `scripts/tts.sh` + `tests/selfcheck.sh` đã có, selfcheck PASS trong runner (HYP-268).

## Yêu cầu

- Runner có CLI `tts` trong `PATH` (hoặc đặt `TTS_BIN`).
- `ffprobe` trong `PATH` (đi kèm `ffmpeg`) — wrapper dùng để kiểm file ra.
- Không cần Node, không cần pip/npm install, không cần root.

```sh
tts --help
ffprobe -version | head -1
```

## Cài

Repo này là một Multica skill — import vào workspace, không clone để chạy:

```
Multica → Skills → Import → https://github.com/MaoBui2907/voice-studio-skill
```

Sau khi import, agent gọi `scripts/tts.sh` theo hướng dẫn trong `SKILL.md`. Không có bước build.

## Dùng

```sh
sh scripts/tts.sh --lang vi -o out/vi.wav "Xin chào, đây là bản thử."
printf '%s\n' "Đoạn một." "Đoạn hai." | sh scripts/tts.sh --lang vi -o out/vi.wav
sh scripts/tts.sh --lang vi -o out/nam.wav --voice "Minh Quân" "Nội dung."
sh scripts/tts.sh --lang en -o out/en.wav "Hello, this is a test."
```

Preset VI: nữ `Mai Anh` (mặc định), nam `Minh Quân`. Bảng voice đầy đủ + cách xử lý lỗi: xem `SKILL.md`.

## Verify offline

```sh
sh tests/selfcheck.sh
```

Sinh file thật, đo bằng `ffprobe`, kiểm cả ca âm tính (thiếu engine → exit `3`, không fallback) — tất cả qua wrapper, kèm ca so sánh exit code của wrapper với `tts`. Exit `0` = toàn bộ PASS. Không gọi mạng.

## License

| Ngôn ngữ | Engine | License |
| --- | --- | --- |
| `vi` | VieNeu v3 Nano | Apache-2.0 — https://github.com/pnnbao97/VieNeu-TTS |
| `en` | Supertonic 3 | Code MIT — https://github.com/supertone-inc/supertonic · Weights OpenRAIL-M — https://huggingface.co/Supertone/supertonic-3 |

Cả hai **được dùng cho video demo thương mại**. OpenRAIL-M yêu cầu giữ attribution, không dùng weights để train model khác, không dùng cho mục đích bị cấm (deepfake gây hại, impersonation). Đây là diễn giải của công ty, không phải tư vấn pháp lý — đọc license gốc trước chiến dịch lớn.

## Troubleshooting

| Exit | Nghĩa | Cách sửa |
| --- | --- | --- |
| `0` | OK | — |
| `1` | Text rỗng | kiểm kịch bản; stdin rỗng cũng vào ca này |
| `2` | Sai tham số / voice không tồn tại | `tts --help`; `cat $TTS_HOME/voices/<lang>.txt` |
| `3` | Ngôn ngữ không có engine trong image | image thiếu model — **không** đổi `--lang` (không fallback); báo lại môi trường |
| `4` | (wrapper) file ra sai: rỗng / sai sample rate / không mono / không `s16` | kiểm `TTS_VI_MODEL`/`TTS_EN_MODEL`/`TTS_HOME`; wrapper không ghi đè file |
| `5` | (wrapper) thiếu `tts` hoặc `ffprobe` | đặt `TTS_BIN=/path/to/tts`, hoặc cài `ffmpeg` |

Không retry y nguyên khi exit `1`/`2`/`3`.

Giới hạn đã biết:

- Chỉ nhận dạng `--lang vi`; `--lang=vi` bị từ chối rõ ràng (exit `2`) — `tts` cũng vậy.
- Nếu `TTS_BIN` là binary khác `tts` thật và nó ghi file dở rồi exit khác `0`, wrapper để nguyên file đó (không xoá dữ liệu người dùng). `tts` thật ghi file tạm rồi `mv` khi thành công.

## Ranh giới

- Skill **không** chứa model, không chứa logic suy luận. Model sống trong image runner.
- Nhạc nền/SFX: skill `audio-studio` (`MaoBui2907/audio-studio-skill`) — không sinh nhạc ở đây.
- Ghép hình / dựng video: `video-studio`, `hyperframes` — resample + pan mono→stereo làm ở bước dựng, không ở skill này.
- Không có API cloud/trả phí — VI và EN đều offline.
