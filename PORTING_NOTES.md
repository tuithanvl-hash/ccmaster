# CCAster — bản port iOS 12 rootful (thử nghiệm)

> **Chưa được biên dịch hay chạy thử trên thiết bị.** Môi trường tạo bản port không có
> Theos/clang/máy iOS 12. Mọi thay đổi đã được kiểm tra tĩnh (cân bằng `{}`, `%group/%hook/%end`,
> tên group, thứ tự khai báo) nhưng cần build thật trên CI của bạn và thử trên máy.

## Đã đổi

**Đóng gói rootful iOS 12**
- `Makefile`: bỏ `THEOS_PACKAGE_SCHEME = rootless`, `TARGET = iphone:clang:14.5:12.0` (dùng đúng SDK 14.5 mà CI đang tải),
  `ARCHS = arm64`, thêm `-Wno-error` và tắt các cảnh báo availability. Bỏ link `ControlCenterServices`/`SpringBoardUIServices`
  (code chỉ tra cứu class lúc chạy bằng `NSClassFromString`).
- `control`: `Architecture: iphoneos-arm`, `Depends: firmware (>= 12.0), firmware (<< 13.0), mobilesubstrate, preferenceloader`,
  package id `com.futur3sn0w.ccaster.ios12`.
- `prefs/`: nút Respring dùng chữ thay vì SF Symbol (iOS 12 không có), `sbreload` ở `/usr/bin`, fallback `killall -9 SpringBoard`.

**API iOS 13–16 đã thay bằng bản kiểm tra lúc chạy** (mỗi cái gọi thẳng trên iOS 12 đều gây `unrecognized selector` → SpringBoard crash → Safe Mode):
- `CALayer.cornerCurve` (32 chỗ) → `CCASetContinuousCorners()`
- `UIImage systemImageNamed:` / `UIImageSymbolConfiguration` / `imageWithTintColor:` / `imageByApplyingSymbolConfiguration:`
  → category `cca_*` + icon vẽ bằng CoreGraphics khi không có SF Symbols (plus, minus, xmark, power, chevron, heart, circle, sun, speaker, lưới 2x2)
- `UIBlurEffectStyleSystem*Material*` → ánh xạ về Dark/Light trên iOS 12
- `UIButtonConfiguration` (nút "Add a Control") → `UIButton` cổ điển có insets tương đương
- `UISheetPresentationController` (trang "Add a Control") → page sheet thường, **thêm nút Cancel** (iOS 12 không có vuốt xuống để đóng)
- `overrideUserInterfaceStyle`, `UISearchBar.searchTextField` → `@available` / KVC

## Lưới an toàn để không vào Safe Mode

1. **Chỉ nạp trên iOS 12** và chỉ khi có `CCUIModularControlCenterOverlayViewController`.
2. **Mỗi nhóm hook chỉ bật khi class và mọi selector bị hook đều tồn tại** (`CCAHookTargetAvailable`). Thiếu một cái → nhóm đó bị bỏ qua
   và ghi log, không crash. Tính năng nào dựa vào class riêng của iOS 16 (`MRUNowPlaying*`, v.v.) sẽ tự tắt.
3. **Mọi method trong hook và trong class của tweak được bọc `@try/@catch`** (233 method). Nếu code ném exception
   (ví dụ selector private không có trên iOS 12) thì ghi log; trong hook sẽ gọi `%orig` để giữ hành vi gốc.
   Các block `dispatch_async/after` lên main queue (54 chỗ), 32 block completion của animation/observer và callback prefs cũng được bọc.
4. **Crash guard**: mỗi lần nạp, tweak "arm" file `/var/mobile/Library/Caches/com.futur3sn0w.ccaster.guard.plist`;
   sau 25 giây SpringBoard còn sống thì "disarm". Nếu lần khởi động sau vẫn thấy trạng thái armed (tức SpringBoard đã chết),
   CCAster tự tắt (`Enabled = NO`) thay vì lặp lại crash. Bật lại trong Settings → CCAster.
   Lưu ý: respring thủ công trong vòng 25 giây sau khi nạp cũng bị tính là "chưa ổn định".
5. **Guard chế độ chỉnh sửa**: file `/var/mobile/Library/Caches/com.futur3sn0w.ccaster.editing` chỉ tồn tại khi Control Center đang ở chế độ chỉnh sửa.
   Nếu lần nạp sau thấy file này (SpringBoard chết khi đang chỉnh sửa), chức năng chỉnh sửa bị tắt cho **bản build đó**
   (bản build mới sẽ thử lại). Mỗi bước bật chỉnh sửa còn ghi dòng `crumb ...` vào `CCAster.log`, dòng cuối cùng cho biết crash ở bước nào.
6. **Công tắc khẩn cấp**: tạo file `/var/mobile/.ccaster_disable` (qua SSH/Filza) thì tweak không nạp.
7. **Log**: `/var/mobile/Library/Logs/CCAster.log` — ghi nhóm hook nào được bật/bỏ qua và mọi exception đã bắt.
8. **Chẩn đoán crash**: exception Objective-C không ai bắt được và tín hiệu SIGSEGV/SIGBUS/SIGABRT... được ghi vào `CCAster.log`
   (tên + lý do exception, call stack) rồi chuyển tiếp cho handler cũ (Safe Mode của Substrate vẫn hoạt động như trước).
9. **Class dump**: `/var/mobile/Library/Logs/CCAster-classes.txt` (ghi đè mỗi lần nạp) — liệt kê class `CC*` và method của các class Control Center
   mà tweak phụ thuộc, để khớp bản port với iOS 12 thật.

## Sửa theo video thử nghiệm trên máy iOS 12
- Module **cố định** của iOS 12 (Connectivity, Now Playing, Orientation Lock, Do Not Disturb, Screen Mirroring, Brightness, Volume)
  không hiện nút xóa nữa: hệ thống luôn dựng lại chúng, nên "xóa" chỉ để lại ô đen trống (ghost).
- Nút xóa vẽ dấu "−" trực tiếp (trước đó hiện vòng tròn rỗng).
- Mở "Add a Control" không còn bị tính là Control Center đang đóng (tránh bị đá khỏi chế độ chỉnh sửa).
  (Giả thuyết từ video; cần xác nhận trên máy.)

## Lỗi đã tìm ra từ log (SIGSEGV khi vào chế độ chỉnh sửa)
Log cho thấy `FATAL SIGNAL 11` ngay ở module cố định đầu tiên (`ConnectivityModule`) trong `applyEditingToModule`.
Nguyên nhân: sau khi bỏ nút xóa cho module cố định, biến `remove` là `nil` nhưng code vẫn gọi
`objc_setAssociatedObject(remove, ..., giá trị khác nil, ...)`; trên iOS 12 lời gọi này với đối tượng `nil` làm SpringBoard crash.
Đã sửa: chỉ vào khối nút xóa khi nút đã tồn tại hoặc tạo được, và mọi lời gọi `objc_setAssociatedObject` (225 chỗ)
đi qua `CCASetAssociated()` bỏ qua đối tượng `nil`.

## Vị trí tùy chỉnh và trang 2 (từ video + log)
- **Nguyên nhân:** hook trung tâm `-[CCUIModuleCollectionViewController layoutView:layoutRectForSubview:]` (áp vị trí/kích thước tùy chỉnh,
  khoảng cách giữa các trang, và ghi lại ô gốc của từng module) nằm chung nhóm với `moduleLayoutSizeForContentModuleContext:forOrientation:`.
  iOS 12 có hook thứ nhất nhưng không có hook thứ hai, nên cơ chế "chỉ bật khi đủ mọi selector" đã bỏ qua **cả nhóm**.
  Hậu quả: module thả vào vị trí mới bị layout gốc kéo về chỗ cũ, và không có ô gốc nào được ghi lại nên tweak không biết trang nào còn chỗ.
- **Đã sửa:** tách thành hai hook độc lập; thêm cách nhận diện module qua `childViewControllers` nếu iOS 12 không có khóa KVC
  `moduleContainerViewByIdentifier`; ghi log `layoutRect ...` cho vài lần đầu.
- **Thêm control ở trang 2:** trang đích được chốt ngay lúc bấm "Add a Control" (log `add control: target page N`),
  không tính lại sau khi trang sheet đã che Control Center.

## Giới hạn đã biết

- `@try/@catch` chỉ bắt exception Objective-C. Lỗi con trỏ (SIGSEGV), crash trong block của `UIView animate…completion:`
  hoặc trong code của Apple vẫn có thể làm SpringBoard crash.
- Layout engine (lưới module, phân trang, chế độ chỉnh sửa) được viết quanh API nội bộ của Control Center iOS 16.
  Nếu iOS 12 khác selector, nhóm hook tương ứng sẽ bị bỏ qua và tính năng đó **không hoạt động** (nhưng không crash).
  Xem log để biết nhóm nào bị bỏ qua.
- `ARCHS = arm64`: chạy trên A7–A11 (iPhone 5s–X, checkra1n). Máy A12+ (XS/XR trở lên) dùng arm64e ABI cũ của iOS 12
  nên dylib này sẽ không được nạp (an toàn, không crash) — cần toolchain Xcode ≤ 11 để build arm64e.
- Chưa có LICENSE trong source gốc; hãy kiểm tra với tác giả trước khi phát hành lại.

## Build

```sh
make clean package FINALPACKAGE=1
```
CI cần `theos/sdks/iPhoneOS14.5.sdk` (như hiện tại). Cài `.deb` bằng dpkg/Filza, respring, rồi mở `CCAster.log`.
