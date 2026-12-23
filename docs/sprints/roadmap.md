# SnapCal — roadmap

App số 3 trong portfolio. Bắt đầu 3/2027. Ngày dưới đây là dự kiến.

| Sprint | Thời gian | Trạng thái | Mục tiêu |
|---|---|---|---|
| [sprint-01](sprint-01.md) | 3/2027 | **Sắp mở** | Phase 0 (setup, scaffold từ FitPix, CI) + Phase 1 (chụp ảnh → ước tính calo → nhật ký bữa ăn → tổng kết ngày) |
| sprint-02 | 4/2027 | Chưa mở | Phase 2 (lịch sử + biểu đồ tuần, món yêu thích, nhập tay + tìm trong CSDL dinh dưỡng, xuất CSV) |
| sprint-03 | 5/2027 | Chưa mở | Phase 3 (paywall, giới hạn lượt quét miễn phí, fair-use cho Pro, backend kiểm entitlement) + Phase 4 (icon, ký, R8, privacy policy, Data safety, khai báo Health apps, store listing 5 ngôn ngữ) → Internal testing |
| sprint-04 | 6/2027 | Chưa mở | Launch: closed testing → production |

## Mốc
- Cuối 3/2027: Phase 0–1 chạy trên máy thật (bản debug).
- Cuối 5/2027: AAB ký thật (R8) lên **Internal testing**.
- 6/2027: **Closed testing** đủ số tester và số ngày Play yêu cầu (kiểm tra con số hiện
  hành trong Play Console), sửa lỗi tester báo; rồi **production** theo từng nấc
  (ví dụ 20% → 50% → 100%).

## Cần An chốt trước khi mở sprint-01
- applicationId: đã chốt 2026-12-23, `com.snapcallabs.snapcal` (không đổi được sau lần upload đầu).
- Cách nhận diện món ăn: theo `docs/pipeline/00-brief.md` (cloud AI qua proxy hay on-device).
- Gói lifetime: đã chốt 2026-12-23, bỏ khi ra mắt (`docs/pipeline/03-monetisation-decisions.md`).
