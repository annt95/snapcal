# Sprint 01 — Setup + lõi: chụp ảnh món ăn → ước tính calo → nhật ký bữa ăn

## Mục tiêu
Repo có luật cho agent, brief, scaffold Flutter lấy từ FitPix (core + pro), CI xanh. Sau
sprint này người dùng chụp hoặc chọn ảnh bữa ăn, xem calo + macro dạng **khoảng ước tính**,
sửa khẩu phần / món, lưu vào nhật ký trên máy và xem tổng kết trong ngày — chạy được trên
máy thật (bản debug).

Tài liệu: brief `docs/pipeline/00-brief.md`, plan `docs/pipeline/02-plan.md` (sẽ viết),
Data Safety `docs/store/data_safety.md`, luật `AGENTS.md` (nhất là "Responsible design").

## Out-of-scope
iOS, paywall và giới hạn lượt quét (sprint-03), lịch sử / biểu đồ / CSDL dinh dưỡng
(sprint-02), store listing.

## Quy ước
- Mã ticket `SNC-NN`. **Một ticket = một PR**, tiêu đề có mã ticket; tick ô và ghi quyết
  định/kết quả ngay trong PR đó. ⚠ làm trước.
- Nghiệm thu chung mỗi ticket code: CI xanh (`dart format`, gen-l10n đồng bộ, `flutter
  analyze`, `flutter test`, manifest allow-list) và không vi phạm mục "Responsible design"
  trong `AGENTS.md`.
- `[owner]` = chỉ An làm được (Play Console, RevenueCat, backend, API key, máy thật, quyết
  định). `[swarm]` = Claude feature swarm (review song song QA + security + performance,
  sửa qua coder). `[agy]` = Claude lead giao cho Antigravity CLI (docs, chuỗi, test, sửa
  lỗi nhỏ; xem mục "Claude and `agy`" trong `AGENTS.md`). Không tag = Claude lead làm,
  hoặc giao lại cho `agy` ghi rõ trong ticket.
- PR `[swarm]` / Claude: vòng `agy` review → Claude sửa → review lại (tối đa 3 vòng). Chỉ
  khi hết nhận xét high/medium và CI xanh mới tự merge; trường hợp còn lại hoặc PR thêm
  dependency, đổi stack, đụng signing/secrets, release thì hỏi An (xem "Review loop" trong
  `AGENTS.md`); PR `[agy]`: Claude lead review. Không ai push thẳng `main`.
- Secrets (keystore, `key.properties`, RevenueCat key, AI key) không bao giờ vào repo.

## Tickets

### A — Setup (Phase 0)
- [x] **SNC-01** [swarm] Luật repo + brief: `AGENTS.md`, `CLAUDE.md`, `TASKS.md`, roadmap,
  file này, bản nháp `docs/store/data_safety.md`, `docs/pipeline/00-brief.md`.
  Nghiệm thu: `AGENTS.md` nêu sprint hiện tại. Kết quả: PR `chore/snapcal-setup`.
- [x] ⚠ **SNC-02** [swarm] Scaffold Flutter chép từ FitPix: `lib/core` (theme, router, prefs,
  killable isolate) + feature pro (paywall, entitlement, free limits, RevenueCat), ARB 5
  ngôn ngữ, manifest chỉ có quyền cho phép. Kết quả: PR #2 (analyze / test xanh trên CI và
  máy lead). Chưa kiểm "app mở được trên máy thật": để lại cho SNC-13.
  Nghiệm thu: `flutter analyze` / `flutter test` xanh; app mở được trên máy.
- [x] **SNC-03** [swarm] CI: `ci.yml` (quyền `contents: read`) chạy format, kiểm l10n,
  analyze, test, manifest allow-list, build release AAB với R8. Kết quả: PR #2.
- [ ] **SNC-04** [owner] Chốt applicationId (đề xuất `com.snapcallabs.snapcal`; không đổi
  được sau lần upload đầu).
- [ ] **SNC-05** [owner] Nếu brief chọn cloud AI: tạo project backend + API key của nhà
  cung cấp AI, chốt backend nằm ở `backend/` hay repo riêng. Đã chốt 2026-12-20: Gemini
  3.1 Pro, Vercel `snapcal-proxy` (Root Directory `backend`, region `sin1`), code ở
  `backend/`. Còn lại: An tạo project + env `GEMINI_API_KEY` (Sensitive), `GEMINI_MODEL`.

### B — Lõi (Phase 1)
- [x] **SNC-06** [swarm] Chụp / nhập ảnh: camera trong app (chỉ xin `CAMERA` khi mở camera,
  không micro) hoặc Android Photo Picker; thu nhỏ ảnh trong isolate.
  Nghiệm thu: không có `READ_MEDIA_*` / `READ_EXTERNAL_STORAGE`; test kích thước ảnh.
  Kết quả: PR snc-06-capture
- [ ] ⚠ **SNC-07** [swarm, cần SNC-05 nếu cloud] Ước tính calo theo cách brief đã chọn
  (proxy backend hoặc model on-device). Key không bao giờ nằm trong app. Chia 3 PR:
  SNC-07a (domain + parser trong app), SNC-07b (`backend/` proxy Vercel), SNC-07c
  (client HTTP trong app + Data Safety). Proxy không lưu và không log ảnh, body hay
  header của request.
  Nghiệm thu: trả về danh sách món + khoảng calo + macro; lỗi mạng / không nhận ra món có
  thông báo rõ ràng; unit test phần parse kết quả.
  SNC-07a PR #9, SNC-07b PR #10 (chờ An duyệt devDependency), SNC-07c PR #11.
  Tick SNC-07 khi cả ba đã merge.
- [x] **SNC-08** [swarm] Màn kết quả: khoảng calo (vd. "450–600 kcal") + macro, nhãn
  "ước tính", sửa khẩu phần và món, disclaimer "không phải tư vấn y tế".
  Nghiệm thu: unit test tính khoảng theo khẩu phần; widget test có nhãn ước tính.
  Kết quả: PR #12.
- [x] **SNC-09** [swarm] Nhật ký bữa ăn lưu trên máy (thêm / sửa / xoá).
  Kết quả: PR #13.
- [x] **SNC-10** [swarm] Tổng kết ngày: tổng khoảng calo + macro, chữ và màu trung tính
  (không cảnh báo đỏ "vượt"), chế độ "ẩn số".
  Kết quả: PR #14.
- [x] **SNC-11** [swarm] Onboarding: cổng tuổi 18+, disclaimer, mục tiêu tuỳ chọn không bao
  giờ gợi ý dưới 1.200 kcal; mục tiêu thấp do người dùng nhập phải có cảnh báo + xác nhận.
  Cài đặt có link tài nguyên hỗ trợ.
  Nghiệm thu: unit test ngưỡng 1.200 kcal và luồng xác nhận.
  Kết quả: PR #15 (link hỗ trợ D7 tạm dùng findahelpline.com, An xem lại sau).
- [x] **SNC-12** [agy → lead + swarm review (agy unavailable)] Chuỗi ARB vi / id / es / pt cho các màn SNC-06..11 theo bản en.
  Kết quả: PR #16.
- [ ] **SNC-13** [owner] Chạy thử trên máy thật: chụp 10 bữa ăn khác nhau, ghi kết quả.
