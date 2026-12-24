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

## Tiến độ (24/12/2026)

### Đã xong
| Hạng mục | Trạng thái | Ghi chú |
|---|---|---|
| Midgard nền | Xong | Đảo tất định theo seed, 8 biome trong `data/biomes`, thời tiết/ngày đêm/cực quang, lưu và hồi sinh tại trại. |
| LAND | Xong | `IslandGenerator` có 3 vùng đất: đảo gốc, đầm Myrkmýrr (`swamp`) và rìa Múspell (`desert`, gồm thảo nguyên khô/sand/oasis/ember); cây, đá, thú xếp theo từng vùng. |
| LIFE | Xong | 18 loài trong `data/animals`, 15 kiểu bầy trong `Wildlife.PACKS`, đàn hiền/đàn săn mồi, chim và bướm nền; thú rơi da/thịt/cá/tuyến độc/máu troll/bụi hồn. |
| PHYSICS | Xong | Xẻng đào/đắp (`Digger`, `DugSoil`, `World.dig`), đất lở và độ sâu giới hạn, khoá chân nhà/rễ cây; `GroundMarks` + `ScorchMap` cho dấu đào, vết cháy lan, tàn lửa và hồi đất; `GpuField` cho gợn nước và cỏ bị đè. |
| CRAFT | Xong | 29 công thức, 6 nhóm, 5 trạm + tay không, 8 đồ nghề, 6 trang bị, 38 vật phẩm và 14 món ăn; vật liệu mới đều có nguồn từ đào, đá, cây và thú; xếp mẻ ở trạm và tự mặc đồ chế ra. |
| UI | Xong | Túi đồ 3 cột cho đủ vật liệu/đồ nghề/thức ăn/sử thi, tự ẩn HUD khi mở; bảng chế tạo, vòng chọn đồ nghề, biểu tượng riêng cho toàn bộ món; đã sửa chồng chữ, đè nhãn và lỗi tam giác biểu tượng. |
| Kiểm thử | Xong | 13 bộ kiểm thử đạt (scatter, guards, harvest, wildlife, building, survival, combat, player, audio, boss, creatures, magic, saga); smoke cảnh `main` headless và ảnh chụp GPU túi đồ/chế tạo/vòng đồ nghề đều đạt. `tests/wildlife_suite.gd` đã kiểm tra đủ `Wildlife.PACKS`. |
| Cửu Giới: hạ tầng đổi cõi | Chưa | Chưa có `WorldState` riêng từng cõi, cổng Bifröst, màn hình chuyển cõi hay `WorldState` nhiều đảo. |
| 8 cõi còn lại | Chưa | Mới có khung thiết kế; Muspelheim và Niflheim là hai cõi làm trước để thử hạ tầng. |

### Việc tiếp theo
1. Chơi thử có màn hình để chỉnh cảm giác xẻng/cuốc, cân lại giá chế tạo và kiểm tra đạo cụ gắn đúng tay.
2. Làm nền tảng Cửu Giới: cổng Bifröst, chuyển cõi, lưu riêng từng cõi và màn hình chuyển cõi.
3. Hoàn chỉnh Muspelheim và Niflheim: cảnh, sinh vật, quái, boss riêng, vật liệu, nhạc và lời saga.
4. Làm tiếp Jotunheim, Alfheim, Svartalfheim, rồi Vanaheim, Helheim và cuối cùng là Asgard với Fenrir.
