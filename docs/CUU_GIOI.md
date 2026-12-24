# Cửu Giới: khung thiết kế

Người chơi yêu cầu chủ đề Cửu Giới. Midgard là đảo đang có; tám cõi còn lại treo trên cành và rễ Yggdrasil.

## Luật chung
- Đi lại bằng **cổng Bifröst**: vòng đá rune cầu vồng trên Midgard, mỗi cõi mở bằng một chìa khoá rune chế tạo hoặc nhận từ boss.
- **Mỗi lúc chỉ nạp một cõi**, mỗi cõi là một đảo riêng (bán kính khoảng 220-300 m), nên FPS và bộ nhớ ngang hiện nay.
- Hình dạng, cây cối, trại của Midgard giữ nguyên theo seed. File lưu cũ nạp vào là đang ở Midgard.
- `WorldState` giữ riêng cho từng cõi: cây đã đốn, hố đã đào, nhà đã dựng. Túi đồ và chỉ số người chơi dùng chung.
- Ngã ở cõi khác thì tỉnh lại ở giường tại Midgard; đồ không mất.
- Mỗi cõi phải nhận ra ngay từ một ảnh chụp: bầu trời, màu chủ đạo, cây cỏ, địa hình và sinh vật riêng. Không cõi nào được xám hay trống.
- Từ cõi nào nhìn lên cũng thấy Yggdrasil ở một góc khác.

## Chín cõi
| Cõi | Cảnh | Sinh vật hiền và huyền bí | Quái | Boss | Vật liệu riêng |
|---|---|---|---|---|---|
| **Midgard** | đảo hiện tại, thêm đầm Myrkmýrr và rìa sa mạc Múspell | hươu, gấu, Ratatoskr, bạch lộc | draugr, xương cung thủ, quái đầm | Hrímnir (đã có) | gỗ, đá, sắt |
| **Muspelheim** | sông dung nham, tháp bazan, trời đỏ vàng | chim tàn lửa | quỷ lửa, chó than, rết cát | Surtr, kiếm lửa | than hồng, thép lửa |
| **Niflheim** | băng xanh thẫm, hang tinh thể, cực quang | cáo tuyết, cá voi linh hồn | sói sương, hồn băng | Níðhöggr, rồng gặm rễ | băng vĩnh cửu |
| **Jotunheim** | núi khổng lồ, thông cao gấp ba, thác nước | voi ma mút, đại bàng lớn | troll, jötunn | Þrymr, vua khổng lồ | xương khổng lồ |
| **Alfheim** | rừng phát sáng bạc và hồng, hoa khổng lồ, hồ gương | álfar, hươu ánh sáng, bướm lớn | nhện ánh trăng, tiên sa ngã | Nữ chúa Bóng Trăng | bụi linh, tơ trăng |
| **Svartalfheim** | hang động khổng lồ, nấm sáng, đường hầm mỏ, lò rèn cổ | người lùn thợ rèn (đổi đồ) | golem đá, dơi quặng | Fáfnir, rồng canh vàng | mithril, đá quý |
| **Vanaheim** | đồng lúa vàng, rừng ấm, sông ngoằn ngoèo, vườn cổ | lợn vàng Gullinbursti, mèo rừng của Freyja | thần rừng nổi giận, ong khổng lồ | Hộ Vệ Rễ Cổ | hạt giống thần, mật vàng |
| **Helheim** | bờ sông Gjöll, cầu vàng, sương lục tím, đèn hồn | linh hồn lang thang, ngựa ba chân | draugr vua, hồn ma, chó Garmr con | Garmr và bóng của Hel | sắt hồn |
| **Asgard** | đảo mây, điện vàng, cầu Bifröst | valkyrie, hai quạ của Odin, dê của Thor | einherjar thử thách | Fenrir, trận cuối | vàng thần |

## Thứ tự mở
1. Sau Hrímnir: Muspelheim và Niflheim (lửa và băng, chọn cõi nào trước cũng được).
2. Jotunheim, Alfheim, Svartalfheim.
3. Vanaheim, Helheim.
4. Đủ tám rune: Asgard, trận cuối với Fenrir, kết saga.

## Thứ tự làm
1. Nền tảng: đổi cõi, lưu riêng từng cõi, cổng Bifröst, màn hình chuyển cõi. Muspelheim và Niflheim hoàn chỉnh để thử khung.
2. Ba cõi tiếp theo, rồi ba cõi cuối. Mỗi cõi chỉ coi là xong khi có đủ cảnh, sinh vật, quái, boss, vật liệu, nhạc và lời saga.

Mỗi boss phải có đòn riêng và cách đánh riêng, không đổi màu boss cũ.

## Trạng thái (24/12/2026)
- Đợt 1 (LAND, PHYSICS, CRAFT, LIFE) đã xong trên đĩa: năm vùng đất với pack cây/thú riêng (15 kiểu bầy), đào/đắp bằng xẻng, dấu đất đào và cháy lan, gợn nước và cỏ bị đè, bảng chế tạo + trạm + đồ mặc, vòng chọn đồ nghề.
- Vật liệu mới có nguồn: lông/thịt/da/tuyến độc từ thú, sợi/quả/feather từ cây bụi, quặng sắt/đất sét/than hồng từ đào và đá núi lửa.
- Đã chạy lại các bộ kiểm thử LAND/PHYSICS/CRAFT/LIFE (scatter, guards, harvest, wildlife, building, survival, combat, player, audio, boss, creatures, magic, saga): đạt. `tests/wildlife_suite.gd` cập nhật kỳ vọng từ 4 kiểu bầy cũ lên đủ `Wildlife.PACKS`.
- Smoke cảnh main headless: đạt (vào cảnh, cầm xẻng, đào/đắp đất, dấu đất + vết cháy, chế tạo xẻng, mở/đóng bảng chế tạo, vòng chọn đồ nghề).
- Việc tiếp: chơi thử có màn hình để chỉnh cảm giác xẻng/cuốc, cân lại giá chế tạo và kiểm tra mô hình đạo cụ đã đặt đúng tay.
