import 'package:flutter_test/flutter_test.dart';
import 'package:health_tracker/gio_tap.dart';

void main() {
  test('Cộng đủ giờ tập thêm và hiển thị quá 24 giờ', () {
    final start = DateTime(2026,12,13,8);
    final total = congGio(99*3600+45*60,start,start.add(const Duration(minutes:40)));
    expect(dongHo(total),'100:25:00');
    expect(()=>congGio(0,start,start),throwsStateError);
  });
  test('Một tháng theo lịch và ngày cuối tháng', () {
    expect(themThang(DateTime(2026,12,13),1),DateTime(2027,1,13));
    expect(themThang(DateTime(2028,1,31),1),DateTime(2028,2,29));
  });
  test('Đo ban đầu, khóa khi tập và chỉ mở một lượt', () {
    expect(choPhepDo(null,false),isTrue);
    expect(choPhepDo(null,true),isFalse);
    expect(choPhepDo({'phien':'a','duoc_do':true},true),isFalse);
    expect(choPhepDo({'duoc_do':true},true),isTrue);
    expect(choPhepDo({'da_do':true,'duoc_do':false},false),isFalse);
  });
}
