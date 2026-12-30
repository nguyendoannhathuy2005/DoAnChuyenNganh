// Các chương trình là gợi ý mục tiêu, không dự báo kết quả cơ thể.
class Goal {
  final String id, name, description, pattern, accent;
  final int months;
  final Map<String, dynamic>? edition;
  factory Goal.fromEdition(Map<String, dynamic> r) => Goal(
    r['id'],
    r['ten'],
    r['months'],
    r['mo_ta'],
    r['pattern'],
    r['accent'],
    r,
  );
  const Goal(
    this.id,
    this.name,
    this.months,
    this.description,
    this.pattern,
    this.accent, [
    this.edition,
  ]);
}

Map<String, Map<String, dynamic>> revisions = {};
const lengths = [1, 2, 3, 6, 9, 12, 18, 24];
const goals = <Goal>[
  Goal(
    'start',
    'Những bước chân đầu tiên',
    1,
    'Dành vài phút mỗi ngày để vận động đều hơn.',
    'walk easy legs move',
    'march heel',
  ),
  Goal(
    'desk',
    'Rời ghế, nhẹ vai',
    1,
    'Đổi tư thế sau nhiều giờ bên bàn làm việc.',
    'move walk upper easy',
    'shoulder side',
  ),
  Goal(
    'steady',
    'Vững vàng từng bước',
    2,
    'Luyện thăng bằng với các động tác có điểm tựa.',
    'balance legs easy walk',
    'calf side',
  ),
  Goal(
    'home',
    'Khỏe ngay tại nhà',
    2,
    'Tận dụng khoảng trống nhỏ, ghế chắc và một bức tường.',
    'easy core legs upper',
    'wall seat',
  ),
  Goal(
    'walk',
    'Đi xa hơn mỗi tuần',
    3,
    'Xen kẽ bước đi thư thả với các đoạn nhanh vừa sức.',
    'walk legs walk balance',
    'walk heel',
  ),
  Goal(
    'breath',
    'Bền sức mỗi ngày',
    3,
    'Rèn sức bền với các buổi vận động toàn thân xen kẽ.',
    'cardio walk full move',
    'knee march',
  ),
  Goal(
    'lean',
    'Nhẹ bước, bền sức',
    3,
    'Kết hợp bài sức mạnh và đi bộ để hỗ trợ kiểm soát cân nặng.',
    'full walk legs cardio',
    'seat walk',
  ),
  Goal(
    'posture',
    'Lưng khỏe, vai linh hoạt',
    3,
    'Tập trung vào sự ổn định của thân mình và vận động vai.',
    'upper move core balance',
    'bird shoulder',
  ),
  Goal(
    'rhythm',
    'Tìm lại nhịp tập',
    2,
    'Bắt đầu lại sau thời gian gián đoạn bằng bài tập ngắn.',
    'easy walk balance move',
    'wall calf',
  ),
  Goal(
    'abs',
    'Hành trình cơ bụng sáu múi',
    6,
    'Rèn cơ trung tâm kết hợp sức mạnh toàn thân và sức bền.',
    'core full walk core legs cardio',
    'bird bridge',
  ),
  Goal(
    'legs',
    'Đôi chân vững chắc',
    6,
    'Phát triển sức mạnh chân, mông và sự ổn định khi bước.',
    'legs walk balance full',
    'squat calf',
  ),
  Goal(
    'tone',
    'Săn chắc toàn thân',
    6,
    'Luân phiên thân trên, thân dưới và cơ trung tâm.',
    'upper legs cardio core full',
    'squat wall',
  ),
  Goal(
    'glutes',
    'Sức mạnh từ hông',
    6,
    'Tập trung vào hông, mông và khả năng giữ thăng bằng.',
    'legs core walk balance legs',
    'bridge side',
  ),
  Goal(
    'upper',
    'Chinh phục thân trên',
    6,
    'Xây nền tảng cho các biến thể chống đẩy và bài tập vai.',
    'upper core full move upper',
    'wall shoulder',
  ),
  Goal(
    'base',
    'Nền tảng tăng cơ',
    9,
    'Rèn kỹ thuật và nhịp tập sức mạnh đều đặn.',
    'full upper legs balance core',
    'seat bridge',
  ),
  Goal(
    'strength',
    'Từng bước mạnh hơn',
    9,
    'Phối hợp sức mạnh thân trên, chân và cơ trung tâm.',
    'legs upper core full balance',
    'squat bird',
  ),
  Goal(
    'muscle',
    'Tăng cơ toàn thân',
    12,
    'Từ làm quen đến các chu kỳ rèn sức mạnh có hồi phục.',
    'full legs upper core full walk',
    'squat push',
  ),
  Goal(
    'vigor',
    'Kiến tạo thân hình cường tráng',
    12,
    'Phối hợp sức mạnh, sức bền và khả năng kiểm soát cơ thể.',
    'upper legs core cardio full balance',
    'push bridge',
  ),
  Goal(
    'habit',
    'Sống năng động mỗi ngày',
    12,
    'Duy trì thói quen vận động đa dạng theo từng tuần.',
    'walk full move cardio legs easy',
    'walk side',
  ),
  Goal(
    'athletic',
    'Vóc dáng khỏe khoắn',
    18,
    'Phát triển thăng bằng, sức mạnh và sức bền theo từng chặng.',
    'balance upper legs core cardio full walk',
    'calf push',
  ),
  Goal(
    'journey',
    'Bền bỉ đường dài',
    24,
    'Xây nền, rèn sức mạnh, củng cố và duy trì thói quen.',
    'full walk upper legs balance core cardio move',
    'bird squat',
  ),
  Goal(
    'long',
    'Hình thể toàn diện',
    24,
    'Luân phiên các chu kỳ tăng cơ toàn thân và thể lực nền.',
    'legs upper full core walk full cardio balance',
    'bridge push',
  ),
];
const themes = <String, (String, String)>{
  'easy': ('Làm quen toàn thân', 'seat wall calf heel side shoulder'),
  'walk': ('Đi bộ theo nhịp', 'walk march heel side walk knee'),
  'move': ('Vai và hông linh hoạt', 'shoulder heel side calf march knee'),
  'balance': ('Thăng bằng và ổn định', 'calf side knee heel seat march'),
  'legs': ('Chân và mông', 'squat bridge calf side seat bird'),
  'upper': ('Thân trên', 'wall curl shoulder bird push plank'),
  'core': ('Bụng và cơ trung tâm', 'bird bridge plank crunch side march'),
  'cardio': ('Sức bền ít va chạm', 'march walk knee heel side walk'),
  'full': ('Sức mạnh toàn thân', 'seat wall bird calf bridge squat'),
  'light': ('Vận động thư thả', 'march shoulder heel walk side calf'),
};

class Move {
  final String name, tip, aliases;
  final bool timed;
  const Move(this.name, this.tip, this.aliases, {this.timed = false});
}

const moves = <String, Move>{
  'warm': Move(
    'Khởi động',
    'Bắt đầu bằng bước nhẹ tại chỗ. Nhón gót rồi nâng mũi chân, có thể vịn vào điểm tựa. Xoay tay nhẹ theo vòng tròn. Làm theo nhịp của bạn.',
    '',
    timed: true,
  ),
  'cool': Move(
    'Thả lỏng',
    'Đi chậm dần, thả lỏng vai và thở đều. Khi đã thoải mái, mở ngực nhẹ rồi giãn tay sau từng bên. Không cố kéo căng.',
    '',
    timed: true,
  ),
  'walk': Move(
    'Đi bộ',
    'Chọn nền phẳng, giữ nhịp đủ thoải mái để trò chuyện.',
    'Đi bộ|Walking',
    timed: true,
  ),
  'march': Move(
    'Bước tại chỗ',
    'Đứng thẳng, bước nhẹ và đánh tay tự nhiên. Vịn vào điểm tựa nếu cần.',
    'Đi bộ tại chỗ|March in place',
    timed: true,
  ),
  'shoulder': Move(
    'Xoay vai',
    'Thả lỏng hai tay. Xoay vai chậm về trước, rồi đổi chiều.',
    'Xoay vai|Shoulder circles',
  ),
  'heel': Move(
    'Chạm gót phía trước',
    'Đưa từng gót chân ra phía trước, giữ mềm gối chân trụ. Đổi bên.',
    'Chạm gót phía trước|Heel digs',
    timed: true,
  ),
  'knee': Move(
    'Nâng gối tại chỗ',
    'Giữ thân người thẳng. Lần lượt nhấc từng gối đến tầm thoải mái.',
    'Nâng gối tại chỗ|Standing knee lifts',
    timed: true,
  ),
  'seat': Move(
    'Đứng lên từ ghế',
    'Chọn ghế vững, không bánh xe. Hơi nghiêng người về trước, đứng lên từ từ rồi ngồi xuống có kiểm soát.',
    'Đứng lên từ ghế|Sit to stand',
  ),
  'wall': Move(
    'Chống đẩy vào tường',
    'Chống hai tay lên tường ngang ngực. Giữ người thẳng, gập khuỷu rồi từ từ đẩy ra.',
    'Chống đẩy vào tường|Wall push up|Wall push ups|Wall pushup',
  ),
  'calf': Move(
    'Nhón gót',
    'Vịn vào điểm tựa chắc. Nâng hai gót, sau đó hạ xuống chậm.',
    'Nhón gót|Đứng nhón gót|Standing calf raises',
  ),
  'side': Move(
    'Đứng nâng chân sang bên',
    'Vịn vào điểm tựa, giữ thân thẳng. Nâng một chân sang ngang rồi hạ chậm. Đổi bên.',
    'Đứng nâng chân sang bên|Standing side leg lift',
  ),
  'squat': Move(
    'Squat không tạ',
    'Hai chân mở tự nhiên. Đưa hông về sau, gối theo hướng mũi chân. Hạ vừa sức rồi đứng lên.',
    'Squat không tạ|Bodyweight squat|Bodyweight squats|Air squat',
  ),
  'bird': Move(
    'Duỗi tay chân đối bên',
    'Chống tay và gối. Giữ hông cân bằng, vươn tay và chân đối diện rồi đổi bên. Có thể chỉ duỗi một tay.',
    'Bird dog|Duỗi tay chân đối bên',
  ),
  'bridge': Move(
    'Nâng hông',
    'Nằm ngửa, co gối, đặt bàn chân trên sàn. Nâng hông vừa đến khi vai, hông và gối thẳng hàng. Hạ chậm.',
    'Nâng hông|Glute bridge|Butt lift (bridge)',
  ),
  'plank': Move(
    'Plank',
    'Tựa cẳng tay và mũi chân. Giữ thân mình thẳng, thở đều. Dừng khi mất tư thế.',
    'Plank|Plank cẳng tay|Forearm plank',
    timed: true,
  ),
  'crunch': Move(
    'Gập bụng',
    'Nằm ngửa co gối, khoanh tay trước ngực. Nhấc đầu và vai nhẹ nhàng rồi hạ xuống. Tránh kéo cổ.',
    'Gập bụng|Crunches|Crunch',
  ),
  'push': Move(
    'Chống đẩy',
    'Chống tay, giữ thân thành một đường thẳng. Gập khuỷu hạ thân vừa sức, sau đó đẩy lên.',
    'Chống đẩy|Push ups|Push up|Pushups',
  ),
  'curl': Move(
    'Cuốn tạ tay',
    'Dùng hai tạ nhẹ, giữ khuỷu cạnh thân. Gập khuỷu để nâng tạ rồi hạ chậm.',
    'Cuốn tạ tay|Dumbbell bicep curl|Dumbbell curl',
  ),
};
const levels = [
  'Thiếu cân',
  'Bình thường',
  'Thừa cân',
  'Béo phì độ I',
  'Béo phì độ II',
];
const phases = ['Làm quen', 'Xây nền tảng', 'Phát triển', 'Củng cố', 'Duy trì'];
const ratings = ['Quá dễ', 'Vừa sức', 'Hơi khó', 'Quá khó'];
const places = ['Tại nhà', 'Có tạ tay', 'Phòng gym'];
const daysVi = [
  'Thứ 2',
  'Thứ 3',
  'Thứ 4',
  'Thứ 5',
  'Thứ 6',
  'Thứ 7',
  'Chủ nhật',
];
