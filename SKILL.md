---
name: voice-studio
description: Làm voiceover (giọng nói) hoàn toàn offline bằng TTS có sẵn trong runner — VI = VieNeu v3 Nano (24 kHz, 11 giọng), EN = Supertonic 3 (44,1 kHz, 10 giọng). Dùng khi cần lời đọc cho video short, explainer, promo, podcast, audiobook ngắn, hoặc cần giọng nam/nữ VI–EN thay đổi theo kịch bản; có wrapper kiểm file ra bằng ffprobe và selfcheck đo được. Không dùng cho nhạc nền/SFX (skill audio-studio), không dùng cho giọng hát có giai điệu, không có TTS cloud.
---

# Voice Studio (v1)

Skill công ty để agent làm **voiceover** bằng TTS của runner. Model nằm trong image runner, skill chỉ là lớp hướng dẫn + wrapper gọi CLI `tts`. Không model, không logic suy luận trong repo này.

## Khi nào dùng

- Lời đọc cho video short / promo / explainer / onboarding / social clip.
- Podcast hoặc audiobook ngắn cần giọng đọc ổn định, không cần thu người thật.
- Cần đổi giọng nam/nữ, đổi ngôn ngữ VI ↔ EN theo kịch bản.
- Cần chạy offline, không gửi text ra dịch vụ ngoài.

## Khi nào không dùng

- **Nhạc nền, bed nhạc, SFX** → skill `audio-studio` (Tone.js, 16 style đóng). Skill này không sinh nhạc.
- **Giọng hát có giai điệu, cover, remix** → không phải TTS; skill này đọc văn bản, không hát.
- **Ghép hình** → `video-studio` / `hyperframes`. Skill này chỉ sinh WAV.
- **TTS cloud/trả phí, cloning giọng người thật, đa ngôn ngữ ngoài VI/EN** → ngoài phạm vi v1.
- Cần model sinh giọng tuỳ biến/expressive mạnh (cảm xúc, cười, thở) → engine hiện có không đáp ứng.

## Cài đặt

Không cài gì. Runner đã có `tts` (`/usr/local/bin/tts`) và `ffprobe`. Kiểm tra:

```sh
tts --help
ffprobe -version | head -1
```

Nếu `tts` không có trong `PATH` của môi trường hiện tại thì skill này không dùng được — báo lại thay vì tự cài đặt.

## Cách dùng

Wrapper (khuyến nghị — có kiểm file ra):

```sh
# text ngắn, truyền làm tham số
sh scripts/tts.sh --lang vi -o out/vi.wav "Xin chào, đây là bản thử."

# kịch bản dài: đọc từ stdin (không truyền TEXT, hoặc TEXT là "-")
printf '%s\n' "Đoạn một." "Đoạn hai." | sh scripts/tts.sh --lang vi -o out/vi.wav

# giọng nam
sh scripts/tts.sh --lang vi -o out/nam.wav --voice "Minh Quân" "Nội dung."

# tiếng Anh
sh scripts/tts.sh --lang en -o out/en.wav "Hello, this is a test."
```

Gọi thẳng CLI (khi không cần kiểm ffprobe):

```sh
tts --lang vi -o out/vi.wav "Xin chào"
echo "Đoạn một. Đoạn hai." | tts --lang vi -o out/vi.wav
```

Cú pháp đầy đủ:

```
tts --lang vi|en -o OUT.wav [--voice NAME] [TEXT ...]
```

- `--lang` **bắt buộc**, chỉ nhận `vi` hoặc `en`. Không có ngôn ngữ mặc định.
- `-o` / `--out` bắt buộc.
- Không có TEXT (hoặc TEXT `-`) → đọc từ stdin. **Dùng stdin cho kịch bản dài**, tránh giới hạn độ dài tham số dòng lệnh.
- `--voice` bỏ trống → giọng mặc định của ngôn ngữ (`vi` = `Mai Anh`, `en` = `M1`).

## Preset giọng

Preset công ty cho VI — **cùng engine, cùng weights**, chỉ đổi `--voice` nên chất lượng và sample rate y hệt nhau:

| Vai | Voice | Ghi chú |
| --- | --- | --- |
| Nữ mặc định | `Mai Anh` | mặc định của engine `vi` |
| Nam mặc định | `Minh Quân` | dùng khi cần giọng nam |

Đổi preset chỉ là đổi một chuỗi, không cần cấu hình gì thêm. Không tự thêm preset mới khi chưa có duyệt của CTO.

### Voice `vi` (11)

`Adam` · `Ái Hân` · `Mỹ Duyên` · `Đức Trí` · `Hữu Quân` · `Xuân Tiên` · `Mai Anh` · `Trúc Ly` · `Anh Khôi` · `Minh Quân` · `Mạnh Dũng`

### Voice `en` (10)

`F1` `F2` `F3` `F4` `F5` (nữ) · `M1` `M2` `M3` `M4` `M5` (nam)

Danh sách thật của image: `$TTS_HOME/voices/vi.txt` và `$TTS_HOME/voices/en.txt`.

## Định dạng ra và hệ quả khi ghép video

| Ngôn ngữ | Sample rate | Kênh | Mẫu |
| --- | --- | --- | --- |
| `vi` | 24000 Hz | mono | s16 |
| `en` | 44100 Hz | mono | s16 |

Hệ quả:

- **VI và EN lệch sample rate.** Ghép hai ngôn ngữ trong cùng timeline phải resample về một rate chung (thường 48000 Hz cho video) — làm ở bước dựng (`video-studio` / `hyperframes` / ffmpeg), **không** ở skill này.
- **Mono.** Nếu video/ bed nhạc stereo thì pan/dup mono sang stereo ở bước dựng.
- **Không chuẩn hoá loudness ở skill này.** Chuẩn hoá âm lượng (ví dụ −14 LUFS) làm ở bước mix cùng nhạc nền.

## Xử lý lỗi

| Exit | Nghĩa | Làm gì |
| --- | --- | --- |
| `0` | OK, file đã tạo | dùng file |
| `1` | Text rỗng | kiểm lại kịch bản; **không** sinh file |
| `2` | Sai tham số hoặc voice không tồn tại | đọc lại cú pháp / danh sách voice; sửa lệnh, **không** retry y nguyên |
| `3` | Ngôn ngữ đó không có engine trong image | **dừng** — báo thiếu engine; **không fallback** sang ngôn ngữ kia |
| `4` | (chỉ wrapper) file ra sai định dạng / rỗng / không đọc được | kiểm `TTS_VI_MODEL` / `TTS_EN_MODEL` / `TTS_HOME`; **không** sửa hay ghi đè file |
| `5` | (chỉ wrapper) thiếu `tts` hoặc `ffprobe` trong `PATH` | đặt `TTS_BIN`, hoặc báo môi trường thiếu |

Quy tắc:

- **Không fallback.** Exit `3` nghĩa là image thiếu engine — đọc tiếng Việt bằng engine tiếng Anh (hoặc ngược lại) cho ra file rác và che mất lỗi môi trường. Không bao giờ tự chuyển `--lang`.
- **Không retry mù.** Exit `1`/`2` là lỗi input: retry y nguyên chỉ tốn thời gian. Chỉ retry khi lỗi rõ ràng là tạm thời, và ghi lại số lần.
- Exit khác `0` thì **không** dùng file ra (kể cả khi file tồn tại từ lần chạy trước — xoá hoặc đổi tên trước khi chạy lại nếu cần chắc chắn).

Giới hạn đã biết:

- Wrapper chỉ chuyển tiếp dạng `--lang vi`, không nhận `--lang=vi` (báo lỗi rõ, exit `2`). `tts` cũng không nhận dạng `=`.
- Nếu `TTS_BIN` trỏ binary khác `tts` thật và binary đó ghi một phần file rồi exit khác `0`, wrapper để nguyên file dở (không xoá — để không phá dữ liệu người dùng). `tts` thật ghi file tạm rồi `mv` khi thành công, nên không xảy ra.

## License từng model

| Ngôn ngữ | Engine | Code | Weights | Dùng cho video demo thương mại |
| --- | --- | --- | --- | --- |
| `vi` | VieNeu v3 Nano | Apache-2.0 | Apache-2.0 (cùng repo) | Được, kèm giữ notice license |
| `en` | Supertonic 3 | MIT | OpenRAIL-M | Được, nhưng có điều kiện (xem dưới) |

Nguồn license gốc:

- VieNeu-TTS — https://github.com/pnnbao97/VieNeu-TTS (Apache License 2.0)
- Supertonic — https://github.com/supertone-inc/supertonic (code MIT); model card weights: https://huggingface.co/Supertone/supertonic-3 (OpenRAIL-M)

Điều kiện OpenRAIL-M (weights Supertonic 3) khi dùng cho video thương mại:

- **Được** dùng thương mại, kể cả video quảng cáo/bán hàng.
- **Phải** giữ attribution + bản license khi redistribute model/code liên quan. Audio sinh ra dùng bình thường; repo này không redistribute weights.
- **Không được** dùng weights/model để train model TTS khác.
- **Không được** dùng cho mục đích bị cấm trong Phụ lục OpenRAIL (deepfake gây hại, lừa đảo, impersonation trái phép…).
- Không tuyên bố hay ngụ ý audio do Supertonic/Supertone bảo trợ hay chứng thực nội dung của bạn.

> Đây là **diễn giải của công ty**, không phải tư vấn pháp lý. Trước khi dùng cho chiến dịch thương mại lớn, đọc nguyên văn license ở link trên và để CEO/CTO xác nhận.

Apache-2.0 (VieNeu) đơn giản hơn: dùng thương mại tự do, chỉ cần giữ notice và không kiện ngược về patent.

## Ràng buộc và ranh giới

- **Offline 100%.** Engine đặt `HF_HUB_OFFLINE=1`, không gọi mạng. Không có API cloud, không key, không tính phí theo request.
- **Skill không chứa model, không chứa logic suy luận.** Model sống trong image runner tại `$TTS_HOME` (mặc định `/usr/local/lib/pi-runner/tts`). Không copy model dir vào repo.
- **Không sửa engine.** Spec/engine thuộc HYP-164/HYP-167; skill chỉ gọi CLI.
- **Không đổi `--lang` để "chữa cháy".** Xem quy tắc không fallback ở trên.
- Wrapper không `eval`, không dynamic-exec, không tải gì từ mạng.

## Biến môi trường

| Biến | Mặc định | Ý nghĩa |
| --- | --- | --- |
| `TTS_BIN` | `tts` | đường dẫn CLI tts, nếu không nằm trong `PATH` |
| `TTS_HOME` | `/usr/local/lib/pi-runner/tts` | chứa `engines.conf` + `voices/<lang>.txt` |
| `TTS_VI_MODEL` | theo `engines.conf` | override model dir cho riêng `vi` |
| `TTS_EN_MODEL` | theo `engines.conf` | override model dir cho riêng `en` |

Chỉ đổi các biến này khi debug hoặc kiểm ca âm tính. Sản xuất: để mặc định.

## Tự kiểm

```sh
sh tests/selfcheck.sh
```

In `PASS`/`FAIL` từng ca kèm lý do, exit `!= 0` nếu có `FAIL`. 15 ca: sinh `vi` + `en` thật và đo bằng `ffprobe`, đọc text dài qua stdin, **mọi ca âm tính đều đi qua wrapper** — thiếu engine `vi`/`en` → exit `3` không sinh file không fallback, text rỗng → exit `1`, voice sai → exit `2`, `--lang fr` → exit `2`, so sánh `rc` của `tts` với `rc` của wrapper cho từng ca để bắt wrapper nuốt exit code, wrapper chặn file sai định dạng → exit `4`, thiếu `tts` → exit `5`.
